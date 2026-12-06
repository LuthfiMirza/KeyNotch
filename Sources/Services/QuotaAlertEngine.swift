import Foundation

public struct QuotaObservation: Equatable {
    public let key: String          // stable per window, e.g. "claude_five_hour"
    public let name: String         // for display, e.g. "Claude · 5 jam"
    public let remaining: Double    // 0...100
    public let resetAt: Date?
    public let observedAt: Date
    
    public init(key: String, name: String, remaining: Double, resetAt: Date?, observedAt: Date) {
        self.key = key
        self.name = name
        self.remaining = remaining
        self.resetAt = resetAt
        self.observedAt = observedAt
    }
}

public struct QuotaMemory: Codable, Equatable {
    var cycleReset: Double?     // when the current window ends, as last seen
    var lastRemaining: Double
    var fired: [Int]            // thresholds (percent used) already handled in this window
}

public struct QuotaAlertPrefs: Equatable {
    public var warnAt80: Bool
    public var warnAt95: Bool
    public var notifyReset: Bool
    
    public init(warnAt80: Bool = true, warnAt95: Bool = true, notifyReset: Bool = true) {
        self.warnAt80 = warnAt80
        self.warnAt95 = warnAt95
        self.notifyReset = notifyReset
    }
}

public enum QuotaEvent: Equatable {
    case threshold(name: String, percentUsed: Int, remaining: Double, resetAt: Date?)
    case reset(name: String)
}

/// Decides when to alert. Each threshold fires once per window, a reset is only reported when the
/// window's end time was actually observed to pass, and stale or missing data never produces an event.
public enum QuotaAlertEngine {
    public static let thresholds = [80, 95]
    static let staleAfter: TimeInterval = 1800
    static let jump: Double = 30
    static let slack: TimeInterval = 1800   // end times may shift a little between readings
    
    public static func evaluate(_ obs: QuotaObservation, memory: QuotaMemory?, now: Date, prefs: QuotaAlertPrefs)
        -> (memory: QuotaMemory?, events: [QuotaEvent]) {
        guard now.timeIntervalSince(obs.observedAt) <= staleAfter else { return (memory, []) }
        let used = 100 - obs.remaining
        let crossed = thresholds.filter { Double($0) <= used }
        let resetAt = obs.resetAt?.timeIntervalSince1970
        
        // First sight of this window: remember it without alerting about what already happened
        guard let before = memory else {
            return (QuotaMemory(cycleReset: resetAt, lastRemaining: obs.remaining, fired: crossed), [])
        }
        
        let endPassed = before.cycleReset.map { $0 <= obs.observedAt.timeIntervalSince1970 } ?? false
        var endMoved = false
        if let old = before.cycleReset, let new = resetAt { endMoved = new > old + slack }
        let refilled = obs.remaining - before.lastRemaining > jump
        
        if endPassed || endMoved || refilled {
            var events: [QuotaEvent] = []
            if prefs.notifyReset && obs.remaining > before.lastRemaining && (endPassed || endMoved) {
                events.append(.reset(name: obs.name))
            }
            return (QuotaMemory(cycleReset: resetAt, lastRemaining: obs.remaining, fired: crossed), events)
        }
        
        var next = before
        next.lastRemaining = obs.remaining
        if let resetAt = resetAt { next.cycleReset = max(resetAt, before.cycleReset ?? resetAt) }
        let fresh = crossed.filter { !before.fired.contains($0) }
        next.fired = Array(Set(before.fired + crossed)).sorted()
        
        // Several thresholds crossed at once: report only the highest one that is switched on
        let enabled = fresh.filter { ($0 == 80 && prefs.warnAt80) || ($0 == 95 && prefs.warnAt95) }
        guard let top = enabled.max() else { return (next, []) }
        return (next, [.threshold(name: obs.name, percentUsed: top, remaining: obs.remaining, resetAt: obs.resetAt)])
    }
}
