import SwiftUI

/// Settings row: which display shows the notch when several are connected.
/// Displays are drawn left to right in their physical arrangement; click one to put the notch there.
struct NotchDisplayRow: View {
    @ObservedObject private var screen = NotchScreen.shared

    private struct Tile: Identifiable {
        let id: String
        let name: String
        let size: CGSize
        let minX: CGFloat
        let isBuiltIn: Bool
        let isMenuBar: Bool
    }

    /// Connected displays ordered by their x position. Recomputed whenever `screen.displays` changes.
    private var tiles: [Tile] {
        _ = screen.displays
        let screens = NSScreen.screens
        return screens.enumerated().map { index, s in
            let number = s.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber
            let builtIn = number.map { CGDisplayIsBuiltin($0.uint32Value) != 0 } ?? false
            return Tile(id: NotchScreen.id(of: s), name: s.localizedName, size: s.frame.size,
                        minX: s.frame.minX, isBuiltIn: builtIn, isMenuBar: index == 0)
        }
        .sorted { $0.minX < $1.minX }
    }

    private var subtitle: String {
        switch screen.placement {
        case .automatic: return "Otomatis: layar dengan notch fisik. Kalau tidak ada, layar yang memuat menu bar."
        case .primary: return "Selalu di layar yang memuat menu bar."
        case .followCursor: return "Pindah ke layar tempat kursor berada."
        case .display(let id):
            return screen.displays.contains { $0.id == id }
                ? "Selalu di layar yang dipilih selama tersambung."
                : "Layar ini sedang tidak tersambung. Notch memakai pilihan Otomatis sampai layarnya kembali."
        }
    }

    private var selectedID: String? {
        if case .display(let id) = screen.placement { return id }
        return nil
    }

    /// The display that hosts the notch right now, so Otomatis / Layar utama / Ikuti kursor still show where it is.
    private var activeID: String? { screen.current.map { NotchScreen.id(of: $0) } }

    var body: some View {
        SettingsRow(title: "Tampilkan notch di layar", subtitle: subtitle, showDivider: true, stacked: true) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .bottom, spacing: 14) {
                    ForEach(tiles) { tile in
                        DisplayTile(name: tile.name, size: tile.size, isBuiltIn: tile.isBuiltIn,
                                    isMenuBar: tile.isMenuBar, selected: selectedID == tile.id,
                                    hosting: selectedID == nil && activeID == tile.id)
                            .onTapGesture { screen.placement = .display(tile.id) }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .center)

                HStack(spacing: 6) {
                    chip("Otomatis", active: screen.placement == .automatic) { screen.placement = .automatic }
                    chip("Layar utama", active: screen.placement == .primary) { screen.placement = .primary }
                    chip("Ikuti kursor", active: screen.placement == .followCursor) { screen.placement = .followCursor }
                }
            }
        }
    }

    private func chip(_ title: String, active: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 11, weight: active ? .semibold : .regular))
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .background(Capsule().fill(active ? Color.accentColor.opacity(0.18) : Color.primary.opacity(0.06)))
                .overlay(Capsule().stroke(active ? Color.accentColor : Color.clear, lineWidth: 1))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(active ? .isSelected : [])
    }
}

private struct DisplayTile: View {
    let name: String
    let size: CGSize
    let isBuiltIn: Bool
    let isMenuBar: Bool
    let selected: Bool
    /// The notch is on this display but it was not picked directly (Otomatis, Layar utama, Ikuti kursor).
    let hosting: Bool

    /// Points of screen per point of card, so a portrait display stands tall and a wide one lies flat.
    private static let scale: CGFloat = 0.05

    var body: some View {
        let width = max(40, size.width * Self.scale)
        let height = max(30, size.height * Self.scale)
        VStack(spacing: 5) {
            ZStack {
                RoundedRectangle(cornerRadius: 5, style: .continuous)
                    .fill(LinearGradient(colors: [Color.blue.opacity(0.55), Color.teal.opacity(0.45)],
                                         startPoint: .topLeading, endPoint: .bottomTrailing))
                Image(systemName: isBuiltIn ? "laptopcomputer" : "display")
                    .font(.system(size: 14))
                    .foregroundColor(.white.opacity(0.85))
                if isMenuBar {
                    Capsule().fill(Color.black.opacity(0.55))
                        .frame(width: min(26, width * 0.4), height: 3)
                        .frame(maxHeight: .infinity, alignment: .top)
                        .padding(.top, 3)
                }
            }
            .frame(width: width, height: height)
            .overlay(RoundedRectangle(cornerRadius: 5, style: .continuous)
                .stroke(selected ? Color.accentColor : (hosting ? Color.accentColor.opacity(0.7) : Color.primary.opacity(0.25)),
                        lineWidth: selected ? 2.5 : (hosting ? 1.8 : 1)))
            Text(name)
                .font(.system(size: 11, weight: selected ? .semibold : .regular))
                .lineLimit(2)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: max(width, 90))
            if hosting {
                Text("Notch di sini").font(.system(size: 9, weight: .medium)).foregroundColor(.accentColor)
            } else if isMenuBar {
                Text("Utama").font(.system(size: 9)).foregroundColor(.secondary)
            }
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
    }
}
