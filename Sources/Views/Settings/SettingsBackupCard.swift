import SwiftUI
import AppKit

/// Export/import of the allow-listed preferences. Nothing is written until the user confirms a preview.
struct SettingsBackupCard: View {
    @State private var message: String? = nil
    
    var body: some View {
        SettingsCard("Cadangan pengaturan") {
            SettingsRow(
                title: "Ekspor dan impor",
                subtitle: "Hanya tampilan dan perilaku dasar (lebar notch, tab awal, timer, HUD). Kota, port, integrasi, token, riwayat clipboard, catatan, dan path tidak ikut.",
                showDivider: message != nil
            ) {
                HStack(spacing: 8) {
                    SettingsPillButton("Ekspor…", icon: "square.and.arrow.up", tint: .blue) { export() }
                    SettingsPillButton("Impor…", icon: "square.and.arrow.down", tint: .blue) { importFile() }
                }
            }
            if let message = message {
                SettingsRow(title: message, subtitle: "", showDivider: false) { EmptyView() }
            }
        }
    }
    
    private func export() {
        let panel = NSSavePanel()
        panel.nameFieldStringValue = "keynotch-settings.json"
        panel.allowedFileTypes = ["json"]
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            try SettingsTransferBridge.exportData().write(to: url, options: .atomic)
            message = "Diekspor ke \(url.lastPathComponent)."
        } catch {
            message = "Gagal menulis berkas."
        }
    }
    
    private func importFile() {
        let panel = NSOpenPanel()
        panel.allowedFileTypes = ["json"]
        panel.allowsMultipleSelection = false
        guard panel.runModal() == .OK, let url = panel.url else { return }
        // Check the size before reading so a huge file is never loaded
        let size = ((try? FileManager.default.attributesOfItem(atPath: url.path))?[.size] as? NSNumber)?.intValue ?? 0
        guard size <= SettingsTransfer.maxBytes, let data = try? Data(contentsOf: url) else {
            message = "Berkas terlalu besar atau tidak terbaca. Tidak ada yang diubah."
            return
        }
        do {
            let plan = try SettingsTransferBridge.plan(data)
            guard !plan.changes.isEmpty else {
                message = "Tidak ada perbedaan dengan pengaturan sekarang."
                return
            }
            let alert = NSAlert()
            alert.messageText = "Terapkan \(plan.changes.count) perubahan?"
            var lines = plan.changes.map { "• \($0.title): \($0.current) → \($0.incoming)" }
            if plan.ignoredCount > 0 { lines.append("\n\(plan.ignoredCount) kunci lain diabaikan.") }
            alert.informativeText = lines.joined(separator: "\n")
            alert.addButton(withTitle: "Terapkan")
            alert.addButton(withTitle: "Batal")
            if alert.runModal() == .alertFirstButtonReturn {
                SettingsTransferBridge.apply(plan)
                message = "\(plan.changes.count) pengaturan diterapkan."
            } else {
                message = "Dibatalkan. Tidak ada yang diubah."
            }
        } catch SettingsTransfer.ImportError.invalidValue(let key) {
            message = "Berkas ditolak: nilai untuk \(key) tidak valid. Tidak ada yang diubah."
        } catch SettingsTransfer.ImportError.wrongVersion {
            message = "Berkas ditolak: versi skema tidak dikenal. Tidak ada yang diubah."
        } catch {
            message = "Berkas ditolak: bukan berkas pengaturan KeyNotch. Tidak ada yang diubah."
        }
    }
}
