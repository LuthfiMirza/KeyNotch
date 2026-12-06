import Foundation
import Darwin
import Combine
import CryptoKit

/// Installs, checks and removes KeyNotch's Claude Code hooks. Every change asks first (in the UI),
/// keeps a private backup, and aborts without writing if the file looks unexpected or changes mid-way.
public final class ClaudeHookManager: ObservableObject {
    public static let shared = ClaudeHookManager()
    
    public enum Health: Equatable { case notInstalled, partial, installed, conflict }
    
    @Published public private(set) var health: Health = .notInstalled
    @Published public private(set) var detail: String = ""
    @Published public private(set) var feedback: String? = nil
    @Published public private(set) var busy = false
    
    private let home = FileManager.default.homeDirectoryForCurrentUser
    private var folder: URL { home.appendingPathComponent(".keynotch") }
    private var settingsURL: URL { home.appendingPathComponent(".claude/settings.json") }
    private let scripts = ["claude-status-hook.py", "claude-statusline.py"]
    var resourceDirectory: URL? = Bundle.main.resourceURL
    
    private init() { refresh() }
    
    // MARK: - Status
    
    public func refresh() {
        let scriptsOK = scripts.allSatisfy { FileManager.default.fileExists(atPath: folder.appendingPathComponent($0).path) }
        var inspection: ClaudeHookCore.Inspection?
        var problem: String?
        do { inspection = ClaudeHookCore.inspect(try readSettings().root) } catch { problem = Self.describe(error) }
        
        if let problem = problem {
            health = .conflict
            detail = problem
            return
        }
        let events = inspection?.events.count ?? 0
        let statusLine = inspection?.statusLine ?? .absent
        let total = ClaudeHookCore.events.count
        if events == 0 && statusLine != .ours {
            health = .notInstalled
        } else if events == total && scriptsOK && statusLine != .absent {
            health = .installed   // a foreign status line is respected, not an error
        } else {
            health = .partial
        }
        var parts = ["\(events)/\(total) hooks"]
        parts.append(statusLine == .ours ? "status line on" : (statusLine == .other ? "another status line is in use" : "status line off"))
        if !scriptsOK { parts.append("scripts missing") }
        if let last = lastEvent() { parts.append("last event \(Self.stamp(last))") }
        detail = parts.joined(separator: " · ")
    }
    
    private func lastEvent() -> Date? {
        let files = (try? FileManager.default.contentsOfDirectory(at: folder.appendingPathComponent("agents"), includingPropertiesForKeys: nil)) ?? []
        let times = files.compactMap { url -> TimeInterval? in
            guard let data = try? Data(contentsOf: url),
                  let json = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else { return nil }
            return (json["at"] as? NSNumber)?.doubleValue
        }
        return times.max().map { Date(timeIntervalSince1970: $0) }
    }
    
    // MARK: - Install / uninstall
    
    public func install() {
        run("Install") {
            try self.installScripts()
            let (data, root) = try self.readSettings()
            let result = try ClaudeHookCore.installing(into: root)
            guard !result.addedEvents.isEmpty || result.statusLineAdded else { return "Already installed, nothing changed." }
            try self.backup(data)
            try self.write(result.root, expecting: data)
            var message = "Added \(result.addedEvents.count) hooks"
            message += result.statusLineAdded ? " and the status line." : ". Your own status line was kept, so quota numbers will not update."
            return message
        }
    }
    
    public func uninstall() {
        run("Uninstall") {
            let (data, root) = try self.readSettings()
            let result = try ClaudeHookCore.removing(from: root)
            guard result.removed > 0 else { return "Nothing of KeyNotch's was found in settings.json." }
            try self.backup(data)
            try self.write(result.root, expecting: data)
            return "Removed \(result.removed) KeyNotch entries. Your other settings were left untouched."
        }
    }
    
    // MARK: - Self test (runs the hook script itself; does not prove Claude Code is calling it)
    
    public func runTest() {
        run("Test") {
            let script = self.folder.appendingPathComponent("claude-status-hook.py").path
            guard FileManager.default.fileExists(atPath: script) else { throw HookError.message("The hook script is not installed.") }
            let session = "keynotch-selftest-\(UUID().uuidString)"
            // The script names its file after the first 16 hex characters of the session id's SHA-256
            let name = SHA256.hash(data: Data(session.utf8)).map { String(format: "%02x", $0) }.joined().prefix(16)
            let file = self.folder.appendingPathComponent("agents/\(name).json")
            try self.sendEvent("UserPromptSubmit", session: session, script: script)
            let wrote = (try? String(contentsOf: file, encoding: .utf8))?.contains("working") ?? false
            try self.sendEvent("SessionEnd", session: session, script: script)
            guard wrote else { throw HookError.message("The script ran but wrote no status file.") }
            return "The hook script works. Run a Claude Code prompt to confirm Claude Code calls it."
        }
    }
    
    // MARK: - Plumbing
    
    private enum HookError: Error { case message(String) }
    
    private func run(_ name: String, _ work: @escaping () throws -> String) {
        guard !busy else { return }
        busy = true
        feedback = nil
        DispatchQueue.global(qos: .userInitiated).async {
            let text: String
            do { text = try work() } catch { text = "\(name) failed: \(Self.describe(error))" }
            DispatchQueue.main.async {
                self.busy = false
                self.feedback = text
                self.refresh()
            }
        }
    }
    
    private func installScripts() throws {
        guard let resources = resourceDirectory else { throw HookError.message("App resources not found.") }
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        for name in scripts {
            let source = resources.appendingPathComponent(name)
            guard let data = try? Data(contentsOf: source) else { throw HookError.message("\(name) is missing from the app bundle. Rebuild KeyNotch.") }
            let target = folder.appendingPathComponent(name)
            if (try? Data(contentsOf: target)) != data {
                try data.write(to: target, options: .atomic)
            }
            try FileManager.default.setAttributes([.posixPermissions: 0o644], ofItemAtPath: target.path)
        }
    }
    
    private func readSettings() throws -> (data: Data, root: [String: Any]) {
        var info = stat()
        if lstat(settingsURL.path, &info) != 0 { throw HookError.message("~/.claude/settings.json was not found.") }
        if (info.st_mode & S_IFMT) == S_IFLNK { throw HookError.message("settings.json is a symbolic link, so KeyNotch will not edit it.") }
        let data = try Data(contentsOf: settingsURL)
        guard let root = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else {
            throw HookError.message("settings.json is not valid JSON. Nothing was changed.")
        }
        return (data, root)
    }
    
    private func backup(_ data: Data) throws {
        let dir = folder.appendingPathComponent("backups")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        let stamp = DateFormatter()
        stamp.dateFormat = "yyyyMMdd-HHmmss"
        let url = dir.appendingPathComponent("claude-settings-\(stamp.string(from: Date())).json")
        try data.write(to: url, options: .atomic)
        try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: url.path)
        let all = ((try? FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil)) ?? []).sorted { $0.lastPathComponent > $1.lastPathComponent }
        all.dropFirst(5).forEach { try? FileManager.default.removeItem(at: $0) }
    }
    
    private func write(_ root: [String: Any], expecting original: Data) throws {
        var output = try JSONSerialization.data(withJSONObject: root, options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes])
        output.append(0x0A)
        let temp = settingsURL.deletingLastPathComponent().appendingPathComponent(".settings.json.keynotch-tmp")
        try output.write(to: temp, options: .atomic)
        let mode = (try? FileManager.default.attributesOfItem(atPath: settingsURL.path)[.posixPermissions]) as? NSNumber
        try FileManager.default.setAttributes([.posixPermissions: mode ?? 0o600], ofItemAtPath: temp.path)
        // Abort if the file changed since it was read
        guard (try? Data(contentsOf: settingsURL)) == original else {
            try? FileManager.default.removeItem(at: temp)
            throw HookError.message("settings.json changed while KeyNotch was working. Nothing was written, try again.")
        }
        guard rename(temp.path, settingsURL.path) == 0 else {
            try? FileManager.default.removeItem(at: temp)
            throw HookError.message("Could not replace settings.json.")
        }
    }
    
    private func sendEvent(_ event: String, session: String, script: String) throws {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/python3")
        process.arguments = ["-I", script]
        var environment = ProcessInfo.processInfo.environment
        environment["HOME"] = home.path   // the script reads ~ from HOME
        process.environment = environment
        let input = Pipe()
        process.standardInput = input
        process.standardOutput = Pipe()
        process.standardError = Pipe()
        try process.run()
        let body = try JSONSerialization.data(withJSONObject: ["hook_event_name": event, "session_id": session])
        input.fileHandleForWriting.write(body)
        input.fileHandleForWriting.closeFile()
        process.waitUntilExit()
        guard process.terminationStatus == 0 else { throw HookError.message("The hook script exited with an error.") }
    }
    
    private static func describe(_ error: Error) -> String {
        switch error {
        case HookError.message(let text): return text
        case ClaudeHookCore.CoreError.ambiguous(let event): return "KeyNotch's hook appears more than once under \(event). Edit settings.json by hand."
        case ClaudeHookCore.CoreError.malformed(let part): return "settings.json has an unexpected shape at \(part). Nothing was changed."
        default: return error.localizedDescription
        }
    }
    
    private static func stamp(_ date: Date) -> String {
        let f = DateFormatter()
        f.dateFormat = Calendar.current.isDateInToday(date) ? "HH:mm" : "d MMM HH:mm"
        return f.string(from: date)
    }
}
