import Foundation
import AppKit

/// What stops a break reminder from showing right now
public struct BreakConditions: Equatable {
    public var screenActive = true     // screen awake and unlocked
    public var inMeeting = false       // camera in use or a calendar meeting is ongoing
    public var fullScreen = false      // a fullscreen app (video, presentation) is in front
    public init(screenActive: Bool = true, inMeeting: Bool = false, fullScreen: Bool = false) {
        self.screenActive = screenActive
        self.inMeeting = inMeeting
        self.fullScreen = fullScreen
    }
    public var allowsReminder: Bool { screenActive && !inMeeting && !fullScreen }
}

/// 20-20-20 reminder: one HUD per interval of screen-active time. Exactly one one-shot timer exists
/// while the module is on and the screen is active; nothing exists while it is off.
public final class BreakReminderModule: ObservableObject, FeatureModule {
    public static let shared = BreakReminderModule(
        schedule: { delay, fire in
            let timer = Timer(timeInterval: delay, repeats: false) { _ in fire() }
            timer.tolerance = min(30, delay * 0.1)
            RunLoop.main.add(timer, forMode: .common)
            return { timer.invalidate() }
        },
        conditions: {
            BreakConditions(screenActive: true,
                            inMeeting: PrivacyGuardService.shared.isCameraInUse || (CalendarMeetingService.shared.nextMeeting?.isOngoing ?? false),
                            fullScreen: IslandState.shared.isFullScreenAppActive)
        },
        show: {
            IslandState.shared.triggerHUD(
                HUDPayload(type: .custom, title: "Istirahat mata", subtitle: "Lihat jauh 20 detik", iconName: "eye.fill", isSuccess: true),
                duration: 4.0, passive: true)
        },
        observeSystem: true)
    
    static let intervalKey = "keynotch_break_interval_mins"
    public static let intervals = [20, 30, 45, 60]
    
    @Published public private(set) var isRunning = false
    @Published public private(set) var nextFire: Date? = nil
    
    private let schedule: (TimeInterval, @escaping () -> Void) -> () -> Void
    private let conditions: () -> BreakConditions
    private let show: () -> Void
    private let observeSystem: Bool
    private let defaults: UserDefaults
    private var cancelTimer: (() -> Void)?
    private var generation = 0                 // makes a late fire from an older timer harmless
    private var screenActive = true
    private var observers: [(NotificationCenter, NSObjectProtocol)] = []
    
    init(schedule: @escaping (TimeInterval, @escaping () -> Void) -> () -> Void,
         conditions: @escaping () -> BreakConditions, show: @escaping () -> Void,
         observeSystem: Bool, defaults: UserDefaults = .standard) {
        self.schedule = schedule
        self.conditions = conditions
        self.show = show
        self.observeSystem = observeSystem
        self.defaults = defaults
    }
    
    public var intervalMinutes: Int {
        let v = defaults.integer(forKey: Self.intervalKey)
        return Self.intervals.contains(v) ? v : 20
    }
    
    public func setInterval(_ minutes: Int) {
        guard isRunning, Self.intervals.contains(minutes) else { return }
        defaults.set(minutes, forKey: Self.intervalKey)
        if screenActive { arm() }
        objectWillChange.send()
    }
    
    public func start() {
        guard !isRunning else { return }
        isRunning = true
        screenActive = true
        if observeSystem { observeScreen() }
        arm()
    }
    
    public func stop() {
        guard isRunning else { return }
        isRunning = false
        disarm()
        for (center, token) in observers { center.removeObserver(token) }
        observers.removeAll()
    }
    
    // Screen state: a locked or sleeping screen pauses the count; waking starts a fresh interval,
    // so there is never a burst of catch-up reminders.
    func screenBecameInactive() {
        guard isRunning else { return }
        screenActive = false
        disarm()
    }
    
    func screenBecameActive() {
        guard isRunning, !screenActive else { return }
        screenActive = true
        arm()
    }
    
    var observerCount: Int { observers.count }
    
    private func observeScreen() {
        let workspace = NSWorkspace.shared.notificationCenter
        let distributed = DistributedNotificationCenter.default()
        func watch(_ center: NotificationCenter, _ name: Notification.Name, _ action: @escaping (BreakReminderModule) -> Void) {
            let token = center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                if let self = self { action(self) }
            }
            observers.append((center, token))
        }
        watch(workspace, NSWorkspace.screensDidSleepNotification) { $0.screenBecameInactive() }
        watch(workspace, NSWorkspace.screensDidWakeNotification) { $0.screenBecameActive() }
        watch(distributed, Notification.Name("com.apple.screenIsLocked")) { $0.screenBecameInactive() }
        watch(distributed, Notification.Name("com.apple.screenIsUnlocked")) { $0.screenBecameActive() }
    }
    
    private func disarm() {
        generation += 1
        cancelTimer?()
        cancelTimer = nil
        nextFire = nil
    }
    
    private func arm() {
        disarm()
        guard isRunning else { return }
        let delay = TimeInterval(intervalMinutes * 60)
        let mine = generation
        nextFire = Date().addingTimeInterval(delay)
        cancelTimer = schedule(delay) { [weak self] in self?.fire(generation: mine) }
    }
    
    func fire(generation token: Int) {
        guard isRunning, token == generation else { return }    // late callback after stop/re-arm
        var state = conditions()
        state.screenActive = state.screenActive && screenActive
        if state.allowsReminder { show() }
        arm()                                                    // next interval; skipped reminders are not made up
    }
}
