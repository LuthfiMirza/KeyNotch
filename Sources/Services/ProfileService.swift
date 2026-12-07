import Foundation
import Combine

/// Holds the active profile. Stored as two small values (profile id, expiry); nothing else.
public final class ProfileService: ObservableObject {
    public static let shared = ProfileService()
    
    @Published public private(set) var stored: Profile
    @Published public private(set) var expiresAt: Date?
    private var expiryTimer: Timer?
    /// Short quiet window (adzan mode): holds messages and passive HUDs until this moment. Not persisted.
    public var quietUntil: Date?
    
    private static let profileKey = "keynotch_profile"
    private static let expiryKey = "keynotch_profile_expires"
    
    private init() {
        let raw = UserDefaults.standard.string(forKey: Self.profileKey) ?? Profile.normal.rawValue
        stored = Profile(rawValue: raw) ?? .normal
        let at = UserDefaults.standard.double(forKey: Self.expiryKey)
        expiresAt = at > 0 ? Date(timeIntervalSince1970: at) : nil
        if active == .normal && stored != .normal { clear() } else { scheduleExpiry() }
    }
    
    /// The profile that counts right now (expired profiles read as Normal)
    public var active: Profile { ProfileEngine.effective(stored, expiresAt: expiresAt, now: Date()) }
    
    /// `throughQuiet` skips only the adzan quiet window; the active profile still applies.
    public func suppresses(_ kind: HUDKind, throughQuiet: Bool = false) -> Bool {
        if !throughQuiet, kind != .feedback, let until = quietUntil, until > Date() { return true }
        return ProfileEngine.suppresses(kind, in: active)
    }
    public var hidesCompactAI: Bool { ProfileEngine.hidesCompactAI(in: active) }
    
    public func activate(_ profile: Profile, hours: Int? = nil) {
        guard profile != .normal else { return clear() }
        stored = profile
        expiresAt = Date().addingTimeInterval(Double(hours ?? profile.defaultHours) * 3600)
        UserDefaults.standard.set(profile.rawValue, forKey: Self.profileKey)
        UserDefaults.standard.set(expiresAt!.timeIntervalSince1970, forKey: Self.expiryKey)
        scheduleExpiry()
    }
    
    public func clear() {
        expiryTimer?.invalidate()
        expiryTimer = nil
        stored = .normal
        expiresAt = nil
        UserDefaults.standard.removeObject(forKey: Self.profileKey)
        UserDefaults.standard.removeObject(forKey: Self.expiryKey)
    }
    
    /// One one-shot timer, only while a profile is active; no polling.
    private func scheduleExpiry() {
        expiryTimer?.invalidate()
        expiryTimer = nil
        guard let at = expiresAt, stored != .normal else { return }
        let wait = max(0.5, at.timeIntervalSinceNow)
        expiryTimer = Timer.scheduledTimer(withTimeInterval: wait, repeats: false) { [weak self] _ in self?.clear() }
        expiryTimer?.tolerance = 5
    }
}
