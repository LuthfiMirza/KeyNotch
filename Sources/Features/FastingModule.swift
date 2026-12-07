import Foundation
import AppKit
import Combine

/// Pure timing rules for imsak and iftar. Imsak comes only from the schedule source; iftar is Maghrib.
public enum Fasting {
    public enum Event: String {
        case imsak, buka
        public var label: String { self == .imsak ? "Imsak" : "Buka" }
    }
    
    /// The HUD waits this long after the event so the adzan and prayer reminder HUDs that fire at the same
    /// moment (they show for up to 5 s) do not replace it
    public static let announceDelay: TimeInterval = 7
    /// A timer that fires later than this after the event (Mac was asleep) shows nothing
    public static let lateLimit: TimeInterval = 120
    
    /// The first event strictly after `after`, today or tomorrow. A missing or unreadable time is skipped.
    public static func next(imsak: String?, maghrib: String?, after: Date,
                            calendar: Calendar = .current) -> (event: Event, at: Date)? {
        let times: [(Event, String?)] = [(.imsak, imsak), (.buka, maghrib)]
        for offset in 0...1 {
            guard let day = calendar.date(byAdding: .day, value: offset, to: after) else { continue }
            let found = times.compactMap { event, text -> (event: Event, at: Date)? in
                let parts = (text ?? "").split(separator: ":").compactMap { Int($0) }
                guard parts.count == 2,
                      let at = calendar.date(bySettingHour: parts[0], minute: parts[1], second: 0, of: day),
                      at > after else { return nil }
                return (event, at)
            }.min { $0.at < $1.at }
            if let found = found { return found }
        }
        return nil
    }
    
    public static func remaining(_ interval: TimeInterval) -> String {
        let minutes = Int((max(0, interval) / 60).rounded(.up))
        if minutes < 1 { return "sekarang" }
        if minutes < 60 { return "\(minutes) menit lagi" }
        let rest = minutes % 60
        return rest == 0 ? "\(minutes / 60) jam lagi" : "\(minutes / 60) jam \(rest) menit lagi"
    }
}

/// A HUD at imsak and at iftar, and the next of the two as a clock time in the compact notch.
/// One one-shot timer while on; no timer or observer while off.
public final class FastingModule: ObservableObject, FeatureModule {
    public static let shared = FastingModule(
        schedule: { delay, fire in
            let timer = Timer(timeInterval: delay, repeats: false) { _ in fire() }
            timer.tolerance = 1
            RunLoop.main.add(timer, forMode: .common)
            return { timer.invalidate() }
        },
        times: {
            let daily = DailyInfoService.shared
            guard daily.showPrayerTimes else { return (nil, nil) }
            return (daily.imsakTime, daily.prayers.first { $0.id == "Maghrib" }?.timeString)
        },
        changes: {
            // @Published fires before the value changes, so read it on the next run loop turn
            Publishers.Merge3(DailyInfoService.shared.$prayers.map { _ in () },
                              DailyInfoService.shared.$imsakTime.map { _ in () },
                              DailyInfoService.shared.$showPrayerTimes.map { _ in () })
                .dropFirst(3)
                .receive(on: DispatchQueue.main)
                .eraseToAnyPublisher()
        },
        show: { title, subtitle in
            // passive: Meeting and Presentation hold it. throughQuiet: the adzan quiet window must not,
            // because iftar is the Maghrib adzan.
            IslandState.shared.triggerHUD(
                HUDPayload(type: .custom, title: title, subtitle: subtitle, iconName: "sunset.fill", isSuccess: true),
                duration: 6.0, passive: true, throughQuiet: true)
        },
        badge: { DailyInfoService.shared.fastingBadge = $0 },
        refreshData: { DailyInfoService.shared.refreshIfNeeded() },
        observeSystem: true)
    
    static let compactKey = "keynotch_fasting_compact"
    
    @Published public private(set) var isRunning = false
    @Published public private(set) var nextEvent: Fasting.Event? = nil
    @Published public private(set) var nextAt: Date? = nil
    @Published public private(set) var showsInCompact: Bool
    
    private let schedule: (TimeInterval, @escaping () -> Void) -> () -> Void
    private let times: () -> (imsak: String?, maghrib: String?)
    private let changes: () -> AnyPublisher<Void, Never>
    private let show: (String, String) -> Void
    private let badge: (String?) -> Void
    private let refreshData: () -> Void
    private let observeSystem: Bool
    private let defaults: UserDefaults
    private let clock: () -> Date
    private var cancelTimer: (() -> Void)?
    private var generation = 0
    private var handled: Date?               // last event time already acted on
    private var subscription: AnyCancellable?
    private var observers: [(NotificationCenter, NSObjectProtocol)] = []
    var observerCount: Int { observers.count }
    
    init(schedule: @escaping (TimeInterval, @escaping () -> Void) -> () -> Void,
         times: @escaping () -> (imsak: String?, maghrib: String?),
         changes: @escaping () -> AnyPublisher<Void, Never>,
         show: @escaping (String, String) -> Void, badge: @escaping (String?) -> Void,
         refreshData: @escaping () -> Void, observeSystem: Bool,
         defaults: UserDefaults = .standard, clock: @escaping () -> Date = Date.init) {
        self.schedule = schedule
        self.times = times
        self.changes = changes
        self.show = show
        self.badge = badge
        self.refreshData = refreshData
        self.observeSystem = observeSystem
        self.defaults = defaults
        self.clock = clock
        showsInCompact = (defaults.object(forKey: Self.compactKey) as? Bool) ?? true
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
        badge(nil)
        handled = nil
    }
    
    public func setShowsInCompact(_ on: Bool) {
        showsInCompact = on
        defaults.set(on, forKey: Self.compactKey)
        resync()
    }
    
    /// Recomputes the single timer and the compact badge from the current schedule
    public func resync() {
        guard isRunning else { return }
        cancel()
        let now = clock()
        let current = times()
        // An event whose HUD is still pending (inside the announce delay) must survive a resync
        let after = max(now.addingTimeInterval(-Fasting.announceDelay), handled ?? .distantPast)
        guard let next = Fasting.next(imsak: current.imsak, maghrib: current.maghrib, after: after) else {
            badge(nil)
            return
        }
        nextEvent = next.event
        nextAt = next.at
        badge(showsInCompact ? "\(next.event.label) \(Self.clockText(next.at))" : nil)
        let expected = generation
        let delay = max(0.5, next.at.timeIntervalSince(now) + Fasting.announceDelay)
        cancelTimer = schedule(delay) { [weak self] in
            self?.fire(next.event, at: next.at, generation: expected)
        }
    }
    
    private func fire(_ event: Fasting.Event, at: Date, generation expected: Int) {
        guard isRunning, expected == generation else { return }
        handled = at
        if clock().timeIntervalSince(at) <= Fasting.lateLimit {
            switch event {
            case .imsak: show("Waktu imsak", "Pukul \(Self.clockText(at)) · selesaikan sahur")
            case .buka: show("Waktu buka puasa", "Maghrib \(Self.clockText(at)) · selamat berbuka")
            }
        }
        resync()
    }
    
    private static func clockText(_ date: Date) -> String {
        let parts = Calendar.current.dateComponents([.hour, .minute], from: date)
        return String(format: "%02d:%02d", parts.hour ?? 0, parts.minute ?? 0)
    }
    
    private func cancel() {
        generation += 1
        cancelTimer?()
        cancelTimer = nil
        nextEvent = nil
        nextAt = nil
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
