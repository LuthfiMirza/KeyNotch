import Foundation

public enum AgentActivity: Equatable {
    case sleeping, idle, working, permission, done
}

public struct AgentSnapshot: Equatable {
    public let state: String
    public let at: TimeInterval
    public let started: TimeInterval
}

/// Combines the per-session states written by claude-status-hook.py
public enum AgentAggregator {
    static let busyLimit: TimeInterval = 600   // a session that went quiet is no longer trusted
    static let doneLimit: TimeInterval = 8
    static let sleepAfter: TimeInterval = 1800
    
    /// Returns the activity to show and when it next needs re-evaluating
    public static func evaluate(_ sessions: [AgentSnapshot], now: TimeInterval) -> (AgentActivity, TimeInterval?) {
        func newest(_ state: String, within limit: TimeInterval) -> TimeInterval? {
            sessions.filter { $0.state == state && now - $0.at < limit }.map { $0.at }.max()
        }
        if let at = newest("permission", within: busyLimit) { return (.permission, at + busyLimit) }
        if let at = newest("done", within: doneLimit) { return (.done, at + doneLimit) }
        if let at = newest("working", within: busyLimit) { return (.working, at + busyLimit) }
        if let at = sessions.map({ $0.at }).max(), now - at < sleepAfter { return (.idle, at + sleepAfter) }
        return (.sleeping, nil)
    }
}
