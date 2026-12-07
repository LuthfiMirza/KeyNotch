import SwiftUI

struct CharacterSettingsSection: View {
    static let notchTitle = "Tampilkan karakter di notch ringkas"

    static let walkTitle = "Jalan di samping notch"
    static let eatTitle = "Makan dengan matcha"
    static let headTitle = "Kepala saat jalan"
    static let activitiesTitle = "Aktivitas"
    static let autoTitle = "Aktivitas otomatis"

    @ObservedObject private var state = IslandState.shared
    @State private var selectedID: UUID?
    @State private var confirmDeletion = false
    @State private var blockedReason: String?

    private var roster: CharacterRoster { state.characterRoster }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            let selected = roster.characters.first { $0.id == selectedID } ?? roster.characters.first
            SettingsCard {
                SettingsRow(title: "Karakter saya", showDivider: false, stacked: true) {
                    HStack(spacing: 8) {
                        ForEach(roster.characters) { profile in
                            characterCard(profile, selected: profile.id == selected?.id)
                        }
                        Button {
                            if let id = state.characterRoster.add() { selectedID = id }
                        } label: {
                            Label("Tambah", systemImage: "plus")
                        }
                        .disabled(roster.characters.count == CharacterRoster.maxCharacters)
                    }
                    if roster.characters.count == CharacterRoster.maxCharacters {
                        Text("Maksimal 4 karakter").font(.caption).foregroundColor(.secondary)
                    }
                }
            }
            if let selected = selected {
                editor(selected)
            }
            SettingsCard("Desktop") {
                SettingsRow(title: Self.walkTitle,
                            subtitle: "Karakter jalan di menu bar. Klik tetap tembus. Sembunyi saat layar penuh, meeting, kamera aktif, atau hemat daya.") {
                    Toggle(Self.walkTitle, isOn: $state.characterWalk).toggleStyle(.switch).labelsHidden()
                }
                SettingsRow(title: Self.headTitle, showDivider: false) {
                    Picker(Self.headTitle, selection: $state.characterWalkMascot) {
                        Text("Maskot").tag(true)
                        Text("Wajah sendiri").tag(false)
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    .frame(width: 200)
                }
            }
            SettingsCard {
                SettingsRow(title: Self.autoTitle, subtitle: "Adegan muncul singkat di bawah notch mengikuti kejadian di Mac.") {
                    Toggle(Self.autoTitle, isOn: $state.characterAuto).toggleStyle(.switch).labelsHidden()
                }
                SettingsRow(title: Self.activitiesTitle,
                            subtitle: "Klik kartu untuk mencoba selama 30 detik. Centang aktivitas yang boleh muncul otomatis.",
                            showDivider: false, stacked: true) {
                    activityGallery
                }
            }
            .alert("Adegan belum bisa tampil",
                   isPresented: Binding(get: { blockedReason != nil }, set: { if !$0 { blockedReason = nil } })) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(blockedReason ?? "")
            }
            SettingsCard("Notch") {
                SettingsRow(title: Self.notchTitle, subtitle: "Gantikan pet Claude dengan maksimal dua karakter pilihan",
                            showDivider: false) {
                    Toggle(Self.notchTitle, isOn: $state.useCouplePet).toggleStyle(.switch).labelsHidden()
                }
            }
        }
    }

    private var activityGallery: some View {
        let performers = roster.scenePerformers
        return LazyVGrid(columns: [GridItem(.adaptive(minimum: 100), spacing: 8)], spacing: 8) {
            ForEach(Activity.allCases) { activity in
                VStack(alignment: .leading, spacing: 4) {
                    Button {
                        blockedReason = ActivityDirector.shared.preview(activity)
                    } label: {
                        VStack(spacing: 4) {
                            ActivityPreview(activity: activity, profiles: performers)
                                .frame(width: CGFloat(ActivityScene.width * 2), height: CGFloat(ActivityScene.height * 2))
                                .accessibilityHidden(true)
                            Text(activity.title).font(.caption).lineLimit(1)
                        }
                        .frame(maxWidth: .infinity)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .disabled(activity.needsTwo && performers.count < 2)
                    .help(activity.needsTwo && performers.count < 2 ? "Butuh dua karakter" : activity.title)

                    if activity == .walk {
                        Text(activity.triggerText).font(.caption2).foregroundColor(.secondary)
                    } else {
                        Toggle(isOn: Binding(
                            get: { !state.characterDisabledActivities.contains(activity.rawValue) },
                            set: { enabled in
                                if enabled { state.characterDisabledActivities.remove(activity.rawValue) }
                                else { state.characterDisabledActivities.insert(activity.rawValue) }
                            }
                        )) {
                            Text(activity.triggerText).font(.caption2)
                        }
                        .toggleStyle(.checkbox)
                        .accessibilityLabel("Otomatis: \(activity.title), \(activity.triggerText)")
                    }
                }
                .padding(6)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .background(RoundedRectangle(cornerRadius: 7).fill(Color.primary.opacity(0.05)))
            }
        }
    }

    private func characterCard(_ profile: CharacterProfile, selected: Bool) -> some View {
        Button {
            selectedID = profile.id
        } label: {
            VStack(spacing: 4) {
                PetView(kind: .couple, mood: .idle, lively: false, profiles: [profile])
                    .frame(width: 28, height: 44)
                    .accessibilityHidden(true)
                Text(displayName(profile)).font(.caption).lineLimit(1)
            }
            .frame(width: 66, height: 68)
            .background(RoundedRectangle(cornerRadius: 7).fill(Color.primary.opacity(0.05)))
            .overlay(RoundedRectangle(cornerRadius: 7).strokeBorder(
                selected ? Color.accentColor : Color.primary.opacity(0.12), lineWidth: selected ? 2 : 1
            ))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
        .help(displayName(profile))
    }

    private func editor(_ profile: CharacterProfile) -> some View {
        let id = profile.id
        let onNotch = roster.notchPair.contains(id)
        let notchFull = roster.notchPair.count == CharacterRoster.maxNotchCharacters
        let canDelete = roster.characters.count > 1

        return SettingsCard("Edit · \(displayName(profile))") {
            SettingsRow(title: "Nama") {
                TextField("Nama", text: field(profile, \.name))
                    .textFieldStyle(.roundedBorder)
                    .frame(width: 140)
            }
            SettingsRow(title: "Tipe") {
                Picker("Tipe", selection: field(profile, \.kind)) {
                    ForEach(CharacterKind.allCases, id: \.self) { kind in
                        Text(kind.title).tag(kind)
                    }
                }
                .labelsHidden()
            }
            SettingsRow(title: "Warna utama", subtitle: profile.kind.primaryTitle) {
                CharacterSwatchRow(title: profile.kind.primaryTitle, colors: CharacterPalette.primary(for: profile.kind),
                                   selection: field(profile, \.primary))
            }
            SettingsRow(title: "Warna kulit") {
                CharacterSwatchRow(title: "Warna kulit", colors: CharacterPalette.skins, selection: field(profile, \.skin))
            }
            SettingsRow(title: "Warna atasan") {
                CharacterSwatchRow(title: "Warna atasan", colors: CharacterPalette.tops.map(\.base),
                                   selection: field(profile, \.top))
            }
            if profile.kind == .hijab {
                SettingsRow(title: Self.eatTitle, subtitle: "Muncul 30 detik di bawah notch, memakai warna karakter ini") {
                    HStack(spacing: 10) {
                        EatingPreview(profile: profile)
                            .frame(width: CGFloat(EatingScene.width * 2), height: CGFloat(EatingScene.height * 2))
                            .accessibilityHidden(true)
                        Button("Tampilkan") { blockedReason = ActivityDirector.shared.previewEating(profile) }
                    }
                }
            }
            SettingsRow(title: "Kacamata") {
                Toggle("Kacamata", isOn: field(profile, \.glasses)).toggleStyle(.switch).labelsHidden()
            }
            SettingsRow(title: "Jam tangan") {
                Toggle("Jam tangan", isOn: field(profile, \.watch)).toggleStyle(.switch).labelsHidden()
            }
            SettingsRow(title: "Tampil di desktop", subtitle: "Ikut jalan di samping notch") {
                Toggle("Tampil di desktop", isOn: field(profile, \.onDesktop)).toggleStyle(.switch).labelsHidden()
            }
            SettingsRow(title: "Tampil di notch", subtitle: !onNotch && notchFull ? "Maksimal 2 karakter" : nil) {
                Toggle("Tampil di notch", isOn: Binding(
                    get: { state.characterRoster.notchPair.contains(id) },
                    set: { state.characterRoster.setOnNotch(id, $0) }
                ))
                .toggleStyle(.switch)
                .labelsHidden()
                .disabled(!onNotch && notchFull)
            }
            SettingsRow(title: "Hapus karakter", subtitle: canDelete ? nil : "Simpan minimal 1 karakter", showDivider: false) {
                Button("Hapus", role: .destructive) { confirmDeletion = true }
                    .disabled(!canDelete)
                    .confirmationDialog("Hapus \(displayName(profile))?", isPresented: $confirmDeletion, titleVisibility: .visible) {
                        Button("Hapus karakter", role: .destructive) {
                            state.characterRoster.remove(id)
                            selectedID = state.characterRoster.characters.first?.id
                        }
                        Button("Batal", role: .cancel) {}
                    }
            }
        }
    }

    private func displayName(_ profile: CharacterProfile) -> String {
        profile.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "Tanpa nama" : profile.name
    }

    private func field<Value>(_ profile: CharacterProfile, _ keyPath: WritableKeyPath<CharacterProfile, Value>) -> Binding<Value> {
        Binding(
            get: { (roster.characters.first { $0.id == profile.id } ?? profile)[keyPath: keyPath] },
            set: { value in state.characterRoster.update(profile.id) { $0[keyPath: keyPath] = value } }
        )
    }
}

private extension Activity {
    var triggerText: String {
        switch self {
        case .walk: return "Hanya manual"
        case .coffee: return "Timer selesai"
        case .typing: return "Claude bekerja"
        case .call: return "Claude minta izin"
        case .celebrate: return "Tugas selesai"
        case .sleep: return "Pukul 22–06"
        case .dance: return "Musik diputar"
        case .eat: return "Pukul 12–13"
        case .highFive: return "Saat selebrasi mati"
        case .holdHands: return "Pukul 16–18"
        case .umbrella: return "Hujan"
        case .lowBattery: return "Baterai di bawah 20%"
        }
    }
}

private struct ActivityPreview: NSViewRepresentable {
    let activity: Activity
    let profiles: [CharacterProfile]

    final class Holder: NSView {
        var shown: [CharacterProfile.Appearance]?
        // Clicks belong to the button underneath
        override func hitTest(_ point: NSPoint) -> NSView? { nil }
    }

    func makeNSView(context: Context) -> Holder { Holder() }

    func updateNSView(_ holder: Holder, context: Context) {
        // Rebuild only when the characters change, so the loop is not restarted on every edit elsewhere
        let appearances = profiles.map(\.appearance)
        guard holder.shown != appearances else { return }
        holder.shown = appearances
        holder.subviews.forEach { $0.removeFromSuperview() }
        holder.addSubview(ActivityScene.view(activity, profiles: profiles, scale: 2))
    }
}

private struct CharacterSwatchRow: View {
    let title: String
    let colors: [CharacterColor]
    @Binding var selection: Int

    var body: some View {
        let current = CharacterPalette.index(selection, count: colors.count)
        HStack(spacing: 6) {
            ForEach(colors.indices, id: \.self) { i in
                Button { selection = i } label: {
                    Circle()
                        .fill(Color(nsColor: colors[i].nsColor))
                        .frame(width: 18, height: 18)
                        .overlay(Circle().stroke(Color.primary.opacity(0.15), lineWidth: 0.5))
                        .overlay(Circle().stroke(Color.accentColor, lineWidth: current == i ? 2 : 0).padding(-3))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(title) \(i + 1)")
                .accessibilityAddTraits(current == i ? .isSelected : [])
            }
        }
    }
}

private extension CharacterKind {
    var title: String {
        switch self {
        case .hijab: return "Hijab"
        case .shortHair: return "Rambut pendek"
        case .longHair: return "Rambut panjang"
        case .cat: return "Kucing"
        }
    }

    var primaryTitle: String {
        switch self {
        case .hijab: return "Hijab"
        case .shortHair, .longHair: return "Rambut"
        case .cat: return "Bulu"
        }
    }
}
