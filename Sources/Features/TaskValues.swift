import Foundation

struct AppleReminderItem: Identifiable, Equatable {
    let id: String
    let title: String
    let list: String
    let due: Date?
    let completedAt: Date?
    let writable: Bool
}

/// The Pengingat tab: overdue first, then today, each keeping the fetch order.
struct ReminderSections {
    let overdue: [AppleReminderItem]
    let today: [AppleReminderItem]

    init(_ items: [AppleReminderItem], dayStart: Date) {
        overdue = items.filter { $0.due.map { $0 < dayStart } == true }
        today = items.filter { !($0.due.map { $0 < dayStart } == true) }
    }

    /// Right-hand detail: the due time when the reminder has one, otherwise its list.
    static func detail(_ item: AppleReminderItem, overdue: Bool, calendar: Calendar = .current) -> String {
        guard let due = item.due else { return item.list }
        if overdue {
            return due.formatted(.dateTime.day().month(.abbreviated).locale(Locale(identifier: "id_ID")))
        }
        let parts = calendar.dateComponents([.hour, .minute], from: due)
        return parts.hour == 0 && parts.minute == 0 ? item.list : AgendaDay.time(due)
    }
}

struct TaskDay {
    let pending: [AppleReminderItem]
    let completed: [AppleReminderItem]
    let day: DateInterval

    init(_ items: [AppleReminderItem], day: DateInterval) {
        self.day = day
        pending = items.filter { $0.completedAt == nil && $0.due.map { $0 < day.end } == true }
            .sorted { ($0.due ?? .distantFuture, $0.id) < ($1.due ?? .distantFuture, $1.id) }
        completed = items.filter { $0.completedAt.map { $0 >= day.start && $0 < day.end } == true }
            .sorted { ($0.completedAt ?? .distantPast, $0.id) > ($1.completedAt ?? .distantPast, $1.id) }
    }

    var total: Int { pending.count + completed.count }
    func isOverdue(_ item: AppleReminderItem) -> Bool { item.due.map { $0 < day.start } == true }
}

enum TaskCalendarPeriod: String, CaseIterable {
    case week = "Minggu"
    case month = "Bulan"

    private var component: Calendar.Component { self == .week ? .weekOfYear : .month }

    func shift(_ date: Date, by amount: Int, calendar: Calendar = .current) -> Date {
        calendar.date(byAdding: component, value: amount, to: date) ?? date
    }

    func days(around date: Date, calendar: Calendar = .current) -> (range: DateInterval, grid: [Date])? {
        var calendar = calendar
        calendar.firstWeekday = 2
        guard let range = calendar.dateInterval(of: component, for: date),
              let first = calendar.dateInterval(of: .weekOfYear, for: range.start)?.start,
              let last = calendar.date(byAdding: .day, value: -1, to: range.end),
              let end = calendar.dateInterval(of: .weekOfYear, for: last)?.end else { return nil }
        let count = calendar.dateComponents([.day], from: first, to: end).day ?? 0
        let grid = (0..<count).compactMap { calendar.date(byAdding: .day, value: $0, to: first) }
        return (range, grid)
    }
}

enum TasksLayout {
    static let padding: CGFloat = 14
    static let gap: CGFloat = 10
    static let summaryWidth: CGFloat = 110
    static let calendarWidth: CGFloat = 212

    static func showsCalendar(at width: CGFloat) -> Bool {
        // ponytail: Fixed columns for current presets. Revisit if task list controls grow.
        width >= 2 * padding + 2 * gap + summaryWidth + 208 + calendarWidth
    }
}
