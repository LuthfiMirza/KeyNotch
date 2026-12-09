import Foundation
import CoreGraphics

struct AgendaCalendar: Identifiable, Equatable {
    let id: String
    let title: String
    let color: CGColor
    let writable: Bool
}

struct AgendaEvent: Identifiable {
    // Recurring occurrences can share an EventKit identifier.
    let id: String
    let title: String
    let start: Date
    let end: Date
    let allDay: Bool
    let calendar: AgendaCalendar
    let meeting: MeetingItem?

    func isOngoing(at now: Date) -> Bool { start <= now && now < end }
}

struct AgendaDay {
    let allDay: [AgendaEvent]
    let timeline: [Row]

    enum Row: Identifiable {
        case event(AgendaEvent)
        case free(DateInterval)

        var id: String {
            switch self {
            case .event(let event): return "event-\(event.id)"
            case .free(let gap): return "free-\(gap.start.timeIntervalSinceReferenceDate)"
            }
        }
    }

    static func visible(_ events: [AgendaEvent], on date: Date, hidden: Set<String>,
                        calendar: Calendar) -> [AgendaEvent] {
        guard let day = calendar.dateInterval(of: .day, for: date) else { return [] }
        return events.filter {
            $0.start < day.end && $0.end > day.start && !hidden.contains($0.calendar.id)
        }.sorted { ($0.start, $0.end, $0.id) < ($1.start, $1.end, $1.id) }
    }

    static func make(from events: [AgendaEvent], on date: Date, hidden: Set<String>,
                     calendar: Calendar = .current) -> AgendaDay {
        let selected = visible(events, on: date, hidden: hidden, calendar: calendar)
        let timed = selected.filter { !$0.allDay }
        guard let start = calendar.date(bySettingHour: 8, minute: 0, second: 0, of: date),
              let end = calendar.date(bySettingHour: 22, minute: 0, second: 0, of: date) else {
            return AgendaDay(allDay: selected.filter(\.allDay), timeline: timed.map(Row.event))
        }
        var cursor = start
        var gaps: [DateInterval] = []
        for event in timed where event.start < end && event.end > start {
            if event.start.timeIntervalSince(cursor) >= 1800 {
                gaps.append(DateInterval(start: cursor, end: event.start))
            }
            cursor = max(cursor, event.end)
        }
        if end.timeIntervalSince(cursor) >= 1800 { gaps.append(DateInterval(start: cursor, end: end)) }
        let rows = timed.map(Row.event) + gaps.map(Row.free)
        return AgendaDay(allDay: selected.filter(\.allDay), timeline: rows.sorted { $0.start < $1.start })
    }

    /// Where the "now" line goes: before the first row that starts after `now`, or after the last row.
    func nowIndex(at now: Date) -> Int {
        timeline.firstIndex { $0.start > now } ?? timeline.count
    }

    /// "2 jam 30 menit", "45 menit", "3 jam"
    static func duration(_ seconds: TimeInterval) -> String {
        let minutes = Int((seconds / 60).rounded())
        let hours = minutes / 60, rest = minutes % 60
        if hours == 0 { return "\(rest) menit" }
        return rest == 0 ? "\(hours) jam" : "\(hours) jam \(rest) menit"
    }

    static func time(_ date: Date) -> String {
        let components = Calendar.current.dateComponents([.hour, .minute], from: date)
        return String(format: "%02d.%02d", components.hour ?? 0, components.minute ?? 0)
    }
}

extension AgendaDay.Row {
    var start: Date {
        switch self {
        case .event(let event): return event.start
        case .free(let gap): return gap.start
        }
    }
}
