import Foundation

/// Optional (default off): when the stored Claude token has expired, sends one tiny Haiku request through
/// Claude Code itself so that Claude Code renews its own token. KeyNotch never refreshes or writes tokens.
/// It uses a little quota, so it only runs for the AI tab or the refresh button, at most once an hour.
enum ClaudeTokenPing {
    static let prefKey = "keynotch_claude_auto_ping"
    static let lastKey = "keynotch_claude_ping_last"
    static let minimumInterval: TimeInterval = 3600
    
    static var isEnabled: Bool { UserDefaults.standard.bool(forKey: prefKey) }
    
    static func allowed(enabled: Bool, last: Date?, now: Date) -> Bool {
        guard enabled else { return false }
        guard let last = last else { return true }
        return now.timeIntervalSince(last) >= minimumInterval || last > now
    }
    
    /// No tools, no MCP servers, no hooks (so the pet and other tools ignore it), nothing saved to disk
    static let arguments = ["-p", "ok", "--model", "haiku", "--system-prompt", "Reply with: ok",
                            "--tools", "", "--strict-mcp-config", "--no-session-persistence",
                            "--settings", "{\"disableAllHooks\":true}"]
    
    static func binary(home: String = NSHomeDirectory()) -> String? {
        ["\(home)/.local/bin/claude", "/usr/local/bin/claude", "/opt/homebrew/bin/claude", "\(home)/.claude/local/claude"]
            .first { FileManager.default.isExecutableFile(atPath: $0) }
    }
    
    /// Blocks the calling (background) thread. True when Claude Code answered without error.
    static func run(timeout: TimeInterval = 60) -> Bool {
        guard let path = binary() else { return false }
        let home = NSHomeDirectory()
        let folder = URL(fileURLWithPath: home).appendingPathComponent(".keynotch")
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        let process = Process()
        process.executableURL = URL(fileURLWithPath: path)
        process.arguments = arguments
        process.currentDirectoryURL = folder   // no project instructions or project settings here
        // A clean environment, so it signs in with Claude Code's own stored login
        process.environment = ["HOME": home, "USER": NSUserName(), "PATH": "/usr/local/bin:/opt/homebrew/bin:/usr/bin:/bin"]
        process.standardInput = FileHandle.nullDevice
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        let done = DispatchSemaphore(value: 0)
        process.terminationHandler = { _ in done.signal() }
        guard (try? process.run()) != nil else { return false }
        if done.wait(timeout: .now() + timeout) == .timedOut {
            process.terminate()
            return false
        }
        return process.terminationStatus == 0
    }
}
