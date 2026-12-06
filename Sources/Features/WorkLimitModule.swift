import Foundation
import AppKit

/// Pure time rules for the "late night" window: from the chosen hour until 05:00 the next morning.
public enum WorkLimit {
    public static let morningHour = 5
    public static let hours = [18, 19, 20, 21, 22, 23]
    
    private static func at(hour: Int, on date: Date, _ calendar: Calendar) -> Date {
        calendar.date(bySettingHour: hour, minute: 0, second: 0, of: date) ?? date
    }
    
    public static func isLate(now: Date, limitHour: Int, calendar: Calendar = .current) -> Bool {
        let hour = calendar.component(.hour, from: now)
        return hour >= limitHour || hour < morningHour
    }
    
    /// The night this moment belongs to, named after the day its limit time fell on
    public static func nightKey(now: Date, limitHour: Int, calendar: Calendar = .current) -> String? {
        guard isLate(now: now, limitHour: limitHour, calendar: calendar) else { return nil }
        let day = calendar.component(.hour, from: now) < morningHour ? (calendar.date(byAdding: .day, value: -1, to: now) ?? now) : now
        let c = calendar.dateComponents([.year, .month, .day], from: day)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }
    
    /// The next moment the answer to `isLate` flips: the limit hour or the morning hour
    public static func nextBoundary(after now: Date, limitHour: Int, calendar: Calendar = .current) -> Date {
        let candidates = [0, 1].flatMap { offset -> [Date] in
            let day = calendar.date(byAdding: .day, value: offset, to: now) ?? now
            return [at(hour: limitHour, on: day, calendar), at(hour: morningHour, on: day, calendar)]
        }
        return candidates.filter { $0 > now }.min() ?? now.addingTimeInterval(3600)
    }
}

/// Once per night: a single HUD at the chosen hour, and sleepy pets until morning.
/// One one-shot timer to the next boundary; it is re-computed after wake, time zone and date changes.
public final class WorkLimitModule: ObservableObject, FeatureModule {
    public static let shared = WorkLimitModule(
        schedule: { delay, fire in
            let timer = Timer(timeInterval: delay, repeats: false) { _ in fire() }
            timer.tolerance = min(60, delay * 0.1)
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
                HUDPayload(type: .custom, title: "Sudah malam", subtitle: "Simpan pekerjaanmu dan istirahat", iconName: "moon.zzz.fill", isSuccess: true),
                duration: 4.0, passive: true)
        },
        didChange: { IslandState.shared.objectWillChange.send() },
        observeSystem: true)
    
    static let hourKey = "keynotch_worklimit_hour"
    static let notifiedKey = "keynotch_worklimit_notified"
    
    @Published public private(set) var isRunning = false
    @Published public private(set) var isLate = false
    
    private let schedule: (TimeInterval, @escaping () -> Void) -> () -> Void
    private let conditions: () -> BreakConditions
    private let show: () -> Void
    private let didChange: () -> Void
    private let observeSystem: Bool
    private let defaults: UserDefaults
    private let clock: () -> Date
    private var cancelTimer: (() -> Void)?
    private var generation = 0
    private var observers: [(NotificationCenter, NSObjectProtocol)] = []
    var observerCount: Int { observers.count }
    
    init(schedule: @escaping (TimeInterval, @escaping () -> Void) -> () -> Void,
         conditions: @escaping () -> BreakConditions, show: @escaping () -> Void, didChange: @escaping () -> Void = {},
         observeSystem: Bool, defaults: UserDefaults = .standard, clock: @escaping () -> Date = Date.init) {
        self.schedule = schedule
        self.conditions = conditions
        self.show = show
        self.didChange = didChange
        self.observeSystem = observeSystem
        self.defaults = defaults
        self.clock = clock
    }
    
    public var limitHour: Int {
        let v = defaults.integer(forKey: Self.hourKey)
        return WorkLimit.hours.contains(v) ? v : 22
    }
    
    public func setLimitHour(_ hour: Int) {
        guard isRunning, WorkLimit.hours.contains(hour) else { return }
        defaults.set(hour, forKey: Self.hourKey)
        resync()
    }
    
    public func start() {
        guard !isRunning else { return }
        isRunning = true
        if observeSystem { observeClockChanges() }
        resync()
    }
    
    public func stop() {
        guard isRunning else { return }
        isRunning = false
        generation += 1
        cancelTimer?()
        cancelTimer = nil
        for (center, token) in observers { center.removeObserver(token) }
        observers.removeAll()
        if isLate { isLate = false; didChange() }
    }
    
    private func observeClockChanges() {
        func watch(_ center: NotificationCenter, _ name: Notification.Name) {
            let token = center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in self?.resync() }
            observers.append((center, token))
        }
        watch(NSWorkspace.shared.notificationCenter, NSWorkspace.didWakeNotification)
        watch(NotificationCenter.default, .NSSystemTimeZoneDidChange)
        watch(NotificationCenter.default, .NSCalendarDayChanged)
    }
    
    /// Recomputes everything from the clock: late flag, the once-per-night HUD, and the single timer
    func resync() {
        guard isRunning else { return }
        let now = clock()
        let late = WorkLimit.isLate(now: now, limitHour: limitHour)
        if late != isLate { isLate = late; didChange() }
        if let night = WorkLimit.nightKey(now: now, limitHour: limitHour), defaults.string(forKey: Self.notifiedKey) != night {
            defaults.set(night, forKey: Self.notifiedKey)      // marked first: skipped nights are not made up
            if conditions().allowsReminder { show() }
        }
        generation += 1
        cancelTimer?()
        let mine = generation
        let delay = max(1, WorkLimit.nextBoundary(after: now, limitHour: limitHour).timeIntervalSince(now))
        cancelTimer = schedule(delay) { [weak self] in self?.fire(generation: mine) }
    }
    
    func fire(generation token: Int) {
        guard isRunning, token == generation else { return }
        resync()
    }
}
