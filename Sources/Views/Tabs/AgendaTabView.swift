import SwiftUI

struct AgendaTabView: View {
    @ObservedObject private var calendar = CalendarMeetingService.shared
    @Binding var addingEvent: Bool

    var body: some View {
        Group {
            if calendar.hasCalendarAccess && addingEvent {
                QuickEventForm(calendar: calendar) { addingEvent = false }
            } else if calendar.hasCalendarAccess {
                agendaList(AgendaDay.make(from: calendar.agendaEvents, on: calendar.agendaDate,
                                          hidden: calendar.hiddenCalendars))
            } else {
                Text("Izinkan akses Kalender di Pengaturan Sistem untuk melihat agenda.")
                    .foregroundColor(.white.opacity(0.5))
                    .padding(.top, 30)
                    .frame(maxWidth: .infinity)
            }
        }
        .font(.system(size: 11.5))
        .onAppear { calendar.setAgendaVisible(true) }
        .onDisappear { calendar.setAgendaVisible(false) }
    }

    private func agendaList(_ day: AgendaDay) -> some View {
        let now = calendar.agendaDate
        let nowIndex = day.nowIndex(at: now)
        return VStack(alignment: .leading, spacing: 4) {
            // All-day items stay pinned above the schedule so scrolling to "now" never hides them
            ForEach(day.allDay) { event in
                HStack(spacing: 6) {
                    Circle().fill(Color(cgColor: event.calendar.color)).frame(width: 6, height: 6)
                    Text("Sepanjang hari · \(event.title)").lineLimit(1)
                }
                .font(.system(size: 11))
                .foregroundColor(.white.opacity(0.55))
            }
            ScrollViewReader { proxy in
                ScrollView(.vertical, showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 2) {
                        ForEach(Array(day.timeline.enumerated()), id: \.element.id) { index, row in
                            if index == nowIndex { nowLine(now).id("now") }
                            switch row {
                            case .event(let event): eventRow(event, now: now)
                            case .free(let gap): freeRow(gap)
                            }
                        }
                        if nowIndex == day.timeline.count { nowLine(now).id("now") }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                // Keep the row just before "now" in view as well
                .onAppear { proxy.scrollTo("now", anchor: UnitPoint(x: 0.5, y: 0.4)) }
            }
        }
    }

    private func timeColumn(_ text: String, color: Color) -> some View {
        Text(text)
            .font(.system(size: 11.5, weight: .medium).monospacedDigit())
            .foregroundColor(color)
            .frame(width: 40, alignment: .leading)
    }

    private func nowLine(_ now: Date) -> some View {
        HStack(spacing: 0) {
            timeColumn(AgendaDay.time(now), color: .accentColor)
            Circle().fill(Color.accentColor).frame(width: 5, height: 5)
            Rectangle().fill(Color.accentColor).frame(height: 1)
        }
        .frame(height: 16)
        .accessibilityLabel("Sekarang \(AgendaDay.time(now))")
    }

    private func freeRow(_ gap: DateInterval) -> some View {
        HStack(spacing: 0) {
            timeColumn("", color: .clear)
            Text("Kosong \(AgendaDay.duration(gap.duration))")
                .font(.system(size: 10.5))
                .foregroundColor(.white.opacity(0.35))
                .padding(.leading, 12)
        }
        .padding(.vertical, 3)
        .help("\(AgendaDay.time(gap.start))–\(AgendaDay.time(gap.end))")
    }

    private func eventRow(_ event: AgendaEvent, now: Date) -> some View {
        let past = event.end <= now
        let ongoing = event.isOngoing(at: now)
        let tint = Color(cgColor: event.calendar.color)
        let detail = event.meeting.map { "s.d. \(AgendaDay.time(event.end)) · \($0.platform == .other ? "Panggilan video" : $0.platform.rawValue)" }
            ?? "s.d. \(AgendaDay.time(event.end)) · \(event.calendar.title)"
        return HStack(alignment: .top, spacing: 0) {
            timeColumn(AgendaDay.time(event.start), color: .white.opacity(past ? 0.3 : 0.9))
                .padding(.top, 5)
            HStack(spacing: 8) {
                VStack(alignment: .leading, spacing: 1) {
                    Text(event.title)
                        .font(.system(size: 11.5, weight: .semibold))
                        .lineLimit(1)
                    Text(detail)
                        .font(.system(size: 10.5))
                        .foregroundColor(.white.opacity(0.5))
                        .lineLimit(1)
                }
                Spacer(minLength: 4)
                if let meeting = event.meeting, !past {
                    Button(action: { calendar.joinMeeting(meeting) }) {
                        Text("Gabung")
                            .font(.system(size: 10.5, weight: .semibold))
                            .foregroundColor(.black)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 4)
                            .background(Color.green)
                            .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                    }
                    .buttonStyle(PlainButtonStyle())
                }
            }
            .padding(.leading, 9)
            .padding(.trailing, 6)
            .padding(.vertical, 4)
            .background(ongoing ? tint.opacity(0.16) : Color.clear)
            .overlay(Rectangle().fill(tint).frame(width: 3), alignment: .leading)
            .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
        }
        .opacity(past ? 0.45 : 1)
        .accessibilityElement(children: .combine)
        .accessibilityValue(ongoing ? "Berlangsung" : past ? "Sudah lewat" : "")
    }
}

struct AgendaSettingsCard: View {
    @ObservedObject private var calendar = CalendarMeetingService.shared

    var body: some View {
        SettingsCard("Agenda") {
            SettingsRow(title: "Acara berikutnya di notch ringkas",
                        subtitle: "Tampilkan judul singkat dan jam mulai acara hari ini.",
                        showDivider: true) {
                Toggle("Acara berikutnya di notch ringkas", isOn: $calendar.showsNextEvent).labelsHidden()
            }
            if calendar.calendars.isEmpty {
                Text(calendar.hasCalendarAccess ? "Tidak ada kalender." : "Akses Kalender diperlukan.")
                    .foregroundColor(.secondary)
                    .padding(10)
            } else {
                ForEach(calendar.calendars) { source in
                    SettingsRow(title: source.title, showDivider: source.id != calendar.calendars.last?.id) {
                        Toggle("Tampilkan \(source.title) di Agenda", isOn: Binding(
                            get: { !calendar.hiddenCalendars.contains(source.id) },
                            set: { calendar.setCalendar(source.id, visible: $0) }
                        )).labelsHidden()
                    }
                }
            }
        }
        .id("Agenda")
        .onAppear { calendar.setSettingsVisible(true) }
        .onDisappear { calendar.setSettingsVisible(false) }
    }
}
