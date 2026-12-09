import Cocoa
import Combine

/// Visibility policy shared by the click-through character panels.
final class CharacterVisibility {
    private var observations = Set<AnyCancellable>()
    private var screenAsleep = false
    private var screenLocked = CharacterVisibility.isSessionLocked

    private static var isSessionLocked: Bool {
        let session = CGSessionCopyCurrentDictionary() as? [String: Any]
        return session?["CGSSessionScreenIsLocked"] as? Bool == true
    }

    var shouldHide: Bool { hideReason != nil }

    var hideReason: String? {
        let state = IslandState.shared
        let profile = ProfileService.shared.active
        if screenAsleep || screenLocked || Self.isSessionLocked { return "Layar sedang terkunci atau tidur." }
        if state.isHidden { return "KeyNotch sedang disembunyikan." }
        if state.isExpanded { return "Notch sedang terbuka. Tutup dulu, lalu coba lagi." }
        if state.activeHUD != nil || state.activeCall != nil { return "Ada notifikasi atau panggilan di notch. Coba lagi sebentar." }
        if state.isFullScreenAppActive { return "Ada aplikasi layar penuh." }
        if profile == .meeting || profile == .presentation { return "Profil Meeting atau Presentasi sedang aktif." }
        if PrivacyGuardService.shared.isCameraInUse { return "Kamera sedang dipakai." }
        if ProcessInfo.processInfo.isLowPowerModeEnabled { return "Low Power Mode sedang aktif." }
        if NSWorkspace.shared.accessibilityDisplayShouldReduceMotion { return "Reduce Motion sedang aktif di System Settings." }
        return nil
    }

    init(onChange: @escaping () -> Void) {
        let state = IslandState.shared
        let workspace = NSWorkspace.shared.notificationCenter
        let distributed = DistributedNotificationCenter.default()

        func changes<P: Publisher>(_ publisher: P) where P.Failure == Never {
            publisher.dropFirst().receive(on: DispatchQueue.main)
                .sink { _ in onChange() }
                .store(in: &observations)
        }

        func notice(_ center: NotificationCenter, _ name: Notification.Name, apply: @escaping () -> Void = {}) {
            center.publisher(for: name).receive(on: DispatchQueue.main)
                .sink { _ in apply(); onChange() }
                .store(in: &observations)
        }

        changes(state.$isExpanded.removeDuplicates())
        changes(state.$activeHUD.map { $0 != nil }.removeDuplicates())
        changes(state.$activeCall.map { $0 != nil }.removeDuplicates())
        changes(state.$isHidden.removeDuplicates())
        changes(state.$isFullScreenAppActive.removeDuplicates())
        changes(ProfileService.shared.$stored.removeDuplicates())
        changes(PrivacyGuardService.shared.$isCameraInUse.removeDuplicates())
        notice(.default, NSApplication.didChangeScreenParametersNotification)
        NotchScreen.shared.moved.receive(on: DispatchQueue.main)
            .sink { onChange() }
            .store(in: &observations)
        notice(.default, Notification.Name.NSProcessInfoPowerStateDidChange)
        notice(workspace, NSWorkspace.accessibilityDisplayOptionsDidChangeNotification)
        notice(workspace, NSWorkspace.screensDidSleepNotification) { [weak self] in self?.screenAsleep = true }
        notice(workspace, NSWorkspace.screensDidWakeNotification) { [weak self] in self?.screenAsleep = false }
        notice(distributed, Notification.Name("com.apple.screenIsLocked")) { [weak self] in self?.screenLocked = true }
        notice(distributed, Notification.Name("com.apple.screenIsUnlocked")) { [weak self] in self?.screenLocked = false }
    }
}
