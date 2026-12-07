import Foundation

/// Health items distinguish three different claims that are easy to confuse:
/// installed (files/config exist), observed working (we saw it act recently) and unknown.
public enum HealthLevel: Equatable {
    case working      // observed doing its job recently
    case installed    // present, but no recent proof that it works
    case attention    // needs the user (missing, conflict, login needed)
    case unknown      // cannot be determined without reading secrets or hitting the network
}

public struct HealthItem: Identifiable, Equatable {
    public let id: String
    public let title: String
    public let level: HealthLevel
    public let detail: String
}

/// Pure evaluators: facts in, verdict out. Nothing here reads secrets or the network.
public enum HealthEvaluator {
    static let recent: TimeInterval = 24 * 3600
    
    private static func isRecent(_ date: Date?, now: Date, within: TimeInterval = recent) -> Bool {
        guard let date = date else { return false }
        return now.timeIntervalSince(date) <= within && date <= now.addingTimeInterval(60)
    }
    
    private static func age(_ date: Date, now: Date) -> String {
        let s = max(0, Int(now.timeIntervalSince(date)))
        if s < 90 { return "baru saja" }
        if s < 5400 { return "\(s / 60) mnt lalu" }
        if s < 172_800 { return "\(s / 3600) jam lalu" }
        return "\(s / 86_400) hari lalu"
    }
    
    public static func claudeHook(health: ClaudeHookManager.Health, lastEvent: Date?, now: Date) -> HealthItem {
        let title = "Hook Claude Code"
        switch health {
        case .notInstalled:
            return HealthItem(id: "claude-hook", title: title, level: .attention, detail: "Belum terpasang. Pasang di AI & Dev.")
        case .partial:
            return HealthItem(id: "claude-hook", title: title, level: .attention, detail: "Sebagian hook hilang. Perbaiki di AI & Dev.")
        case .conflict:
            return HealthItem(id: "claude-hook", title: title, level: .attention, detail: "Ada konfigurasi lain yang bentrok. Cek di AI & Dev.")
        case .installed:
            if isRecent(lastEvent, now: now), let at = lastEvent {
                return HealthItem(id: "claude-hook", title: title, level: .working, detail: "Terpasang, event terakhir \(age(at, now: now)).")
            }
            return HealthItem(id: "claude-hook", title: title, level: .installed, detail: "Terpasang, belum ada event dalam 24 jam terakhir.")
        }
    }
    
    public static func statusLine(snapshotAt: Date?, now: Date) -> HealthItem {
        let title = "Snapshot limit Claude (statusline)"
        guard let at = snapshotAt else {
            return HealthItem(id: "statusline", title: title, level: .unknown, detail: "Belum ada data. Muncul setelah Claude Code di terminal membalas.")
        }
        let level: HealthLevel = isRecent(at, now: now) ? .working : .installed
        return HealthItem(id: "statusline", title: title, level: level, detail: "Data terakhir \(age(at, now: now)).")
    }
    
    /// keychainItem: whether the credential item exists (never its content)
    public static func liveUsage(enabled: Bool, keychainItem: Bool, needsPermission: Bool = false, lastSuccess: Date?, now: Date) -> HealthItem {
        let title = "Limit Claude langsung (Keychain)"
        if !enabled {
            return HealthItem(id: "live", title: title, level: .installed, detail: "Dimatikan di pengaturan. Memakai snapshot statusline.")
        }
        if needsPermission {
            return HealthItem(id: "live", title: title, level: .attention, detail: "Butuh izin Keychain. Tekan muat ulang di tab AI.")
        }
        if isRecent(lastSuccess, now: now, within: 3600), let at = lastSuccess {
            return HealthItem(id: "live", title: title, level: .working, detail: "Berhasil mengambil data \(age(at, now: now)).")
        }
        if !keychainItem {
            return HealthItem(id: "live", title: title, level: .attention, detail: "Login Claude Code tidak ditemukan di Keychain.")
        }
        // An item in Keychain is no proof that its token is valid
        return HealthItem(id: "live", title: title, level: .unknown, detail: "Item login ada, tapi belum terbukti valid. Tekan muat ulang di tab AI untuk mencoba.")
    }
    
    public enum RouterLogin: Equatable { case ready, needsLogin, unknown }
    
    public static func nineRouter(listening: Bool?, login: RouterLogin) -> HealthItem {
        let title = "9router (kuota Codex)"
        guard let listening = listening else {
            return HealthItem(id: "router", title: title, level: .unknown, detail: "Sedang memeriksa port 20128.")
        }
        if !listening {
            return HealthItem(id: "router", title: title, level: .attention, detail: "Tidak ada yang mendengarkan di port 20128.")
        }
        switch login {
        case .ready: return HealthItem(id: "router", title: title, level: .working, detail: "Login aktif dan kuota terbaca.")
        case .needsLogin: return HealthItem(id: "router", title: title, level: .attention, detail: "Port aktif, tapi perlu login di AI & Dev.")
        case .unknown: return HealthItem(id: "router", title: title, level: .unknown, detail: "Port aktif. Status login belum diketahui (buka tab AI).")
        }
    }
    
    public static func zshHook(installed: Bool, lastNotify: Date?, now: Date) -> HealthItem {
        let title = "Notifier perintah panjang (zsh)"
        guard installed else {
            return HealthItem(id: "zsh", title: title, level: .attention, detail: "Belum terpasang di ~/.zshrc. Pasang di AI & Dev.")
        }
        if let at = lastNotify, isRecent(at, now: now, within: 7 * 86_400) {
            return HealthItem(id: "zsh", title: title, level: .working, detail: "Terpasang, notifikasi terakhir \(age(at, now: now)).")
        }
        return HealthItem(id: "zsh", title: title, level: .installed, detail: "Terpasang, belum ada notifikasi dalam 7 hari terakhir.")
    }
}
