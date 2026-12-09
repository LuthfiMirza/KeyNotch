import Foundation
import CoreGraphics

@main
struct AgendaTests {
    static func main() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Jakarta")!
        func date(_ day: Int, _ hour: Int = 0, _ minute: Int = 0) -> Date {
            calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour, minute: minute))!
        }
        func event(_ id: String, _ start: Date, _ end: Date, allDay: Bool = false, source: String = "kelas") -> AgendaEvent {
            let color = CGColor(gray: 0, alpha: 1)
            return AgendaEvent(id: id, title: id, start: start, end: end, allDay: allDay,
                               calendar: AgendaCalendar(id: source, title: source, color: color, writable: true),
                               meeting: nil)
        }
        let events = [
            event("lanjut besok", date(8, 21), date(9, 2)),
            event("acara paralel", date(8, 9, 30), date(8, 10, 30)),
            event("tersembunyi", date(8, 11), date(8, 13), source: "pribadi"),
            event("selesai tepat tengah malam", date(7, 20), date(8)),
            event("sepanjang hari", date(7), date(9), allDay: true),
            event("lintas hari", date(7, 23), date(8, 8, 15)),
            event("pagi", date(8, 8, 45), date(8, 10)),
            event("mulai besok", date(9), date(9, 9)),
            event("jeda pendek", date(8, 10, 45), date(8, 11)),
        ]
        let now = date(8, 8)
        let day = AgendaDay.make(from: events, on: now, hidden: ["pribadi"], calendar: calendar)
        assert(day.allDay.map(\.id) == ["sepanjang hari"])
        let ids = day.timeline.compactMap { if case .event(let event) = $0 { return event.id }; return nil }
        assert(ids == ["lintas hari", "pagi", "acara paralel", "jeda pendek", "lanjut besok"])
        let gaps = day.timeline.compactMap { if case .free(let interval) = $0 { return interval }; return nil }
        assert(gaps == [DateInterval(start: date(8, 8, 15), end: date(8, 8, 45)),
                        DateInterval(start: date(8, 11), end: date(8, 21))])
        assert(events[5].isOngoing(at: now) && !events[5].isOngoing(at: date(8, 8, 15)))
        let empty = AgendaDay.make(from: [], on: now, hidden: [], calendar: calendar)
        assert(empty.timeline.count == 1)
        guard case .free(let fullDay) = empty.timeline[0] else { fatalError("Celah sepanjang jam agenda hilang") }
        assert(fullDay.start == date(8, 8) && fullDay.end == date(8, 22))

        assert(day.nowIndex(at: date(8, 8, 30)) == 2, "garis sekarang sesudah celah pagi")
        assert(day.nowIndex(at: date(7, 22)) == 0 && day.nowIndex(at: date(8, 23)) == day.timeline.count, "ujung")
        assert(AgendaDay.duration(9000) == "2 jam 30 menit" && AgendaDay.duration(2700) == "45 menit"
               && AgendaDay.duration(10800) == "3 jam", "durasi kosong")

        for flags in 0..<32 {
            let hasEvent = flags & 16 != 0
            let showsAgenda = CompactLayout.showsAgenda(hasEvent: hasEvent, meeting: flags & 8 != 0,
                                                        transfer: flags & 4 != 0, privacy: flags & 2 != 0,
                                                        music: flags & 1 != 0)
            assert(showsAgenda == (flags == 16))
        }
        let layout = CompactLayout(notchWidth: 210, hasPhysicalNotch: false, showsTimer: true,
                                   characterCount: 2, hasWideRight: false, showsAgenda: true)
        assert(layout.right == 100 && layout.width == 292)
        assert(layout.width / 2 - layout.right - CompactLayout.edgePadding - CompactLayout.clockWidth / 2
               == CompactLayout.minimumGap)
        let physical = CompactLayout(notchWidth: 188, hasPhysicalNotch: true, showsTimer: false,
                                     characterCount: 0, hasWideRight: false, showsAgenda: true)
        assert(physical.width == 188 && physical.right == 60)
        let meeting = MeetingItem(title: "Sync", startDate: date(8, 13), endDate: date(8, 14),
                                  meetingURL: nil, platform: .googleMeet)
        assert(meeting.compactLabel(at: date(8, 12, 52)) == AgendaDay.time(meeting.startDate), "sebelum mulai: jam mulai")
        assert(meeting.compactLabel(at: date(8, 13, 20)) == "s.d. " + AgendaDay.time(meeting.endDate), "berlangsung: jam selesai")
        assert(meeting.compactLabel(at: date(8, 12, 52)) == meeting.compactLabel(at: date(8, 12, 58)), "tidak berubah per menit")
        assert(meeting.statusLabel(at: date(8, 13, 20)) == "Berlangsung" && meeting.statusLabel(at: date(8, 12)) == "Berikutnya", "status")
        assert(meeting.formattedTimeRange == AgendaDay.time(meeting.startDate) + "–" + AgendaDay.time(meeting.endDate), "rentang jam")
        print("Agenda, prioritas slot, dan layout lulus")
    }
}
