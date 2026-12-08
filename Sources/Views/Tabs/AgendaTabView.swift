import SwiftUI

struct AgendaTabView: View {
    @ObservedObject private var calendar = CalendarMeetingService.shared
    @State private var addingEvent = false

    var body: some View {
        Group {
            if calendar.hasCalendarAccess && addingEvent {
                QuickEventForm(calendar: calendar) { addingEvent = false }
            } else if calendar.hasCalendarAccess {
                let day = AgendaDay.make(from: calendar.agendaEvents, on: calendar.agendaDate,
                                         hidden: calendar.hiddenCalendars)
                VStack(alignment: .leading, spacing: 5) {
                    HStack {
                        Spacer()
                        Button("Tambah acara") { addingEvent = true }
                    }
                    agendaList(day)
                }
            } else {
                Text("Izinkan akses Kalender di Pengaturan Sistem untuk melihat agenda.")
                    .foregroundColor(.secondary)
            }
        }
        .font(.system(size: 11))
        .onAppear { calendar.setAgendaVisible(true) }
        .onDisappear { calendar.setAgendaVisible(false) }
    }

    private func agendaList(_ day: AgendaDay) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 6) {
                ForEach(day.allDay) { eventRow($0) }
                ForEach(day.timeline) { row in
                    switch row {
                    case .event(let event):
                        eventRow(event)
                    case .free(let gap):
                        Label("Kosong \(AgendaDay.time(gap.start))–\(AgendaDay.time(gap.end))", systemImage: "clock")
                            .foregroundColor(.secondary)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func eventRow(_ event: AgendaEvent) -> some View {
        HStack(spacing: 7) {
            Circle().fill(Color(cgColor: event.calendar.color)).frame(width: 7, height: 7)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(event.title).fontWeight(.semibold).lineLimit(1)
                let time = event.allDay ? "Sepanjang hari" : "\(AgendaDay.time(event.start))–\(AgendaDay.time(event.end))"
                Text("\(time) · \(event.calendar.title)").foregroundColor(.secondary).lineLimit(1)
            }
            Spacer(minLength: 4)
            if event.isOngoing(at: calendar.agendaDate) {
                Text("Berlangsung").foregroundColor(.green)
            }
            if let meeting = event.meeting {
                Button("Gabung") { calendar.joinMeeting(meeting) }
            }
        }
        .padding(.vertical, 3)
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
