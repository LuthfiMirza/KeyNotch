import Cocoa
import Combine

public struct ActivePort: Identifiable, Equatable {
    public var id: Int { port }
    public let port: Int
    public let pid: Int
    public let command: String
    
    public init(port: Int, pid: Int, command: String) {
        self.port = port
        self.pid = pid
        self.command = command
    }
}

public final class DevToolsService: ObservableObject {
    public static let shared = DevToolsService()
    
    @Published public var activePorts: [ActivePort] = []
    @Published public var isScanning: Bool = false
    @Published public var lastPickedHex: String? = nil
    @Published public var isTerminalHookInstalled: Bool = false
    
    @Published public var customPortsText: String {
        didSet {
            UserDefaults.standard.set(customPortsText, forKey: "keynotch_custom_dev_ports")
        }
    }
    
    @Published public var terminalMinDuration: Int {
        didSet {
            UserDefaults.standard.set(terminalMinDuration, forKey: "keynotch_terminal_min_duration")
            if isTerminalHookInstalled {
                writeHookScript()
            }
        }
    }
    
    /// Databases and brokers recognised out of the box. Detection only reads the existing
    /// listening-socket scan; no new scanner and no connection to these services is made.
    public static let knownServices: [(port: Int, name: String)] = [
        (3306, "MySQL/MariaDB"), (5432, "PostgreSQL"), (6379, "Redis"),
        (27017, "MongoDB"), (9200, "Elasticsearch"), (5672, "RabbitMQ")
    ]
    
    public static func serviceName(for port: Int) -> String? {
        knownServices.first { $0.port == port }?.name
    }
    
    private let commonDevPorts: Set<Int> = Set([
        80, 443, 3000, 3001, 3030, 4000, 4200, 4321,
        5000, 5173, 5174, 8000, 8001,
        8080, 8081, 8888, 9000, 20128
    ]).union(DevToolsService.knownServices.map { $0.port })
    
    private let devProcessPrefixes: [String] = [
        "node", "vite", "next", "bun", "deno", "python", "uvicorn",
        "ruby", "rails", "go", "php", "java", "cargo", "docker",
        "nginx", "caddy", "postgres", "redis", "mongod", "swift"
    ]
    
    private let hookQueue = DispatchQueue(label: "com.keynotch.cmdhook", qos: .utility)
    private var dirSource: DispatchSourceFileSystemObject?
    private var lastNotifyTimestamp: Int = 0
    
    private var keynotchDir: URL {
        FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".keynotch")
    }
    
    private var notifyFileURL: URL {
        keynotchDir.appendingPathComponent("command-notify.json")
    }
    
    private var zshHookDestURL: URL {
        keynotchDir.appendingPathComponent("keynotch-zsh-hook.zsh")
    }
    
    private init() {
        self.customPortsText = UserDefaults.standard.string(forKey: "keynotch_custom_dev_ports") ?? ""
        let savedDur = UserDefaults.standard.integer(forKey: "keynotch_terminal_min_duration")
        self.terminalMinDuration = [5, 10, 15, 30, 60].contains(savedDur) ? savedDur : 10
        refreshTerminalHookStatus()
        startCommandHookMonitor()
    }
    
    private var parsedCustomPorts: Set<Int> {
        let parts = customPortsText.split(whereSeparator: { $0 == "," || $0 == " " || $0 == ";" })
        return Set(parts.compactMap { Int($0.trimmingCharacters(in: .whitespaces)) }.filter { $0 > 0 && $0 <= 65535 })
    }
    
    deinit {
        dirSource?.cancel()
    }
    
    // MARK: - Native Screen Color Picker
    
    public func pickColor() {
        let sampler = NSColorSampler()
        sampler.show { [weak self] selectedColor in
            guard let color = selectedColor?.usingColorSpace(.sRGB) else { return }
            
            let r = Int(round(color.redComponent * 255.0))
            let g = Int(round(color.greenComponent * 255.0))
            let b = Int(round(color.blueComponent * 255.0))
            let hex = String(format: "#%02X%02X%02X", r, g, b)
            
            DispatchQueue.main.async {
                self?.lastPickedHex = hex
                
                // Copy to system clipboard
                let pb = NSPasteboard.general
                pb.clearContents()
                pb.setString(hex, forType: .string)
                
                // Feedback HUD
                IslandState.shared.triggerHUD(
                    HUDPayload(
                        type: .custom,
                        title: "Warna disalin",
                        subtitle: hex,
                        iconName: "eyedropper.halffull",
                        isSuccess: true
                    )
                )
            }
        }
    }
    
    // MARK: - Localhost Port Radar
    
    public func scanActivePorts() {
        guard !isScanning else { return }
        isScanning = true
        
        DispatchQueue.global(qos: .utility).async { [weak self] in
            guard let self = self else { return }
            
            let process = Process()
            process.executableURL = URL(fileURLWithPath: "/usr/sbin/lsof")
            process.arguments = ["-iTCP", "-sTCP:LISTEN", "-P", "-n"]
            
            let pipe = Pipe()
            process.standardOutput = pipe
            process.standardError = Pipe()
            
            var ports: [ActivePort] = []
            var seenPorts = Set<Int>()
            
            do {
                try process.run()
                process.waitUntilExit()
                
                let data = pipe.fileHandleForReading.readDataToEndOfFile()
                if let output = String(data: data, encoding: .utf8) {
                    let lines = output.components(separatedBy: .newlines)
                    for line in lines.dropFirst() {
                        let tokens = line.split(whereSeparator: { $0.isWhitespace }).map(String.init)
                        guard tokens.count >= 9,
                              let pid = Int(tokens[1]) else { continue }
                        
                        let command = tokens[0]
                        let lowerCmd = command.lowercased()
                        let nameCol = tokens[8]
                        
                        if let colonIndex = nameCol.lastIndex(of: ":") {
                            let portString = String(nameCol[nameCol.index(after: colonIndex)...])
                            if let port = Int(portString), !seenPorts.contains(port) {
                                let isKnownPort = self.commonDevPorts.contains(port) || self.parsedCustomPorts.contains(port)
                                let isDevProc = port >= 1024 && self.devProcessPrefixes.contains(where: { lowerCmd.hasPrefix($0) })
                                if isKnownPort || isDevProc {
                                    seenPorts.insert(port)
                                    ports.append(ActivePort(port: port, pid: pid, command: command))
                                }
                            }
                        }
                    }
                }
            } catch {
                NSLog("[KeyNotch DevTools] Port scan error: %@", error.localizedDescription)
            }
            
            DispatchQueue.main.async {
                self.activePorts = ports.sorted(by: { $0.port < $1.port })
                self.isScanning = false
            }
        }
    }
    
    public func openPort(_ port: Int) {
        if let url = URL(string: "http://localhost:\(port)") {
            NSWorkspace.shared.open(url)
        }
    }
    
    public func killProcess(pid: Int, port: Int) {
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let process = Process()
            process.executableURL = URL(fileURLWithPath: "/bin/kill")
            process.arguments = ["-9", "\(pid)"]
            try? process.run()
            process.waitUntilExit()
            
            DispatchQueue.main.async {
                IslandState.shared.triggerHUD(
                    HUDPayload(
                        type: .custom,
                        title: "Proses :\(port) dihentikan",
                        subtitle: "PID \(pid) berhenti",
                        iconName: "xmark.circle.fill",
                        isSuccess: true
                    )
                )
                self?.scanActivePorts()
            }
        }
    }
    
    // MARK: - Long Command Notifier (0% Idle CPU File Watcher)
    
    public func startCommandHookMonitor() {
        guard dirSource == nil else { return }
        try? FileManager.default.createDirectory(at: keynotchDir, withIntermediateDirectories: true)
        
        let fd = open(keynotchDir.path, O_EVTONLY)
        guard fd >= 0 else { return }
        
        let src = DispatchSource.makeFileSystemObjectSource(
            fileDescriptor: fd,
            eventMask: [.write, .rename],
            queue: hookQueue
        )
        src.setEventHandler { [weak self] in
            self?.checkCommandNotifyFile()
        }
        src.setCancelHandler {
            close(fd)
        }
        src.resume()
        self.dirSource = src
    }
    
    private func checkCommandNotifyFile() {
        guard FileManager.default.fileExists(atPath: notifyFileURL.path),
              let data = try? Data(contentsOf: notifyFileURL),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return }
        
        // Remove trigger file immediately so it fires once
        try? FileManager.default.removeItem(at: notifyFileURL)
        
        let ts = json["ts"] as? Int ?? 0
        if ts > 0 && ts == lastNotifyTimestamp { return }
        lastNotifyTimestamp = ts
        
        let rawCmd = (json["command"] as? String ?? "Command").trimmingCharacters(in: .whitespacesAndNewlines)
        let exitCode = json["exitCode"] as? Int ?? 0
        let duration = json["duration"] as? Int ?? 0
        
        let shortCmd = rawCmd.count > 34 ? String(rawCmd.prefix(33)) + "…" : rawCmd
        let durText = formatDuration(duration)
        let succeeded = (exitCode == 0)
        
        DispatchQueue.main.async {
            IslandState.shared.triggerHUD(
                HUDPayload(
                    type: .custom,
                    title: succeeded ? "Perintah selesai" : "Perintah gagal (kode \(exitCode))",
                    subtitle: durText.isEmpty ? shortCmd : "\(shortCmd) · \(durText)",
                    iconName: succeeded ? "terminal.fill" : "exclamationmark.triangle.fill",
                    isSuccess: succeeded
                ),
                duration: 3.0,
                passive: true
            )
        }
    }
    
    private func formatDuration(_ seconds: Int) -> String {
        guard seconds > 0 else { return "" }
        if seconds < 60 { return "\(seconds)s" }
        let m = seconds / 60
        let s = seconds % 60
        return "\(m)m \(s)s"
    }
    
    public func refreshTerminalHookStatus() {
        let scriptExists = FileManager.default.fileExists(atPath: zshHookDestURL.path)
        let zshrcURL = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".zshrc")
        let zshrcContent = (try? String(contentsOf: zshrcURL, encoding: .utf8)) ?? ""
        isTerminalHookInstalled = scriptExists && zshrcContent.contains("keynotch-zsh-hook.zsh")
    }
    
    public func writeHookScript() {
        try? FileManager.default.createDirectory(at: keynotchDir, withIntermediateDirectories: true)
        let script = """
        # KeyNotch Terminal Command Notifier (zsh)
        : "${KEYNOTCH_MIN_DURATION:=\(terminalMinDuration)}"
        keynotch-notify() {
            local msg="${1:-Done}"
            local code="${2:-0}"
            local dur="${3:-0}"
            mkdir -p "$HOME/.keynotch"
            msg="${msg//\\\\/\\\\\\\\}"
            msg="${msg//\\"/\\\\\\"}"
            printf '{"command":"%s","exitCode":%d,"duration":%d,"ts":%d}\\n' \\
                "$msg" "$code" "$dur" "$(date +%s)" > "$HOME/.keynotch/command-notify.json.tmp" \\
                && mv -f "$HOME/.keynotch/command-notify.json.tmp" "$HOME/.keynotch/command-notify.json"
        }
        __keynotch_preexec() { __keynotch_cmd="$1"; __keynotch_start=$SECONDS; }
        __keynotch_precmd() {
            local exit_code=$?
            if [[ -n "$__keynotch_start" && -n "$__keynotch_cmd" ]]; then
                local elapsed=$(( SECONDS - __keynotch_start ))
                if (( elapsed >= KEYNOTCH_MIN_DURATION )); then
                    case "${__keynotch_cmd%% *}" in
                        vim|nvim|nano|less|man|top|htop|ssh|tmux|screen|claude|codex) ;;
                        *) keynotch-notify "$__keynotch_cmd" "$exit_code" "$elapsed" ;;
                    esac
                fi
            fi
            unset __keynotch_cmd __keynotch_start
        }
        autoload -Uz add-zsh-hook
        add-zsh-hook preexec __keynotch_preexec
        add-zsh-hook precmd __keynotch_precmd
        """
        try? script.write(to: zshHookDestURL, atomically: true, encoding: .utf8)
    }
    
    public func installTerminalHook() {
        writeHookScript()
        
        // Safely append source line to ~/.zshrc if not present
        let zshrcURL = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".zshrc")
        let sourceLine = "\n# KeyNotch Long Command Notifier\n[ -f \"$HOME/.keynotch/keynotch-zsh-hook.zsh\" ] && source \"$HOME/.keynotch/keynotch-zsh-hook.zsh\"\n"
        let current = (try? String(contentsOf: zshrcURL, encoding: .utf8)) ?? ""
        if !current.contains("keynotch-zsh-hook.zsh") {
            let updated = current + sourceLine
            try? updated.write(to: zshrcURL, atomically: true, encoding: .utf8)
        }
        
        refreshTerminalHookStatus()
        IslandState.shared.triggerHUD(
            HUDPayload(
                type: .custom,
                title: "Pemantau terminal terpasang",
                subtitle: "Memberi tahu untuk perintah ≥ \(terminalMinDuration) dtk (buka tab baru)",
                iconName: "terminal.fill",
                isSuccess: true
            ),
            duration: 2.4
        )
    }
    
    public func testCommandNotification() {
        let payload: [String: Any] = [
            "command": "npm run build",
            "exitCode": 0,
            "duration": 24,
            "ts": Int(Date().timeIntervalSince1970)
        ]
        if let data = try? JSONSerialization.data(withJSONObject: payload) {
            try? data.write(to: notifyFileURL, options: .atomic)
        }
    }
}
