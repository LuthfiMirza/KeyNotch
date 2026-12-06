import SwiftUI

struct AgentSettingsCard: View {
    let health: ClaudeHookManager.Health
    let detail: String
    let feedback: String?
    let nineRouterStatus: (String, Color)
    let test: () -> Void
    let confirmInstall: () -> Void
    let confirmUninstall: () -> Void
    let login: () -> Void
    let dashboard: () -> Void

    private var hookBadge: (String, Color) {
        switch health {
        case .installed: return ("Terpasang", .green)
        case .partial: return ("Belum lengkap", .orange)
        case .notInstalled: return ("Belum terpasang", .gray)
        case .conflict: return ("Perlu perhatian", .red)
        }
    }

    var body: some View {
        SettingsCard("Claude Code & 9router") {
            SettingsRow(
                title: "Hook dan status Claude",
                subtitle: detail,
                showDivider: true, stacked: true
            ) {
                HStack(spacing: 8) {
                    StatusBadge(text: hookBadge.0, color: hookBadge.1)
                    if health == .installed || health == .partial {
                        SettingsPillButton("Uji", icon: "checkmark.seal") { test() }
                        SettingsPillButton("Lepas", icon: "trash", tint: .red) { confirmUninstall() }
                    } else if health == .notInstalled {
                        SettingsPillButton("Pasang", icon: "square.and.arrow.down", tint: .green) { confirmInstall() }
                    }
                    if health == .partial {
                        SettingsPillButton("Perbaiki", icon: "wrench.and.screwdriver", tint: .orange) { confirmInstall() }
                    }
                }
            }
            
            if let feedback = feedback {
                SettingsRow(title: feedback, subtitle: nil, showDivider: true) { EmptyView() }
            }
            
            SettingsRow(
                title: "Kuota Codex · 9router",
                subtitle: "Koneksi ke 9router lokal melalui login browser Anda.",
                showDivider: false, stacked: true
            ) {
                HStack(spacing: 8) {
                    StatusBadge(text: nineRouterStatus.0, color: nineRouterStatus.1)
                    SettingsPillButton("Masuk", icon: "person.badge.key.fill", tint: .orange) {
                        login()
                    }
                    SettingsPillButton("Dasbor", icon: "safari") {
                        dashboard()
                    }
                }
            }
        }
    }
}
