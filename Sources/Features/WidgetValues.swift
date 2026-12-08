import Foundation

enum WidgetValues {
    static func week(containing date: Date, calendar: Calendar = .current) -> DateInterval? {
        var calendar = calendar
        calendar.firstWeekday = 2
        return calendar.dateInterval(of: .weekOfYear, for: date)
    }

    static func nextEvent(_ events: [AgendaEvent], after date: Date, in week: DateInterval) -> AgendaEvent? {
        events.filter { $0.start > date && $0.start < week.end && $0.start >= week.start }
            .min { ($0.start, $0.id) < ($1.start, $1.id) }
    }

    static func calendarDots(_ events: [AgendaEvent], on date: Date, calendar: Calendar = .current) -> [AgendaCalendar] {
        var seen = Set<String>()
        return AgendaDay.visible(events, on: date, hidden: [], calendar: calendar).compactMap {
            seen.insert($0.calendar.id).inserted ? $0.calendar : nil
        }
    }

    static func prayerSchedule(_ prayers: [PrayerTimeItem], on date: Date, calendar: Calendar = .current)
    -> [(prayer: PrayerTimeItem, date: Date)] {
        guard let tomorrow = calendar.date(byAdding: .day, value: 1, to: date) else { return [] }
        return [date, tomorrow].flatMap { day in
            prayers.compactMap { prayer in
                let parts = prayer.timeString.split(separator: ":").compactMap { Int($0) }
                guard parts.count == 2, (0..<24).contains(parts[0]), (0..<60).contains(parts[1]),
                      let time = calendar.date(bySettingHour: parts[0], minute: parts[1], second: 0, of: day),
                      calendar.isDate(time, inSameDayAs: day) else { return nil }
                return (prayer, time)
            }
        }.sorted { $0.date < $1.date }
    }

    static func moonPhase(at date: Date) -> (name: String, illumination: Double) {
        // ponytail: Mean synodic month, sufficient for a phase label. Use ephemerides for exact phase times.
        let newMoon = Date(timeIntervalSince1970: 947_182_440) // 2000-01-06 18:14 UTC
        let cycle = date.timeIntervalSince(newMoon) / (29.530588853 * 86_400)
        let fraction = cycle - floor(cycle)
        let names = ["Bulan baru", "Sabit awal", "Kuartal pertama", "Cembung awal",
                     "Purnama", "Cembung akhir", "Kuartal terakhir", "Sabit akhir"]
        return (names[Int((fraction * 8).rounded()) % 8], (1 - cos(2 * .pi * fraction)) / 2)
    }

    static func clock(_ date: Date, timeZone: TimeZone) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let time = calendar.dateComponents([.hour, .minute], from: date)
        return String(format: "%02d.%02d", time.hour ?? 0, time.minute ?? 0)
    }
}
