import SwiftUI
import EventKit

struct AppleRemindersTabView: View {
    @ObservedObject var module: AppleRemindersModule
    @State private var title = ""
    @State private var due = Date()
    @State private var listID = ""
    @State private var error: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if module.requestingAccess {
                Text("Menunggu izin Pengingat…")
            } else if !module.hasAccess {
                Text("Izinkan akses Pengingat di Pengaturan Sistem untuk melihat dan mengubah pengingat.")
            } else {
                if !module.lists.isEmpty { addForm }
                if let error = error { Text(error).foregroundColor(.red) }
                if module.loading {
                    ProgressView("Memuat pengingat…").controlSize(.small)
                } else if module.readFailed {
                    Text("Pengingat gagal dimuat.")
                    Button("Coba lagi") { module.refresh() }
                } else if module.items.isEmpty {
                    Text("Tidak ada pengingat hari ini atau yang terlambat.").foregroundColor(.secondary)
                } else {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 6) {
                            ForEach(module.items) { item in reminderRow(item) }
                        }
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .font(.system(size: 11))
        .onAppear { module.setVisible(true); selectList() }
        .onDisappear { module.setVisible(false) }
        .onChange(of: module.lists.map(\.calendarIdentifier)) { _ in selectList() }
    }

    private var addForm: some View {
        HStack {
            TextField("Judul pengingat", text: $title)
            DatePicker("Tanggal jatuh tempo", selection: $due, displayedComponents: .date)
                .datePickerStyle(.field)
                .environment(\.locale, Locale(identifier: "id_ID"))
            Picker("Daftar", selection: $listID) {
                ForEach(module.lists, id: \.calendarIdentifier) { Text($0.title).tag($0.calendarIdentifier) }
            }
            Button("Tambah", action: add)
                .disabled(listID.isEmpty || title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        }
    }

    private func reminderRow(_ item: AppleReminderItem) -> some View {
        HStack(spacing: 7) {
            Button {
                do {
                    try module.complete(item)
                    error = nil
                } catch {
                    self.error = "Pengingat gagal diselesaikan. \(error.localizedDescription)"
                }
            } label: {
                Image(systemName: "circle").frame(width: 22, height: 18)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Tandai \(item.title) selesai")
            .disabled(!item.writable)

            Text(item.title).fontWeight(.semibold).lineLimit(1)
            Spacer(minLength: 4)
            Text(item.list).foregroundColor(.secondary).lineLimit(1)
            if let due = item.due, due < Calendar.current.startOfDay(for: Date()) {
                Text("Terlambat · \(due.formatted(.dateTime.day().month(.abbreviated).locale(Locale(identifier: "id_ID"))))")
                    .foregroundColor(.orange)
            } else {
                Text("Hari ini").foregroundColor(.secondary)
            }
        }
    }

    private func selectList() {
        if !module.lists.contains(where: { $0.calendarIdentifier == listID }) {
            listID = module.lists.first?.calendarIdentifier ?? ""
        }
    }

    private func add() {
        do {
            try module.add(title: title, due: due, listID: listID)
            title = ""
            error = nil
        } catch {
            self.error = "Pengingat gagal ditambahkan. \(error.localizedDescription)"
        }
    }
}
