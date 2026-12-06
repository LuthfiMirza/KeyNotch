import Foundation
import AppKit

/// Stored bills, usable even when the module is off (to delete them)
public enum BillStore {
    static let billsKey = "keynotch_bills_v1"
    static let notifiedKey = "keynotch_bills_notified_v1"
    
    public static func load(_ defaults: UserDefaults = .standard) -> [Bill] {
        defaults.data(forKey: billsKey).flatMap { try? JSONDecoder().decode([Bill].self, from: $0) } ?? []
    }
    
    public static func save(_ bills: [Bill], _ defaults: UserDefaults = .standard) {
        if let data = try? JSONEncoder().encode(bills) { defaults.set(data, forKey: billsKey) }
    }
    
    public static func loadNotified(_ defaults: UserDefaults = .standard) -> Set<String> {
        Set(defaults.stringArray(forKey: notifiedKey) ?? [])
    }
    
    public static func saveNotified(_ keys: Set<String>, _ defaults: UserDefaults = .standard) {
        defaults.set(Array(keys), forKey: notifiedKey)
    }
    
    /// Removes every stored bill and the reminder log
    public static func wipe(_ defaults: UserDefaults = .standard) {
        defaults.removeObject(forKey: billsKey)
        defaults.removeObject(forKey: notifiedKey)
    }
}

/// Monthly bill reminders: one HUD three days before and one on the due day, at 09:00. A single
/// one-shot timer to the next reminder; recomputed after wake, time zone and date changes.
/// It only reminds. It never pays, never stores account numbers, and HUDs show names only.
public final class BillsModule: ObservableObject, FeatureModule {
    public static let shared = BillsModule(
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
        show: { title, subtitle in
            IslandState.shared.triggerHUD(
                HUDPayload(type: .custom, title: title, subtitle: subtitle, iconName: "creditcard.fill", isSuccess: true),
                duration: 5.0, passive: true)
        },
        observeSystem: true)
    
    @Published public private(set) var bills: [Bill] = []
    @Published public private(set) var isRunning = false
    
    static let retryDelay: TimeInterval = 20 * 60
    
    private let schedule: (TimeInterval, @escaping () -> Void) -> () -> Void
    private let conditions: () -> BreakConditions
    private let show: (String, String) -> Void
    private let observeSystem: Bool
    private let defaults: UserDefaults
    private let clock: () -> Date
    private var cancelTimer: (() -> Void)?
    private var generation = 0
    private var observers: [(NotificationCenter, NSObjectProtocol)] = []
    var observerCount: Int { observers.count }
    
    init(schedule: @escaping (TimeInterval, @escaping () -> Void) -> () -> Void,
         conditions: @escaping () -> BreakConditions, show: @escaping (String, String) -> Void,
         observeSystem: Bool, defaults: UserDefaults = .standard, clock: @escaping () -> Date = Date.init) {
        self.schedule = schedule
        self.conditions = conditions
        self.show = show
        self.observeSystem = observeSystem
        self.defaults = defaults
        self.clock = clock
    }
    
    public func start() {
        guard !isRunning else { return }
        isRunning = true
        bills = BillStore.load(defaults)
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
    
    // MARK: - Editing (ignored while the module is off)
    
    @discardableResult
    public func add(name: String, dueDay: Int, amount: Int?) throws -> Bill {
        guard isRunning else { throw BillError.moduleOff }
        let bill = try BillEngine.make(name: name, dueDay: dueDay, amount: amount, existing: bills.count)
        bills.append(bill)
        BillStore.save(bills, defaults)
        // The user just typed it, so do not announce a reminder for this moment
        let now = clock()
        var notified = BillStore.loadNotified(defaults)
        BillEngine.pending(bills: [bill], now: now, notified: notified).forEach { notified.insert($0.key) }
        BillStore.saveNotified(notified, defaults)
        resync()
        return bill
    }
    
    public func remove(id: String) {
        guard isRunning else { return }
        bills.removeAll { $0.id == id }
        BillStore.save(bills, defaults)
        resync()
    }
    
    public func removeAll() {
        guard isRunning else { return }
        bills = []
        BillStore.wipe(defaults)
        resync()
    }
    
    // MARK: - Scheduling
    
    func resync() {
        guard isRunning else { return }
        let now = clock()
        var notified = BillEngine.pruned(BillStore.loadNotified(defaults), now: now)
        let due = BillEngine.pending(bills: bills, now: now, notified: notified)
        var next = BillEngine.nextReminderTime(bills: bills, after: now)
        if !due.isEmpty {
            if conditions().allowsReminder {
                due.forEach { notified.insert($0.key) }
                let text = BillEngine.message(for: due)
                show(text.title, text.subtitle)
            } else {
                // Not made up forever: try again soon, but only while the reminder is still for today
                next = min(next ?? .distantFuture, now.addingTimeInterval(Self.retryDelay))
            }
        }
        BillStore.saveNotified(notified, defaults)
        generation += 1
        cancelTimer?()
        cancelTimer = nil
        guard let target = next else { return }
        let mine = generation
        cancelTimer = schedule(max(1, target.timeIntervalSince(now))) { [weak self] in self?.fire(generation: mine) }
    }
    
    func fire(generation token: Int) {
        guard isRunning, token == generation else { return }
        resync()
    }
}
