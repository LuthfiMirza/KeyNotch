import CoreGraphics
import Foundation

@main
struct WidgetTests {
    static func main() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Jakarta")!
        func day(_ number: Int, _ hour: Int = 0, _ minute: Int = 0) -> Date {
            calendar.date(from: DateComponents(year: 2026, month: 12, day: number, hour: hour, minute: minute))!
        }

        let now = day(8, 14)
        let week = WidgetValues.week(containing: now, calendar: calendar)!
        assert(week.start == day(7) && week.end == day(14))
        let source = AgendaCalendar(id: "kelas", title: "Kelas", color: CGColor(gray: 0.5, alpha: 1), writable: false)
        let other = AgendaCalendar(id: "keluarga", title: "Keluarga", color: CGColor(gray: 0.8, alpha: 1), writable: true)
        func event(_ id: String, start: Date, end: Date, source: AgendaCalendar, allDay: Bool = false) -> AgendaEvent {
            AgendaEvent(id: id, title: id, start: start, end: end, allDay: allDay, calendar: source, meeting: nil)
        }
        let events = [
            event("Sepekan lagi", start: day(14), end: day(14, 1), source: source),
            event("Besok", start: day(9), end: day(10), source: other, allDay: true),
            event("Kuliah", start: day(8, 16), end: day(8, 17), source: source),
            event("Lintas malam", start: day(7, 23), end: day(8, 1), source: source),
            event("Sepanjang hari", start: day(8), end: day(9), source: other, allDay: true)
        ]
        assert(WidgetValues.calendarDots(events, on: now, calendar: calendar).map(\.id) == ["kelas", "keluarga"])
        assert(WidgetValues.calendarDots(events, on: day(8, 23), calendar: calendar).count == 2)
        assert(WidgetValues.nextEvent(events, after: now, in: week)?.id == "Kuliah")
        assert(WidgetValues.nextEvent(events, after: day(8, 16), in: week)?.id == "Besok")
        assert(WidgetValues.nextEvent(events, after: day(9), in: week) == nil)

        let prayers = [PrayerTimeItem(id: "2", name: "Ashar", timeString: "15:00"),
                       PrayerTimeItem(id: "1", name: "Subuh", timeString: "04:20"),
                       PrayerTimeItem(id: "x", name: "Tidak valid", timeString: "08:67")]
        let schedule = WidgetValues.prayerSchedule(prayers, on: now, calendar: calendar)
        assert(schedule.map(\.date) == [day(8, 4, 20), day(8, 15), day(9, 4, 20), day(9, 15)])
        assert(schedule.first { $0.date > day(8, 15) }?.prayer.name == "Subuh")

        let newMoon = Date(timeIntervalSince1970: 947_182_440)
        let halfMonth = 29.530588853 * 43_200
        assert(WidgetValues.moonPhase(at: newMoon).name == "Bulan baru")
        assert(WidgetValues.moonPhase(at: newMoon.addingTimeInterval(-halfMonth)).name == "Purnama")
        assert(WidgetValues.moonPhase(at: newMoon.addingTimeInterval(halfMonth)).illumination > 0.99)
        let london = TimeZone(identifier: "Europe/London")!
        let tokyo = TimeZone(identifier: "Asia/Tokyo")!
        assert(WidgetValues.clock(now, timeZone: london) == "07.00")
        assert(WidgetValues.clock(now, timeZone: tokyo) == "16.00")
        let summer = calendar.date(from: DateComponents(year: 2026, month: 7, day: 8, hour: 14))!
        assert(WidgetValues.clock(summer, timeZone: london) == "08.00")

        let oldCache = Data(#"{"temperatureC":29,"weatherCode":1,"fetchedAt":0}"#.utf8)
        let legacy = try JSONDecoder().decode(WeatherSnapshot.self, from: oldCache)
        assert(legacy.temperatureC == 29 && legacy.highC == nil && legacy.lowC == nil)
        let response = Data(#"{"current":{"temperature_2m":28.5,"weather_code":2,"time":"2026-12-08T14:30"},"daily":{"time":["2026-12-07","2026-12-08"],"temperature_2m_max":[99,31.5],"temperature_2m_min":[null,22]}}"#.utf8)
        let weather = WeatherSnapshot.forecast(response, fetchedAt: now)
        assert(weather?.highC == 31.5 && weather?.lowC == 22 && weather?.temperatureC == 28.5)
        let missingHigh = Data(#"{"current":{"temperature_2m":28,"time":"2026-12-08T14:30"},"daily":{"time":["2026-12-08"],"temperature_2m_max":[null],"temperature_2m_min":[22]}}"#.utf8)
        assert(WeatherSnapshot.forecast(missingHigh, fetchedAt: now)?.highC == nil)
        assert(WeatherSnapshot.forecast(missingHigh, fetchedAt: now)?.lowC == 22)

        assert(WidgetChoices(stored: ["invalid", "moon"]) == .initial)
        assert(WidgetChoices(stored: ["week", "week"]) == .initial)
        assert(WidgetChoices.initial.choosing(.week, at: \.left) == WidgetChoices(left: .week, right: .weather))
        let domain = "KeyNotch.WidgetTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: domain)!
        defer { defaults.removePersistentDomain(forName: domain) }
        let module = WidgetsModule(defaults: defaults)
        module.start()
        module.choose(.moon, at: \.right)
        module.stop()
        module.choose(.water, at: \.right)
        let relaunched = WidgetsModule(defaults: defaults)
        relaunched.start()
        assert(relaunched.choices == WidgetChoices(left: .weather, right: .moon))
        print("Pilihan kartu, kalender, sholat, jam dunia, fase bulan, dan cuaca lulus")
    }
}
