import Foundation
import AppKit
import Combine

/// Pure timing rules for the adzan quiet mode.
public enum AdzanQuiet {
    public static let durations = [5, 10, 15, 20]
    /// A timer that fires later than this after the prayer time (Mac was asleep) does nothing
    public static let lateLimit: TimeInterval = 120
    
    /// The first prayer strictly after `after`, today or tomorrow
    public static func next(_ prayers: [PrayerTimeItem], after: Date, calendar: Calendar = .current) -> (name: String, at: Date)? {
        for offset in 0...1 {
            guard let day = calendar.date(byAdding: .day, value: offset, to: after) else { continue }
            let found = prayers.compactMap { item -> (name: String, at: Date)? in
                let parts = item.timeString.split(separator: ":").compactMap { Int($0) }
                guard parts.count == 2,
                      let at = calendar.date(bySettingHour: parts[0], minute: parts[1], second: 0, of: day),
                      at > after else { return nil }
                return (item.name, at)
            }.min { $0.at < $1.at }
            if let found = found { return found }
        }
        return nil
    }
}

/// At prayer time: pause music that is known to be playing and hold messages and passive HUDs for a few
/// minutes. Music is never resumed automatically. One one-shot timer while on; none while off.
public final class AdzanQuietModule: ObservableObject, FeatureModule {
    public static let shared = AdzanQuietModule(
        schedule: { delay, fire in
            let timer = Timer(timeInterval: delay, repeats: false) { _ in fire() }
            timer.tolerance = 1
            RunLoop.main.add(timer, forMode: .common)
            return { timer.invalidate() }
        },
        prayers: { DailyInfoService.shared.showPrayerTimes ? DailyInfoService.shared.prayers : [] },
        changes: {
            // @Published fires before the value changes, so read it on the next run loop turn
            Publishers.Merge(DailyInfoService.shared.$prayers.map { _ in () },
                             DailyInfoService.shared.$showPrayerTimes.map { _ in () })
                .dropFirst(2)
                .receive(on: DispatchQueue.main)
                .eraseToAnyPublisher()
        },
        isPlaying: { MediaRemoteService.shared.isPlaying },
        pause: { MediaRemoteService.shared.pauseOnly() },
        inMeeting: {
            PrivacyGuardService.shared.isCameraInUse || (CalendarMeetingService.shared.nextMeeting?.isOngoing ?? false)
        },
        show: { title, subtitle in
            IslandState.shared.triggerHUD(
                HUDPayload(type: .custom, title: title, subtitle: subtitle, iconName: "moon.stars.fill", isSuccess: true),
                duration: 5.0, passive: true)
        },
        hold: { ProfileService.shared.quietUntil = $0 },
        refreshData: { DailyInfoService.shared.refreshIfNeeded() },
        observeSystem: true)
    
    static let minutesKey = "keynotch_adzan_quiet_mins"
    static let pauseKey = "keynotch_adzan_quiet_pause"
    static let reportKey = "keynotch_adzan_quiet_last"
    
    @Published public private(set) var isRunning = false
    @Published public private(set) var nextFire: Date? = nil
    @Published public private(set) var nextName: String? = nil
    @Published public private(set) var quietUntil: Date? = nil
    @Published public private(set) var minutes: Int
    @Published public private(set) var pausesMusic: Bool
    /// What happened last time (real or test), so a silent miss can be explained
    @Published public private(set) var lastReport: String?
    
    private let schedule: (TimeInterval, @escaping () -> Void) -> () -> Void
    private let prayers: () -> [PrayerTimeItem]
    private let changes: () -> AnyPublisher<Void, Never>
    private let isPlaying: () -> Bool
    private let pause: () -> Void
    private let inMeeting: () -> Bool
    private let show: (String, String) -> Void
    private let hold: (Date?) -> Void
    private let refreshData: () -> Void
    private let observeSystem: Bool
    private let defaults: UserDefaults
    private let clock: () -> Date
    private var cancelTimer: (() -> Void)?
    private var generation = 0
    private var handled: Date?               // last prayer time already acted on
    private var subscription: AnyCancellable?
    private var observers: [(NotificationCenter, NSObjectProtocol)] = []
    var observerCount: Int { observers.count }
    
    init(schedule: @escaping (TimeInterval, @escaping () -> Void) -> () -> Void,
         prayers: @escaping () -> [PrayerTimeItem], changes: @escaping () -> AnyPublisher<Void, Never>,
         isPlaying: @escaping () -> Bool, pause: @escaping () -> Void, inMeeting: @escaping () -> Bool,
         show: @escaping (String, String) -> Void, hold: @escaping (Date?) -> Void,
         refreshData: @escaping () -> Void, observeSystem: Bool,
         defaults: UserDefaults = .standard, clock: @escaping () -> Date = Date.init) {
        self.schedule = schedule
        self.prayers = prayers
        self.changes = changes
        self.isPlaying = isPlaying
        self.pause = pause
        self.inMeeting = inMeeting
        self.show = show
        self.hold = hold
        self.refreshData = refreshData
        self.observeSystem = observeSystem
        self.defaults = defaults
        self.clock = clock
        let stored = defaults.integer(forKey: Self.minutesKey)
        minutes = AdzanQuiet.durations.contains(stored) ? stored : 10
        pausesMusic = (defaults.object(forKey: Self.pauseKey) as? Bool) ?? true
        lastReport = defaults.string(forKey: Self.reportKey)
    }
    
    public func start() {
        guard !isRunning else { return }
        isRunning = true
        if observeSystem { addObservers() }
        subscription = changes().sink { [weak self] in self?.resync() }
        refreshData()
        resync()
    }
    
    public func stop() {
        guard isRunning else { return }
        isRunning = false
        subscription = nil
        observers.forEach { $0.0.removeObserver($0.1) }
        observers = []
        cancel()
        endQuiet()
        handled = nil
    }
    
    public func setMinutes(_ value: Int) {
        guard AdzanQuiet.durations.contains(value) else { return }
        minutes = value
        defaults.set(value, forKey: Self.minutesKey)
    }
    
    public func setPausesMusic(_ on: Bool) {
        pausesMusic = on
        defaults.set(on, forKey: Self.pauseKey)
    }
    
    public func endQuiet() {
        quietUntil = nil
        hold(nil)
    }
    
    /// Recomputes the single timer from the current schedule
    public func resync() {
        guard isRunning else { return }
        cancel()
        let now = clock()
        if let until = quietUntil, until <= now { quietUntil = nil }
        let after = max(now, handled ?? now)
        guard let next = AdzanQuiet.next(prayers(), after: after) else { return }
        nextFire = next.at
        nextName = next.name
        let expected = generation
        cancelTimer = schedule(max(0.5, next.at.timeIntervalSince(now))) { [weak self] in
            self?.fire(next.name, at: next.at, generation: expected)
        }
    }
    
    private func fire(_ name: String, at: Date, generation expected: Int) {
        guard isRunning, expected == generation else { return }
        handled = at
        let late = clock().timeIntervalSince(at)
        if late <= AdzanQuiet.lateLimit { enter(name) }
        else { report(name, "dilewati, terlambat \(Int(late / 60)) menit (Mac tidur atau app ditunda macOS)") }
        resync()
    }
    
    /// Same music step and HUD as at prayer time, without holding other HUDs
    public func testNow() {
        guard isRunning else { return }
        let outcome = pauseIfPlaying()
        report("Uji", outcome)
        show("Uji mode tenang", outcome)
    }
    
    private func pauseIfPlaying() -> String {
        // Only pause what is known to be playing, and never during a meeting (it could be the meeting itself)
        if !pausesMusic { return "jeda musik dimatikan" }
        if inMeeting() { return "sedang meeting, musik tidak dijeda" }
        if !isPlaying() { return "tidak ada musik yang terdeteksi diputar" }
        pause()
        return "musik dijeda"
    }
    
    private func report(_ name: String, _ outcome: String) {
        let f = DateFormatter()
        f.dateFormat = "d MMM HH.mm"
        lastReport = "\(name), \(f.string(from: clock())): \(outcome)"
        defaults.set(lastReport, forKey: Self.reportKey)
    }
    
    private func enter(_ name: String) {
        var parts = ["Mode tenang \(minutes) menit"]
        let outcome = pauseIfPlaying()
        if outcome == "musik dijeda" { parts.append(outcome) }
        report(name, outcome)
        show("Waktu \(name)", parts.joined(separator: " · "))   // before the hold, or it would hold itself
        let until = clock().addingTimeInterval(Double(minutes) * 60)
        quietUntil = until
        hold(until)
    }
    
    private func cancel() {
        generation += 1
        cancelTimer?()
        cancelTimer = nil
        nextFire = nil
        nextName = nil
    }
    
    private func addObservers() {
        let resyncAndRefresh: (Notification) -> Void = { [weak self] _ in
            self?.refreshData()
            self?.resync()
        }
        let workspace = NSWorkspace.shared.notificationCenter
        let center = NotificationCenter.default
        observers = [
            (workspace, workspace.addObserver(forName: NSWorkspace.didWakeNotification, object: nil, queue: .main, using: resyncAndRefresh)),
            (center, center.addObserver(forName: .NSSystemTimeZoneDidChange, object: nil, queue: .main, using: resyncAndRefresh)),
            (center, center.addObserver(forName: .NSCalendarDayChanged, object: nil, queue: .main, using: resyncAndRefresh))
        ]
    }
}
