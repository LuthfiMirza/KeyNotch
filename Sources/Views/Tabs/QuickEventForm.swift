import SwiftUI

struct QuickEventForm: View {
    @ObservedObject var calendar: CalendarMeetingService
    let close: () -> Void
    @State private var title = ""
    @State private var start = Date()
    @State private var duration = 30
    @State private var calendarID = ""
    @State private var confirming = false
    @State private var error: String?

    private var writable: [AgendaCalendar] { calendar.calendars.filter(\.writable) }
    private var selected: AgendaCalendar? { writable.first { $0.id == calendarID } }
    private var trimmedTitle: String { title.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 7) {
                if confirming {
                    Text("Simpan acara ini?").fontWeight(.semibold)
                    Text(trimmedTitle)
                    Text("\(start.formatted(.dateTime.day().month(.wide).year().locale(Locale(identifier: "id_ID")))) · \(AgendaDay.time(start)) · \(duration) menit")
                    Text(selected?.title ?? "Kalender tidak tersedia").foregroundColor(.secondary)
                    HStack {
                        Button("Kembali") { confirming = false; error = nil }
                        Button("Simpan acara", action: save)
                            .disabled(selected == nil)
                    }
                } else {
                    TextField("Judul acara", text: $title)
                    HStack {
                        DatePicker("Tanggal", selection: $start, displayedComponents: .date)
                        DatePicker("Jam mulai", selection: $start, displayedComponents: .hourAndMinute)
                    }
                    .datePickerStyle(.field)
                    .environment(\.locale, Locale(identifier: "id_ID"))
                    HStack {
                        Picker("Durasi", selection: $duration) {
                            ForEach([15, 30, 45, 60, 90, 120], id: \.self) { minutes in
                                Text("\(minutes) menit").tag(minutes)
                            }
                        }
                        Picker("Kalender", selection: $calendarID) {
                            if writable.isEmpty { Text("Tidak ada kalender yang bisa ditulis").tag("") }
                            ForEach(writable) { Text($0.title).tag($0.id) }
                        }
                    }
                    HStack {
                        Button("Batal", action: close)
                        Button("Tinjau acara") { confirming = true; error = nil }
                            .disabled(trimmedTitle.isEmpty || selected == nil)
                    }
                }
                if let error = error { Text(error).foregroundColor(.red) }
            }
            .padding(2)
        }
        .onAppear(perform: selectAvailableCalendar)
        .onChange(of: writable.map(\.id)) { _ in selectAvailableCalendar() }
    }

    private func selectAvailableCalendar() {
        guard selected == nil else { return }
        if confirming {
            confirming = false
            error = "Kalender tujuan berubah. Pilih kalender lagi."
        }
        calendarID = writable.first?.id ?? ""
    }

    private func save() {
        do {
            try calendar.addEvent(title: trimmedTitle, start: start, duration: duration, calendarID: calendarID)
            close()
        } catch {
            self.error = "Acara gagal disimpan. \(error.localizedDescription)"
        }
    }
}
