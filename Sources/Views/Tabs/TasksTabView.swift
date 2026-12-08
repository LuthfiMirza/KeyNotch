import SwiftUI
import EventKit

struct TasksTabView: View {
    let tasks: TasksModule
    @ObservedObject var reminders: AppleRemindersModule
    @State private var draft: Draft?
    @State private var error: String?

    private struct Draft {
        var item: AppleReminderItem?
        var title: String
        var due: Date
        var hasDate: Bool
        var listID: String
    }

    var body: some View {
        GeometryReader { geometry in
            HStack(alignment: .top, spacing: TasksLayout.gap) {
                summary
                    .frame(width: TasksLayout.summaryWidth)
                if draft != nil {
                    editor
                } else {
                    taskList
                }
                if TasksLayout.showsCalendar(at: geometry.size.width) && draft == nil {
                    TasksCalendarView()
                        .frame(width: TasksLayout.calendarWidth)
                }
            }
            .padding(.horizontal, TasksLayout.padding)
            .padding(.vertical, 5)
        }
        .font(.system(size: 12))
        .environment(\.colorScheme, .dark)
        .onAppear { tasks.show(using: reminders) }
        .onDisappear {
            tasks.hide()
            IslandState.shared.isEditingTask = false
        }
    }

    private var summary: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let day = reminders.taskDay, !reminders.readFailed {
                Text("\(day.completed.count)/\(day.total)")
                    .font(.system(size: 29, weight: .semibold, design: .rounded)).monospacedDigit()
                    .accessibilityLabel("\(day.completed.count) dari \(day.total)")
                Text("Selesai hari ini").foregroundColor(.secondary)
            } else {
                Text("Selesai hari ini").foregroundColor(.secondary)
            }
            Button {
                openEditor()
            } label: {
                Label("Tambah", systemImage: "plus").lineLimit(1)
            }
            .buttonStyle(.borderedProminent)
            .accessibilityLabel("Tambah tugas")
            .tint(.mint)
            .disabled(!reminders.hasAccess || reminders.lists.isEmpty || draft != nil)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(9)
        .background(RoundedRectangle(cornerRadius: 13).fill(Color.mint.opacity(0.10)))
    }

    private var taskList: some View {
        VStack(alignment: .leading, spacing: 6) {
            if let error = error { Text(error).foregroundColor(.orange) }
            if reminders.requestingAccess {
                Text("Menunggu izin Pengingat…")
            } else if !reminders.hasAccess {
                Text("Izinkan Pengingat untuk KeyNotch di Pengaturan Sistem → Privasi & Keamanan.")
                    .foregroundColor(.secondary)
            } else if reminders.readFailed {
                Text("Tugas gagal dimuat.")
                Button("Coba lagi") { reminders.refresh() }
            } else if let day = reminders.taskDay {
                if day.total == 0 {
                    Text("Tidak ada tugas hari ini atau yang terlambat.").foregroundColor(.secondary)
                } else {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 6) {
                            ForEach(day.pending) { item in
                                row(item, overdue: day.isOverdue(item))
                            }
                            if !day.completed.isEmpty {
                                Text("Selesai hari ini").font(.caption).foregroundColor(.secondary)
                                ForEach(day.completed) { row($0, overdue: false) }
                            }
                        }
                    }
                }
            } else {
                ProgressView("Memuat tugas…").controlSize(.small)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private func row(_ item: AppleReminderItem, overdue: Bool) -> some View {
        let completed = item.completedAt != nil
        return HStack(spacing: 7) {
            Button {
                perform("Status tugas gagal diubah.") { try reminders.setCompleted(!completed, item: item) }
            } label: {
                Image(systemName: completed ? "checkmark.circle.fill" : "circle")
                    .foregroundColor(completed ? .mint : .secondary)
                    .frame(width: 22, height: 22)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(completed ? "Batalkan selesai untuk \(item.title)" : "Tandai \(item.title) selesai")
            .disabled(!item.writable)

            VStack(alignment: .leading, spacing: 2) {
                Text(item.title).foregroundColor(completed ? .secondary : .primary).lineLimit(1)
                HStack(spacing: 4) {
                    if overdue { Text("Terlambat").foregroundColor(.orange) }
                    if let due = item.due {
                        Text(due.formatted(.dateTime.day().month(.abbreviated).locale(tasksLocale)))
                    }
                    Text(item.list).lineLimit(1)
                }
                .font(.caption)
                .foregroundColor(.secondary)
            }
            Spacer(minLength: 4)
            Button {
                openEditor(item)
            } label: {
                Image(systemName: "pencil").frame(width: 22, height: 22)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Ubah \(item.title)")
            .disabled(!item.writable)
        }
        .padding(.horizontal, 5)
        .padding(.vertical, 4)
        .background(RoundedRectangle(cornerRadius: 7).fill(.white.opacity(0.07)))
    }

    private var editor: some View {
        let selection = Binding(
            get: { draft ?? Draft(item: nil, title: "", due: Date(), hasDate: true, listID: "") },
            set: { draft = $0 }
        )
        return VStack(alignment: .leading, spacing: 8) {
            Text(draft?.item == nil ? "Tambah tugas" : "Ubah tugas").fontWeight(.semibold)
            TextField("Judul tugas", text: selection.title)
            HStack {
                if draft?.item != nil { Toggle("Jatuh tempo", isOn: selection.hasDate) }
                if draft?.hasDate == true {
                    DatePicker("Tanggal", selection: selection.due, displayedComponents: .date)
                        .datePickerStyle(.field)
                        .environment(\.locale, tasksLocale)
                }
            }
            if draft?.item == nil {
                Picker("Daftar", selection: selection.listID) {
                    ForEach(reminders.lists, id: \.calendarIdentifier) { Text($0.title).tag($0.calendarIdentifier) }
                }
            }
            HStack {
                Button("Batal", action: closeEditor)
                Button("Simpan", action: save)
                    .disabled(selection.title.wrappedValue.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                              || (draft?.item == nil && !reminders.lists.contains { $0.calendarIdentifier == draft?.listID }))
            }
            if let error = error { Text(error).foregroundColor(.orange) }
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
    }

    private func openEditor(_ item: AppleReminderItem? = nil) {
        error = nil
        draft = Draft(item: item, title: item?.title ?? "", due: item?.due ?? Date(),
                      hasDate: item == nil || item?.due != nil,
                      listID: reminders.lists.first?.calendarIdentifier ?? "")
        IslandState.shared.isEditingTask = true
    }

    private func closeEditor() {
        draft = nil
        error = nil
        IslandState.shared.isEditingTask = false
    }

    private func save() {
        guard let draft = draft else { return }
        perform("Tugas gagal disimpan.") {
            if let item = draft.item {
                try reminders.edit(item, title: draft.title, due: draft.hasDate ? draft.due : nil)
            } else {
                try reminders.add(title: draft.title, due: draft.due, listID: draft.listID)
            }
            closeEditor()
        }
    }

    private func perform(_ message: String, _ action: () throws -> Void) {
        do {
            try action()
            error = nil
        } catch {
            self.error = "\(message) \(error.localizedDescription)"
        }
    }
}

private let tasksLocale = Locale(identifier: "id_ID")

private struct TasksCalendarView: View {
    private let service = CalendarMeetingService.shared
    @State private var events: [AgendaEvent] = []
    @State private var hasAccess = false
    @State private var date = Date()
    @State private var today = Date()
    @State private var period = TaskCalendarPeriod.month

    private var grid: (range: DateInterval, grid: [Date])? { period.days(around: date) }

    var body: some View {
        VStack(spacing: 5) {
            Picker("Tampilan kalender", selection: $period) {
                ForEach(TaskCalendarPeriod.allCases, id: \.self) { Text($0.rawValue).tag($0) }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            HStack {
                arrow(-1, icon: "chevron.left", title: "Periode sebelumnya")
                Spacer(minLength: 1)
                Text(heading).fontWeight(.semibold).lineLimit(1)
                Spacer(minLength: 1)
                arrow(1, icon: "chevron.right", title: "Periode berikutnya")
            }
            if let grid = grid {
                HStack(spacing: 0) {
                    ForEach(Array(grid.grid.prefix(7)), id: \.self) { day in
                        Text(day.formatted(.dateTime.weekday(.abbreviated).locale(tasksLocale)))
                            .font(.system(size: 9)).foregroundColor(.secondary)
                            .frame(maxWidth: .infinity)
                    }
                }
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 0), count: 7), spacing: 2) {
                    ForEach(grid.grid, id: \.self) { day in
                        cell(day, range: grid.range)
                    }
                }
            }
            if !hasAccess {
                Text("Izinkan Kalender untuk melihat titik acara.")
                    .font(.caption2).foregroundColor(.secondary)
            }
        }
        .padding(7)
        .background(RoundedRectangle(cornerRadius: 13).fill(.white.opacity(0.07)))
        .onAppear(perform: refresh)
        .onChange(of: grid?.range) { _ in refresh() }
        .onReceive(service.agendaChanges) { _ in refresh() }
        .onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged)) { _ in
            today = Date()
        }
        .onReceive(NotificationCenter.default.publisher(for: .NSSystemTimeZoneDidChange)) { _ in
            today = Date()
            refresh()
        }
    }

    private var heading: String {
        if period == .week, let grid = grid, let start = grid.grid.first, let end = grid.grid.last {
            let format = Date.FormatStyle().day().month(.abbreviated).locale(tasksLocale)
            return "\(start.formatted(format)) – \(end.formatted(format))"
        }
        return date.formatted(.dateTime.month(.wide).year().locale(tasksLocale))
    }

    private func arrow(_ amount: Int, icon: String, title: String) -> some View {
        Button {
            date = period.shift(date, by: amount)
        } label: {
            Image(systemName: icon).frame(width: 21, height: 19)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
    }

    private func cell(_ day: Date, range: DateInterval) -> some View {
        let isToday = Calendar.current.isDate(day, inSameDayAs: today)
        let inRange = day >= range.start && day < range.end
        let calendars = inRange ? WidgetValues.calendarDots(events, on: day) : []
        return VStack(spacing: 1) {
            Text(day.formatted(.dateTime.day().locale(tasksLocale)))
                .font(.system(size: 11, weight: isToday ? .bold : .regular)).monospacedDigit()
                .foregroundColor(inRange ? .primary : .secondary)
            HStack(spacing: 2) {
                ForEach(calendars.prefix(3)) { calendar in
                    Circle().fill(Color(cgColor: calendar.color)).frame(width: 3, height: 3)
                }
            }
            .frame(height: 3)
        }
        .frame(maxWidth: .infinity)
        .background(isToday ? Color.mint.opacity(0.23) : .clear)
        .clipShape(RoundedRectangle(cornerRadius: 4))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(([day.formatted(.dateTime.weekday(.wide).day().month(.wide).locale(tasksLocale))]
                             + calendars.map(\.title)).joined(separator: ", "))
    }

    private func refresh() {
        hasAccess = service.hasCalendarAccess
        events = grid.map { service.agendaEvents(in: $0.range) } ?? []
    }
}
