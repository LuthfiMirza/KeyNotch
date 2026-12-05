import Foundation

public struct AIQuota: Identifiable, Equatable {
    public let id: String
    public let label: String
    public let remainingPercent: Double
    public let resetAt: Date?
}

/// Pure parsing of the 9router dashboard responses (format taken from 9router 0.5.123)
public enum NineRouterParser {
    public static func codexConnectionID(from data: Data) -> String? {
        guard let root = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any],
              let connections = root["connections"] as? [[String: Any]] else { return nil }
        let match = connections.first {
            ($0["provider"] as? String) == "codex" && ($0["isActive"] as? Bool ?? true)
        }
        guard let id = match?["id"] as? String,
              id.range(of: "^[A-Za-z0-9_-]+$", options: .regularExpression) != nil else { return nil }
        return id
    }
    
    public static func quotas(from data: Data) -> [AIQuota] {
        guard let root = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any],
              let quotas = root["quotas"] as? [String: Any] else { return [] }
        let known = [("session", "5 jam"), ("weekly", "Mingguan")]
        return known.compactMap { key, label in
            guard let entry = quotas[key] as? [String: Any] else { return nil }
            let total = number(entry["total"]) ?? 0
            var remaining = number(entry["remaining"])
            if remaining == nil, let used = number(entry["used"]), total > 0 { remaining = total - used }
            guard let left = remaining, total > 0 else { return nil }
            return AIQuota(
                id: key,
                label: label,
                remainingPercent: min(100, max(0, left / total * 100)),
                resetAt: date(entry["resetAt"])
            )
        }
    }
    
    private static func number(_ value: Any?) -> Double? {
        (value as? NSNumber)?.doubleValue
    }
    
    private static func date(_ value: Any?) -> Date? {
        if let n = number(value) {
            return Date(timeIntervalSince1970: n > 100_000_000_000 ? n / 1000 : n)
        }
        guard let text = value as? String else { return nil }
        let formatter = ISO8601DateFormatter()
        if let d = formatter.date(from: text) { return d }
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter.date(from: text)
    }
}

public struct ClaudeUsage: Equatable {
    public let quotas: [AIQuota]
    public let updatedAt: Date
    
    /// Reads the snapshot written by claude-statusline.py. Windows that already reset are dropped.
    public static func parse(_ data: Data, now: Date = Date()) -> ClaudeUsage? {
        guard let root = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any],
              let updated = (root["updated_at"] as? NSNumber)?.doubleValue else { return nil }
        let quotas: [AIQuota] = [("five_hour", "5 jam"), ("seven_day", "Mingguan")].compactMap { key, label in
            guard let window = root[key] as? [String: Any],
                  let used = (window["used_percentage"] as? NSNumber)?.doubleValue else { return nil }
            let reset = (window["resets_at"] as? NSNumber).map { Date(timeIntervalSince1970: $0.doubleValue) }
            if let reset = reset, reset <= now { return nil }
            return AIQuota(id: "claude_" + key, label: label,
                           remainingPercent: min(100, max(0, 100 - used)), resetAt: reset)
        }
        return ClaudeUsage(quotas: quotas, updatedAt: Date(timeIntervalSince1970: updated))
    }
}
