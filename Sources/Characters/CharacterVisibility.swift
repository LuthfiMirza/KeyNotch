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

    var shouldHide: Bool {
        let state = IslandState.shared
        let profile = ProfileService.shared.active
        return screenAsleep || screenLocked || Self.isSessionLocked || state.isHidden || state.isExpanded
            || state.activeHUD != nil || state.activeCall != nil || state.isFullScreenAppActive
            || profile == .meeting || profile == .presentation || PrivacyGuardService.shared.isCameraInUse
            || ProcessInfo.processInfo.isLowPowerModeEnabled || NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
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
        notice(.default, Notification.Name.NSProcessInfoPowerStateDidChange)
        notice(workspace, NSWorkspace.accessibilityDisplayOptionsDidChangeNotification)
        notice(workspace, NSWorkspace.screensDidSleepNotification) { [weak self] in self?.screenAsleep = true }
        notice(workspace, NSWorkspace.screensDidWakeNotification) { [weak self] in self?.screenAsleep = false }
        notice(distributed, Notification.Name("com.apple.screenIsLocked")) { [weak self] in self?.screenLocked = true }
        notice(distributed, Notification.Name("com.apple.screenIsUnlocked")) { [weak self] in self?.screenLocked = false }
    }
}
