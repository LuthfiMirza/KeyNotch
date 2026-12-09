import SwiftUI
import EventKit

struct AppleRemindersTabView: View {
    @ObservedObject var module: AppleRemindersModule
    @State private var title = ""
    @State private var dayOffset = 0
    @State private var listID = ""
    @State private var error: String?
    @State private var completing: Set<String> = []

    private static let dayNames = ["Hari ini", "Besok", "Lusa"]

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            if module.requestingAccess {
                message("Menunggu izin Pengingat…")
            } else if !module.hasAccess {
                message("Izinkan akses Pengingat di Pengaturan Sistem untuk melihat dan mengubah pengingat.")
            } else {
                if !module.lists.isEmpty { addField }
                if let error = error {
                    Text(error).font(.system(size: 10.5)).foregroundColor(.red).lineLimit(2)
                }
                if module.loading {
                    ProgressView().controlSize(.small).frame(maxWidth: .infinity).padding(.top, 24)
                } else if module.readFailed {
                    VStack(spacing: 6) {
                        Text("Pengingat gagal dimuat.").foregroundColor(.white.opacity(0.5))
                        Button("Coba lagi") { module.refresh() }
                            .buttonStyle(PlainButtonStyle())
                            .foregroundColor(.accentColor)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.top, 20)
                } else if module.items.isEmpty {
                    message("Tidak ada pengingat untuk hari ini.")
                } else {
                    list
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .font(.system(size: 11.5))
        .onAppear { module.setVisible(true); selectList() }
        .onDisappear { module.setVisible(false) }
        .onChange(of: module.lists.map(\.calendarIdentifier)) { _ in selectList() }
    }

    private func message(_ text: String) -> some View {
        Text(text)
            .foregroundColor(.white.opacity(0.45))
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
            .padding(.top, 30)
    }

    private var listTitle: String {
        module.lists.first { $0.calendarIdentifier == listID }?.title ?? ""
    }

    private var addField: some View {
        HStack(spacing: 6) {
            TextField("Pengingat baru, tekan Enter", text: $title, onCommit: add)
                .textFieldStyle(PlainTextFieldStyle())
                .foregroundColor(.white)
            Menu {
                Section("Tanggal") {
                    ForEach(0..<Self.dayNames.count, id: \.self) { offset in
                        Button(Self.dayNames[offset]) { dayOffset = offset }
                    }
                }
                Section("Daftar") {
                    ForEach(module.lists, id: \.calendarIdentifier) { list in
                        Button(list.title) { listID = list.calendarIdentifier }
                    }
                }
            } label: {
                Text("\(Self.dayNames[dayOffset]) · \(listTitle)")
                    .font(.system(size: 10.5))
                    .foregroundColor(.white.opacity(0.5))
            }
            .menuStyle(BorderlessButtonMenuStyle())
            .fixedSize()
            .help("Pilih tanggal dan daftar")
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(Color.white.opacity(0.08))
        .cornerRadius(8)
    }

    private var list: some View {
        let sections = ReminderSections(module.items, dayStart: Calendar.current.startOfDay(for: Date()))
        return ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 0) {
                if !sections.overdue.isEmpty {
                    header("Terlambat", color: .orange)
                    rows(sections.overdue, overdue: true)
                }
                if !sections.today.isEmpty {
                    if !sections.overdue.isEmpty { header("Hari ini", color: .white.opacity(0.45)).padding(.top, 6) }
                    rows(sections.today, overdue: false)
                }
            }
        }
    }

    private func header(_ text: String, color: Color) -> some View {
        Text(text)
            .font(.system(size: 10.5, weight: .medium))
            .foregroundColor(color)
            .padding(.bottom, 1)
    }

    private func rows(_ items: [AppleReminderItem], overdue: Bool) -> some View {
        ForEach(items) { item in
            reminderRow(item, overdue: overdue)
            if item.id != items.last?.id {
                Rectangle().fill(Color.white.opacity(0.08)).frame(height: 0.5)
            }
        }
    }

    private func reminderRow(_ item: AppleReminderItem, overdue: Bool) -> some View {
        let done = completing.contains(item.id)
        return HStack(spacing: 9) {
            Button(action: { complete(item) }) {
                Image(systemName: done ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 15))
                    .foregroundColor(done ? .green : overdue ? .orange : .white.opacity(0.45))
            }
            .buttonStyle(PlainButtonStyle())
            .accessibilityLabel("Tandai \(item.title) selesai")
            .disabled(!item.writable || done)

            Text(item.title)
                .foregroundColor(done ? .white.opacity(0.35) : .white)
                .strikethrough(done, color: .white.opacity(0.4))
                .lineLimit(1)
                .help(item.title)
            Spacer(minLength: 4)
            Text(ReminderSections.detail(item, overdue: overdue))
                .font(.system(size: 10.5).monospacedDigit())
                .foregroundColor(.white.opacity(0.45))
                .lineLimit(1)
        }
        .padding(.vertical, 5)
    }

    private func complete(_ item: AppleReminderItem) {
        withAnimation(.spring(response: 0.25, dampingFraction: 0.75)) { _ = completing.insert(item.id) }
        // A short beat so the tick is seen before the row leaves the list
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
            do {
                try module.complete(item)
                error = nil
            } catch {
                self.error = "Pengingat gagal diselesaikan. \(error.localizedDescription)"
            }
            completing.remove(item.id)
        }
    }

    private func selectList() {
        if !module.lists.contains(where: { $0.calendarIdentifier == listID }) {
            listID = module.lists.first?.calendarIdentifier ?? ""
        }
    }

    private func add() {
        guard !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        let due = Calendar.current.date(byAdding: .day, value: dayOffset, to: Date()) ?? Date()
        do {
            try module.add(title: title, due: due, listID: listID)
            title = ""
            dayOffset = 0
            error = nil
        } catch {
            self.error = "Pengingat gagal ditambahkan. \(error.localizedDescription)"
        }
    }
}
