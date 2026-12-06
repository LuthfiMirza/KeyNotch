import Foundation

/// Pure editing of Claude Code's settings.json. Only entries whose command is exactly one of
/// KeyNotch's own commands are ever added or removed; everything else is left as found.
public enum ClaudeHookCore {
    public static let hookCommand = "/usr/bin/python3 -I \"$HOME/.keynotch/claude-status-hook.py\""
    public static let statusLineCommand = "/usr/bin/python3 -I \"$HOME/.keynotch/claude-statusline.py\""
    public static let events = ["UserPromptSubmit", "PreToolUse", "PostToolUse", "PermissionRequest", "Stop", "SessionEnd"]
    
    public enum StatusLine: Equatable { case absent, ours, other }
    
    public struct Inspection: Equatable {
        public let events: [String]
        public let statusLine: StatusLine
    }
    
    public enum CoreError: Error, Equatable {
        case ambiguous(String)   // the same KeyNotch hook appears more than once under an event
        case malformed(String)   // a part of the file does not have the expected shape
    }
    
    public static func inspect(_ root: [String: Any]) -> Inspection {
        var found: [String] = []
        if let hooks = root["hooks"] as? [String: Any] {
            for event in events where count(in: hooks[event]) > 0 { found.append(event) }
        }
        return Inspection(events: found, statusLine: statusLine(in: root))
    }
    
    /// Adds what is missing. A statusLine that is not ours is never replaced.
    public static func installing(into root: [String: Any]) throws -> (root: [String: Any], addedEvents: [String], statusLineAdded: Bool) {
        var result = root
        var hooks: [String: Any]
        if let existing = root["hooks"] {
            guard let dict = existing as? [String: Any] else { throw CoreError.malformed("hooks") }
            hooks = dict
        } else {
            hooks = [:]
        }
        var added: [String] = []
        for event in events {
            let existing = hooks[event]
            if existing != nil && !(existing is [Any]) { throw CoreError.malformed("hooks.\(event)") }
            if count(in: existing) > 0 { continue }
            var groups = (existing as? [Any]) ?? []
            groups.append(["matcher": "", "hooks": [["type": "command", "command": hookCommand, "timeout": 5]]])
            hooks[event] = groups
            added.append(event)
        }
        result["hooks"] = hooks
        let statusLineAdded = statusLine(in: root) == .absent
        if statusLineAdded { result["statusLine"] = ["type": "command", "command": statusLineCommand] }
        return (result, added, statusLineAdded)
    }
    
    /// Removes only KeyNotch's own entries. Throws instead of guessing when ownership is unclear.
    public static func removing(from root: [String: Any]) throws -> (root: [String: Any], removed: Int) {
        var result = root
        var removed = 0
        if let existing = root["hooks"] {
            guard var hooks = existing as? [String: Any] else { throw CoreError.malformed("hooks") }
            for (event, value) in hooks {
                guard count(in: value) > 0 else { continue }
                guard count(in: value) == 1, let groups = value as? [Any] else { throw CoreError.ambiguous(event) }
                var kept: [Any] = []
                for group in groups {
                    guard var dict = group as? [String: Any], let inner = dict["hooks"] as? [Any] else { kept.append(group); continue }
                    let rest = inner.filter { !isOurs($0, hookCommand) }
                    if rest.count == inner.count { kept.append(group); continue }
                    removed += 1
                    if !rest.isEmpty { dict["hooks"] = rest; kept.append(dict) }
                }
                if kept.isEmpty { hooks.removeValue(forKey: event) } else { hooks[event] = kept }
            }
            if hooks.isEmpty { result.removeValue(forKey: "hooks") } else { result["hooks"] = hooks }
        }
        if statusLine(in: root) == .ours {
            result.removeValue(forKey: "statusLine")
            removed += 1
        }
        return (result, removed)
    }
    
    // MARK: - Helpers
    
    private static func statusLine(in root: [String: Any]) -> StatusLine {
        guard let value = root["statusLine"] else { return .absent }
        return ((value as? [String: Any])?["command"] as? String) == statusLineCommand ? .ours : .other
    }
    
    private static func isOurs(_ hook: Any, _ command: String) -> Bool {
        ((hook as? [String: Any])?["command"] as? String) == command
    }
    
    private static func count(in groups: Any?) -> Int {
        guard let groups = groups as? [Any] else { return 0 }
        return groups.reduce(0) { total, group in
            let inner = (group as? [String: Any])?["hooks"] as? [Any] ?? []
            return total + inner.filter { isOurs($0, hookCommand) }.count
        }
    }
}
