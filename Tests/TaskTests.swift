import Foundation

@main
struct TaskTests {
    static func main() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Jakarta")!
        func date(_ day: Int, _ hour: Int = 0) -> Date {
            calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour))!
        }
        func item(_ id: String, due: Date? = nil, completed: Date? = nil) -> AppleReminderItem {
            AppleReminderItem(id: id, title: id, list: "Daftar", due: due, completedAt: completed, writable: true)
        }

        let day = calendar.dateInterval(of: .day, for: date(8, 12))!
        let yesterday = item("terlambat", due: date(7))
        let today = item("hari ini", due: date(8, 20))
        let justCompleted = item("selesai tadi", due: date(7), completed: date(8))
        let completedWithoutDue = item("selesai tanpa tanggal", completed: date(8, 12))
        let excluded = [
            item("besok", due: date(9)),
            item("tanpa tanggal"),
            item("selesai kemarin", due: date(8), completed: date(7, 23)),
            item("selesai besok", due: date(8), completed: date(9))
        ]
        let snapshot = TaskDay([today, completedWithoutDue, yesterday, justCompleted] + excluded, day: day)
        assert(snapshot.pending.map(\.id) == ["terlambat", "hari ini"])
        assert(snapshot.completed.map(\.id) == ["selesai tanpa tanggal", "selesai tadi"])
        assert(snapshot.total == 4 && snapshot.isOverdue(yesterday) && !snapshot.isOverdue(today))
        let reopened = TaskDay([item("selesai tadi", due: date(7)), today], day: day)
        assert(reopened.pending.count == 2 && reopened.completed.isEmpty && reopened.total == 2)

        let week = TaskCalendarPeriod.week.days(around: date(8), calendar: calendar)!
        assert(week.grid.count == 7 && week.range.start == date(7) && week.range.end == date(14))
        let month = TaskCalendarPeriod.month.days(around: date(8), calendar: calendar)!
        assert(month.grid.count == 35 && month.grid.first == date(0) && month.grid.last == date(34))
        assert(month.range.start == date(1) && month.range.end == date(32))
        assert(TaskCalendarPeriod.week.shift(date(8), by: 1, calendar: calendar) == date(15))
        let january = TaskCalendarPeriod.month.shift(date(31), by: 1, calendar: calendar)
        assert(calendar.component(.month, from: january) == 1 && calendar.component(.year, from: january) == 2027)
        let sections = ReminderSections([today, yesterday, item("tanpa tanggal")], dayStart: date(8))
        assert(sections.overdue.map(\.id) == ["terlambat"], "terlambat dipisah")
        assert(sections.today.map(\.id) == ["hari ini", "tanpa tanggal"], "sisanya hari ini, urutan tetap")
        let local = Calendar.current
        let midnight = local.startOfDay(for: Date())
        let timed = AppleReminderItem(id: "a", title: "a", list: "Kerja", due: local.date(byAdding: .hour, value: 15, to: midnight),
                                      completedAt: nil, writable: true)
        let dateOnly = AppleReminderItem(id: "b", title: "b", list: "Kerja", due: midnight, completedAt: nil, writable: true)
        assert(ReminderSections.detail(timed, overdue: false) == "15.00", "jam bila ada")
        assert(ReminderSections.detail(dateOnly, overdue: false) == "Kerja", "tanpa jam: nama daftar")
        assert(ReminderSections.detail(AppleReminderItem(id: "c", title: "c", list: "Pribadi", due: nil, completedAt: nil, writable: true),
                                       overdue: false) == "Pribadi", "tanpa tanggal: nama daftar")
        assert(ReminderSections.detail(dateOnly, overdue: true) != "Kerja", "terlambat: tanggal")
        calendar.timeZone = TimeZone(identifier: "America/New_York")!
        let daylight = calendar.date(from: DateComponents(year: 2026, month: 3, day: 8))!
        let dstWeek = TaskCalendarPeriod.week.days(around: daylight, calendar: calendar)!
        assert(dstWeek.grid.count == 7 && dstWeek.range.duration == 167 * 3600)
        assert(!TasksLayout.showsCalendar(at: 520) && !TasksLayout.showsCalendar(at: 540))
        assert(TasksLayout.showsCalendar(at: 600))
        print("Ringkasan tugas, centang-batal, rentang kalender, DST, dan layout lulus")
    }
}
