import Foundation

/// Temporary behaviour profiles. A profile only changes what is *shown* while it is active: it never
/// rewrites saved preferences, never enables an integration or hook, and never touches privacy
/// indicators (camera/mic), incoming calls or direct feedback to the user's own actions.
public enum Profile: String, CaseIterable, Codable {
    case normal, work, meeting, presentation
    
    public var title: String {
        switch self {
        case .normal: return "Normal"
        case .work: return "Kerja"
        case .meeting: return "Meeting"
        case .presentation: return "Presentasi"
        }
    }
    
    public var summary: String {
        switch self {
        case .normal: return "Semua pengaturan berjalan apa adanya."
        case .work: return "Menahan HUD pesan WhatsApp. Notifikasi kuota, agen, dan terminal tetap tampil."
        case .meeting: return "Menahan semua HUD pasif (pesan, kuota, agen, terminal, adzan). Panggilan dan indikator privasi tetap tampil."
        case .presentation: return "Seperti Meeting, plus menyembunyikan AI, pet, dan antrean di notch compact agar tidak terlihat di layar bersama."
        }
    }
    
    /// Hours before the profile switches itself back to Normal
    public var defaultHours: Int {
        switch self {
        case .normal: return 0
        case .work: return 8
        case .meeting, .presentation: return 2
        }
    }
}

public enum HUDKind: Equatable {
    case feedback        // direct result of the user's own action: always shown
    case message         // chat message preview
    case passive         // background notification (quota, agent, terminal, prayer reminder)
}

public enum ProfileEngine {
    public static func suppresses(_ kind: HUDKind, in profile: Profile) -> Bool {
        switch (profile, kind) {
        case (_, .feedback), (.normal, _): return false
        case (.work, .message): return true
        case (.work, .passive): return false
        case (.meeting, _), (.presentation, _): return true
        }
    }
    
    public static func hidesCompactAI(in profile: Profile) -> Bool { profile == .presentation }
    
    /// Falls back to Normal once the expiry has passed
    public static func effective(_ profile: Profile, expiresAt: Date?, now: Date) -> Profile {
        guard profile != .normal else { return .normal }
        guard let expiresAt = expiresAt, expiresAt > now else { return .normal }
        return profile
    }
}
