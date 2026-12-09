import SwiftUI

/// Settings row: which display shows the notch when several are connected.
struct NotchDisplayRow: View {
    @ObservedObject private var screen = NotchScreen.shared

    private var selection: Binding<String> {
        Binding(get: { screen.placement.stored },
                set: { screen.placement = NotchPlacement(stored: $0) })
    }

    private var subtitle: String {
        switch screen.placement {
        case .automatic: return "Layar dengan notch fisik. Kalau tidak ada, layar yang memuat menu bar."
        case .primary: return "Selalu di layar yang memuat menu bar."
        case .followCursor: return "Pindah ke layar tempat kursor berada."
        case .display(let id):
            return screen.displays.contains { $0.id == id }
                ? "Selalu di layar ini selama tersambung."
                : "Layar ini sedang tidak tersambung. Notch memakai pilihan Otomatis sampai layarnya kembali."
        }
    }

    var body: some View {
        SettingsRow(title: "Tampilkan notch di layar", subtitle: subtitle, showDivider: true) {
            Picker("Tampilkan notch di layar", selection: selection) {
                Text("Otomatis").tag("auto")
                Text("Layar utama (menu bar)").tag("primary")
                Text("Ikuti kursor").tag("cursor")
                if !screen.displays.isEmpty { Divider() }
                ForEach(screen.displays, id: \.id) { display in
                    Text(display.name).tag(NotchPlacement.display(display.id).stored)
                }
                // Keep a remembered display selectable while it is unplugged
                if case .display(let id) = screen.placement, !screen.displays.contains(where: { $0.id == id }) {
                    Text("Layar yang tidak tersambung").tag(screen.placement.stored)
                }
            }
            .labelsHidden()
            .frame(width: 190)
        }
    }
}
