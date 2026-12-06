import SwiftUI

/// Pick a temporary profile. It changes what is shown, never saved preferences, and expires by itself.
struct SettingsProfileCard: View {
    @ObservedObject var profiles = ProfileService.shared
    
    private static let clock: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "HH:mm"
        return f
    }()
    
    private var current: Profile { profiles.active }
    
    var body: some View {
        SettingsCard("Profil") {
            SettingsRow(
                title: "Profil aktif",
                subtitle: current.summary + (current == .normal ? "" : " Berakhir sendiri pukul \(profiles.expiresAt.map { Self.clock.string(from: $0) } ?? "-").")
                    + " Tidak mengubah pengaturan tersimpan dan tidak memengaruhi indikator kamera atau mikrofon.",
                showDivider: false
            ) {
                Picker("", selection: Binding(
                    get: { current },
                    set: { profiles.activate($0) }
                )) {
                    ForEach(Profile.allCases, id: \.self) { Text($0.title).tag($0) }
                }
                .labelsHidden()
                .frame(width: 130)
                .accessibilityLabel("Profil aktif")
            }
        }
    }
}
