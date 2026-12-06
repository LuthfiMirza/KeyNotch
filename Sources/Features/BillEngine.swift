import Foundation

/// A monthly bill reminder the user typed in. Only a name, a due day and an optional amount;
/// never an account, card or reference number.
public struct Bill: Codable, Equatable, Identifiable {
    public let id: String
    public var name: String
    public var dueDay: Int          // 1...31, clamped to the month's last day
    public var amount: Int?         // whole rupiah, optional
}

public enum BillError: Error, Equatable {
    case emptyName, nameTooLong, looksLikeAccountNumber, invalidDay, invalidAmount, tooMany, moduleOff
}

public struct PendingReminder: Equatable {
    public let bill: Bill
    public let daysBefore: Int      // 0 = due today, 3 = in three days
    public let key: String          // bill | due date | kind, used to notify only once
}

public enum BillEngine {
    public static let maxBills = 20
    public static let maxNameLength = 40
    public static let reminderHour = 9
    static let leadDays = 3
    
    /// Rejects anything that looks like an account or card number, so those never get stored
    static func looksLikeAccountNumber(_ text: String) -> Bool {
        var run = 0
        for ch in text {
            if ch.isNumber { run += 1; if run >= 8 { return true } }
            else if ch == " " || ch == "-" || ch == "." { continue }
            else { run = 0 }
        }
        return false
    }
    
    public static func make(name: String, dueDay: Int, amount: Int?, existing: Int, id: String = UUID().uuidString) throws -> Bill {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard existing < maxBills else { throw BillError.tooMany }
        guard !trimmed.isEmpty else { throw BillError.emptyName }
        guard trimmed.count <= maxNameLength else { throw BillError.nameTooLong }
        guard !looksLikeAccountNumber(trimmed) else { throw BillError.looksLikeAccountNumber }
        guard (1...31).contains(dueDay) else { throw BillError.invalidDay }
        if let amount = amount, !(0...999_999_999).contains(amount) { throw BillError.invalidAmount }
        return Bill(id: id, name: trimmed, dueDay: dueDay, amount: amount)
    }
    
    private static func startOfDay(_ date: Date, _ cal: Calendar) -> Date { cal.startOfDay(for: date) }
    
    /// Due date in the month of `reference`, with day 31 clamped to the real last day
    static func due(_ bill: Bill, inMonthOf reference: Date, _ cal: Calendar) -> Date {
        let monthStart = cal.date(from: cal.dateComponents([.year, .month], from: reference)) ?? reference
        let last = cal.range(of: .day, in: .month, for: monthStart)?.count ?? 28
        return cal.date(byAdding: .day, value: min(bill.dueDay, last) - 1, to: monthStart) ?? monthStart
    }
    
    /// The next due date on or after today (start of day)
    public static func nextDue(_ bill: Bill, now: Date, calendar cal: Calendar = .current) -> Date {
        let today = startOfDay(now, cal)
        let thisMonth = due(bill, inMonthOf: now, cal)
        if thisMonth >= today { return thisMonth }
        let nextMonth = cal.date(byAdding: .month, value: 1, to: cal.date(from: cal.dateComponents([.year, .month], from: now)) ?? now) ?? now
        return due(bill, inMonthOf: nextMonth, cal)
    }
    
    static func at(hour: Int, on day: Date, _ cal: Calendar) -> Date {
        cal.date(bySettingHour: hour, minute: 0, second: 0, of: day) ?? day
    }
    
    private static func dayKey(_ date: Date, _ cal: Calendar) -> String {
        let c = cal.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }
    
    /// Reminders that are due right now and not yet shown. Skipped days are never made up:
    /// only "due today" and "in three days" count, and only from 09:00 on that day.
    public static func pending(bills: [Bill], now: Date, notified: Set<String>, calendar cal: Calendar = .current) -> [PendingReminder] {
        let today = startOfDay(now, cal)
        guard now >= at(hour: reminderHour, on: today, cal) else { return [] }
        return bills.compactMap { bill in
            let d = nextDue(bill, now: now, calendar: cal)
            let days = cal.dateComponents([.day], from: today, to: d).day ?? -1
            guard days == 0 || days == leadDays else { return nil }
            let key = "\(bill.id)|\(dayKey(d, cal))|\(days)"
            return notified.contains(key) ? nil : PendingReminder(bill: bill, daysBefore: days, key: key)
        }
    }
    
    /// The next 09:00 moment (three days before, or on the due day) after `now`, across all bills
    public static func nextReminderTime(bills: [Bill], after now: Date, calendar cal: Calendar = .current) -> Date? {
        var best: Date?
        for bill in bills {
            for monthOffset in 0...2 {
                let ref = cal.date(byAdding: .month, value: monthOffset, to: now) ?? now
                let d = due(bill, inMonthOf: ref, cal)
                for lead in [leadDays, 0] {
                    let day = cal.date(byAdding: .day, value: -lead, to: d) ?? d
                    let t = at(hour: reminderHour, on: day, cal)
                    if t > now, best == nil || t < best! { best = t }
                }
            }
        }
        return best
    }
    
    /// Drops old keys so the log cannot grow forever
    public static func pruned(_ notified: Set<String>, now: Date, calendar cal: Calendar = .current) -> Set<String> {
        let cutoff = dayKey(cal.date(byAdding: .day, value: -40, to: now) ?? now, cal)
        return notified.filter { key in
            let parts = key.split(separator: "|")
            return parts.count == 3 && String(parts[1]) >= cutoff
        }
    }
    
    /// HUD text. Names only, never amounts, so nothing financial shows on a shared screen.
    public static func message(for reminders: [PendingReminder]) -> (title: String, subtitle: String) {
        let today = reminders.filter { $0.daysBefore == 0 }
        let soon = reminders.filter { $0.daysBefore != 0 }
        let main = today.isEmpty ? soon : today
        let names = main.map { $0.bill.name }
        let shown = names.prefix(3).joined(separator: ", ") + (names.count > 3 ? " dan \(names.count - 3) lainnya" : "")
        let title = today.isEmpty ? "Tagihan 3 hari lagi" : "Tagihan jatuh tempo hari ini"
        let extra = (!today.isEmpty && !soon.isEmpty) ? " · \(soon.count) lagi dalam 3 hari" : ""
        return (title, shown + extra)
    }
    
    public static func formatAmount(_ amount: Int) -> String {
        let digits = String(amount)
        var out = ""
        for (i, ch) in digits.reversed().enumerated() {
            if i > 0 && i % 3 == 0 { out.append(".") }
            out.append(ch)
        }
        return "Rp " + String(out.reversed())
    }
}
