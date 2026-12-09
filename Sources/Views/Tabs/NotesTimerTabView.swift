import SwiftUI

public struct NotesTimerTabView: View {
    @ObservedObject var reminders = ReminderService.shared
    @ObservedObject var pomodoro = PomodoroService.shared
    @ObservedObject var calendar = CalendarMeetingService.shared
    @ObservedObject private var modules = ModuleRegistry.shared
    @State private var section = "Catatan"
    @State private var newNoteText: String = ""
    @State private var hoveredNote: UUID?
    @State private var addingEvent = false
    
    public init() {}
    
    public var body: some View {
        VStack(spacing: 8) {
            sectionBar
            if section == "Agenda" {
                AgendaTabView(addingEvent: $addingEvent)
            } else if section == "Pengingat", let module = modules.module(AppleRemindersModule.id) as? AppleRemindersModule {
                AppleRemindersTabView(module: module)
            } else {
                notesAndTimer
            }
        }
        .padding(.horizontal, 14)
        .padding(.top, 2)
        .environment(\.colorScheme, .dark)
        .onChange(of: modules.isEnabled(AppleRemindersModule.id)) { enabled in
            if !enabled && section == "Pengingat" { section = "Catatan" }
        }
    }

    // MARK: - Section Bar

    private var sectionBar: some View {
        HStack(spacing: 16) {
            sectionButton("Daftar", tag: "Catatan")
            sectionButton("Agenda", tag: "Agenda")
            if modules.isEnabled(AppleRemindersModule.id) {
                sectionButton("Pengingat", tag: "Pengingat")
            }
            Spacer()
            if section == "Agenda" {
                Text(calendar.agendaDate.formatted(.dateTime.weekday(.wide).day().month(.abbreviated).locale(Locale(identifier: "id_ID"))))
                    .font(.system(size: 10.5))
                    .foregroundColor(.white.opacity(0.45))
                if calendar.hasCalendarAccess {
                    Button(action: { addingEvent.toggle() }) {
                        Image(systemName: addingEvent ? "xmark" : "plus")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundColor(.white.opacity(0.7))
                            .frame(width: 20, height: 20)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(PlainButtonStyle())
                    .help(addingEvent ? "Batal" : "Tambah acara")
                    .accessibilityLabel(addingEvent ? "Batal tambah acara" : "Tambah acara")
                }
            }
            if section == "Catatan" && reminders.completedCount > 0 {
                Button("Hapus yang selesai") {
                    withAnimation { reminders.clearCompleted() }
                }
                .buttonStyle(PlainButtonStyle())
                .font(.system(size: 10))
                .foregroundColor(.white.opacity(0.45))
            }
        }
        .frame(height: 20)
    }

    private func sectionButton(_ title: String, tag: String) -> some View {
        let selected = section == tag
        return Button(action: { section = tag }) {
            VStack(spacing: 3) {
                Text(title)
                    .font(.system(size: 12, weight: selected ? .semibold : .regular))
                    .foregroundColor(selected ? .white : .white.opacity(0.5))
                Capsule()
                    .fill(selected ? Color.accentColor : Color.clear)
                    .frame(height: 2)
            }
            .fixedSize()
            .contentShape(Rectangle())
        }
        .buttonStyle(PlainButtonStyle())
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private var notesAndTimer: some View {
        HStack(alignment: .top, spacing: 14) {
            notesColumn
                .frame(maxWidth: .infinity)
            timerCard
                .frame(width: 156)
        }
    }
    
    // MARK: - Notes Column
    
    private var notesColumn: some View {
        VStack(spacing: 7) {
            // Shown only when a meeting is actually scheduled
            if let meeting = calendar.nextMeeting {
                meetingBanner(meeting)
            }
            
            TextField("Tambah catatan, tekan Enter", text: $newNoteText, onCommit: addNote)
                .textFieldStyle(PlainTextFieldStyle())
                .font(.system(size: 11.5))
                .foregroundColor(.white)
                .padding(.horizontal, 10)
                .padding(.vertical, 7)
                .background(Color.white.opacity(0.08))
                .cornerRadius(8)
            
            ScrollView(.vertical, showsIndicators: false) {
                VStack(spacing: 0) {
                    if reminders.notes.isEmpty {
                        Text("Belum ada catatan.")
                            .font(.system(size: 11))
                            .foregroundColor(.white.opacity(0.4))
                            .padding(.top, calendar.nextMeeting != nil ? 14 : 36)
                    } else {
                        ForEach(reminders.notes) { note in
                            noteRow(note)
                            if note.id != reminders.notes.last?.id {
                                Rectangle().fill(Color.white.opacity(0.08)).frame(height: 0.5)
                            }
                        }
                    }
                }
            }
            .frame(height: calendar.nextMeeting != nil ? 76 : 128)
        }
    }
    
    // MARK: - 📅 Meeting Banner
    private func meetingBanner(_ meeting: MeetingItem) -> some View {
        HStack(spacing: 8) {
            // Platform Icon
            ZStack {
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(Color.green.opacity(0.18))
                    .frame(width: 26, height: 26)
                
                Image(systemName: meeting.platform.iconName)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(.green)
            }
            
            // Title & Countdown
            VStack(alignment: .leading, spacing: 2) {
                Text(meeting.title)
                    .font(.system(size: 11, weight: .bold))
                    .foregroundColor(.white)
                    .lineLimit(1)
                
                HStack(spacing: 4) {
                    Text(meeting.formattedTimeRange)
                        .font(.system(size: 9.5))
                        .foregroundColor(.white.opacity(0.55))
                    
                    Text("•")
                        .font(.system(size: 9.5))
                        .foregroundColor(.white.opacity(0.35))
                    
                    Text(meeting.statusLabel())
                        .font(.system(size: 9.5, weight: .semibold))
                        .foregroundColor(meeting.isOngoing ? .orange : .green)
                }
            }
            
            Spacer(minLength: 4)
            
            // 1-Click Join Button
            if meeting.meetingURL != nil {
                Button(action: {
                    calendar.joinMeeting(meeting)
                }) {
                    HStack(spacing: 4) {
                        Image(systemName: "video.fill")
                            .font(.system(size: 8.5, weight: .bold))
                        Text("Gabung")
                            .font(.system(size: 10, weight: .bold))
                    }
                    .foregroundColor(.black)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 4)
                    .background(Color.green)
                    .clipShape(Capsule())
                    .shadow(color: Color.green.opacity(0.4), radius: 3, x: 0, y: 1)
                }
                .buttonStyle(PlainButtonStyle())
            }
            
            // Dismiss / Selesai Button
            Button(action: {
                withAnimation {
                    calendar.dismissMeeting(meeting)
                }
            }) {
                Image(systemName: "xmark")
                    .font(.system(size: 8, weight: .bold))
                    .foregroundColor(.white.opacity(0.45))
                    .padding(5)
                    .background(Color.white.opacity(0.08))
                    .clipShape(Circle())
            }
            .buttonStyle(PlainButtonStyle())
            .help("Selesaikan / sembunyikan acara ini")
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(Color.white.opacity(0.06))
                .overlay(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .stroke(Color.green.opacity(0.25), lineWidth: 1)
                )
        )
    }
    
    private func noteRow(_ note: NoteItem) -> some View {
        HStack(spacing: 9) {
            Button(action: {
                withAnimation(.spring(response: 0.25, dampingFraction: 0.75)) {
                    reminders.toggleNote(note)
                }
            }) {
                Image(systemName: note.isCompleted ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 15))
                    .foregroundColor(note.isCompleted ? .green : .white.opacity(0.45))
            }
            .buttonStyle(PlainButtonStyle())
            .accessibilityLabel(note.isCompleted ? "Batalkan selesai untuk \(note.text)" : "Tandai \(note.text) selesai")
            
            Text(note.text)
                .font(.system(size: 11.5))
                .foregroundColor(note.isCompleted ? .white.opacity(0.35) : .white)
                .strikethrough(note.isCompleted, color: .white.opacity(0.4))
                .lineLimit(1)
                .help(note.text)
            
            Spacer(minLength: 4)
            
            // Faint until the pointer is on the row, so it stays findable even without hover
            Button(action: {
                withAnimation {
                    reminders.deleteNote(note)
                }
            }) {
                Image(systemName: "xmark")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundColor(.white.opacity(hoveredNote == note.id ? 0.8 : 0.15))
                    .frame(width: 18, height: 18)
                    .contentShape(Rectangle())
            }
            .buttonStyle(PlainButtonStyle())
            .accessibilityLabel("Hapus \(note.text)")
        }
        .padding(.vertical, 5)
        .contentShape(Rectangle())
        .onHover { inside in
            if inside { hoveredNote = note.id } else if hoveredNote == note.id { hoveredNote = nil }
        }
    }
    
    private func addNote() {
        let trimmed = newNoteText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        withAnimation {
            reminders.addNote(text: trimmed)
        }
        newNoteText = ""
    }
    
    // MARK: - Focus Timer
    
    private var timerCard: some View {
        VStack(spacing: 7) {
            Text(PomodoroService.displayName(pomodoro.currentPresetName))
                .font(.system(size: 11))
                .foregroundColor(.white.opacity(0.5))
            
            Text(pomodoro.formattedTime)
                .font(.system(size: 30, weight: .semibold, design: .rounded))
                .foregroundColor(.white)
                .monospacedDigit()
            
            ProgressView(value: min(max(pomodoro.progress, 0), 1))
                .progressViewStyle(LinearProgressViewStyle(tint: .green))
                .accessibilityLabel("Kemajuan timer")
            
            HStack(spacing: 6) {
                Button(action: { pomodoro.toggle() }) {
                    Text(pomodoro.isRunning ? "Jeda" : "Mulai")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(pomodoro.isRunning ? .white : .black)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 5)
                        .background(pomodoro.isRunning ? Color.white.opacity(0.2) : Color.green)
                        .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                }
                .buttonStyle(PlainButtonStyle())
                
                Button(action: { pomodoro.reset() }) {
                    Image(systemName: "arrow.counterclockwise")
                        .font(.system(size: 11))
                        .foregroundColor(.white.opacity(0.7))
                        .frame(width: 26, height: 24)
                        .background(Color.white.opacity(0.08))
                        .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                }
                .buttonStyle(PlainButtonStyle())
                .help("Ulangi dari awal")
                .accessibilityLabel("Ulangi timer")
            }
            
            HStack(spacing: 4) {
                presetButton(minutes: 5, title: "Short Break")
                presetButton(minutes: 15, title: "Long Break")
                presetButton(minutes: pomodoro.defaultPomodoroMinutes, title: "Pomodoro")
                Button(action: { pomodoro.addMinutes(5) }) {
                    chip("+5", selected: false)
                }
                .buttonStyle(PlainButtonStyle())
                .help("Tambah 5 menit")
            }
        }
        .padding(10)
        .background(Color.white.opacity(0.05))
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
    
    private func presetButton(minutes: Int, title: String) -> some View {
        Button(action: {
            pomodoro.setPreset(name: title, minutes: minutes)
        }) {
            chip("\(minutes)", selected: pomodoro.totalDuration == minutes * 60)
        }
        .buttonStyle(PlainButtonStyle())
        .help("\(PomodoroService.displayName(title)), \(minutes) menit")
    }
    
    private func chip(_ text: String, selected: Bool) -> some View {
        Text(text)
            .font(.system(size: 10.5, weight: .semibold, design: .rounded))
            .foregroundColor(selected ? .white : .white.opacity(0.5))
            .frame(maxWidth: .infinity)
            .padding(.vertical, 3)
            .background(Color.white.opacity(selected ? 0.18 : 0))
            .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
            .contentShape(Rectangle())
    }
}
