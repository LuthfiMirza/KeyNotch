import Foundation
import Security
import Darwin

/// Gathers cheap, non-secret facts for HealthEvaluator. Runs only when the Settings card is shown
/// or "Periksa ulang" is pressed: no timers, no quota fetch, no Keychain prompt, no token reads.
public final class HealthCollector: ObservableObject {
    public static let shared = HealthCollector()
    
    @Published public private(set) var items: [HealthItem] = []
    @Published public private(set) var checking = false
    
    private let home = FileManager.default.homeDirectoryForCurrentUser
    private var folder: URL { home.appendingPathComponent(".keynotch") }
    private init() {}
    
    public func refresh() {
        guard !checking else { return }
        checking = true
        ClaudeHookManager.shared.refresh()
        DevToolsService.shared.refreshTerminalHookStatus()
        DispatchQueue.global(qos: .utility).async { [weak self] in
            guard let self = self else { return }
            let listening = Self.isListening(port: UInt16(AIUsageService.port))
            DispatchQueue.main.async { self.publish(listening: listening) }
        }
    }
    
    private func publish(listening: Bool) {
        let now = Date()
        let ai = AIUsageService.shared
        let login: HealthEvaluator.RouterLogin
        switch ai.quotaState {
        case .ready: login = .ready
        case .needsLogin: login = .needsLogin
        default: login = .unknown
        }
        items = [
            HealthEvaluator.claudeHook(health: ClaudeHookManager.shared.health, lastEvent: newestModification(in: folder.appendingPathComponent("agents")), now: now),
            HealthEvaluator.statusLine(snapshotAt: snapshotDate(), now: now),
            HealthEvaluator.liveUsage(enabled: ClaudeLiveUsage.isEnabled, keychainItem: Self.keychainItemExists(), needsPermission: ai.claudeNeedsPermission, lastSuccess: ai.claudeLiveSuccessAt, now: now),
            HealthEvaluator.nineRouter(listening: listening, login: login),
            HealthEvaluator.zshHook(installed: DevToolsService.shared.isTerminalHookInstalled, lastNotify: modification(of: folder.appendingPathComponent("command-notify.json")), now: now)
        ]
        checking = false
    }
    
    private func modification(of url: URL) -> Date? {
        (try? FileManager.default.attributesOfItem(atPath: url.path))?[.modificationDate] as? Date
    }
    
    private func newestModification(in directory: URL) -> Date? {
        let files = (try? FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)) ?? []
        return files.filter { $0.pathExtension == "json" }.compactMap { modification(of: $0) }.max()
    }
    
    private func snapshotDate() -> Date? {
        guard let data = try? Data(contentsOf: folder.appendingPathComponent("claude-usage.json")),
              let root = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any],
              let at = (root["updated_at"] as? NSNumber)?.doubleValue else { return nil }
        return Date(timeIntervalSince1970: at)
    }
    
    /// Attributes only: the secret itself is never requested, so macOS shows no prompt.
    private static func keychainItemExists() -> Bool {
        let query: [String: Any] = [kSecClass as String: kSecClassGenericPassword,
                                    kSecAttrService as String: "Claude Code-credentials",
                                    kSecReturnAttributes as String: true,
                                    kSecMatchLimit as String: kSecMatchLimitOne]
        var item: CFTypeRef?
        return SecItemCopyMatching(query as CFDictionary, &item) == errSecSuccess
    }
    
    /// A listener only proves the port is open, not that anyone is logged in.
    static func isListening(port: UInt16, timeout: Int32 = 300) -> Bool {
        let fd = socket(AF_INET, SOCK_STREAM, 0)
        guard fd >= 0 else { return false }
        defer { close(fd) }
        _ = fcntl(fd, F_SETFL, fcntl(fd, F_GETFL) | O_NONBLOCK)
        var addr = sockaddr_in()
        addr.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
        addr.sin_family = sa_family_t(AF_INET)
        addr.sin_port = port.bigEndian
        addr.sin_addr.s_addr = inet_addr("127.0.0.1")
        let result = withUnsafePointer(to: &addr) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { connect(fd, $0, socklen_t(MemoryLayout<sockaddr_in>.size)) }
        }
        if result == 0 { return true }
        guard errno == EINPROGRESS else { return false }
        var pfd = pollfd(fd: fd, events: Int16(POLLOUT), revents: 0)
        guard poll(&pfd, 1, timeout) > 0 else { return false }
        var err: Int32 = 0
        var len = socklen_t(MemoryLayout<Int32>.size)
        getsockopt(fd, SOL_SOCKET, SO_ERROR, &err, &len)
        return err == 0
    }
}
