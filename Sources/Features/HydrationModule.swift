import Foundation
import Combine

/// Daily counters. The day is part of the state, so a new local day starts from zero lazily when read.
public struct HydrationState: Codable, Equatable {
    public var day: String
    public var water: Int
    public var stretch: Int
    public static let maxCount = 99
    
    public static func dayString(_ date: Date, calendar: Calendar = .current) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }
    
    public static func fresh(for date: Date, calendar: Calendar = .current) -> HydrationState {
        HydrationState(day: dayString(date, calendar: calendar), water: 0, stretch: 0)
    }
    
    /// Same state if it is still today, otherwise a fresh day
    public func rolled(to date: Date, calendar: Calendar = .current) -> HydrationState {
        day == Self.dayString(date, calendar: calendar) ? self : .fresh(for: date, calendar: calendar)
    }
    
    public func adding(water: Int = 0, stretch: Int = 0) -> HydrationState {
        var next = self
        next.water = min(Self.maxCount, max(0, water + self.water))
        next.stretch = min(Self.maxCount, max(0, stretch + self.stretch))
        return next
    }
}

/// First plug-and-play module. No timer, no observer: it only reads and writes one small value.
public final class HydrationModule: ObservableObject, FeatureModule {
    public static let shared = HydrationModule()
    static let storeKey = "keynotch_hydration_v1"
    static let targetKey = "keynotch_hydration_target"
    
    @Published public private(set) var state: HydrationState = .fresh(for: Date())
    @Published public private(set) var isRunning = false
    private let defaults: UserDefaults
    
    public init(defaults: UserDefaults = .standard) { self.defaults = defaults }
    
    public var target: Int {
        let t = defaults.integer(forKey: Self.targetKey)
        return (1...20).contains(t) ? t : 8
    }
    
    public func setTarget(_ value: Int) {
        guard isRunning, (1...20).contains(value) else { return }
        defaults.set(value, forKey: Self.targetKey)
        objectWillChange.send()
    }
    
    public func start() {
        guard !isRunning else { return }
        isRunning = true
        load()
    }
    
    public func stop() {
        guard isRunning else { return }
        isRunning = false
    }
    
    /// Re-reads today's value; a new day silently starts from zero
    public func load(now: Date = Date()) {
        guard isRunning else { return }
        let saved = defaults.data(forKey: Self.storeKey).flatMap { try? JSONDecoder().decode(HydrationState.self, from: $0) }
        let current = (saved ?? .fresh(for: now)).rolled(to: now)
        if current != state { state = current }
    }
    
    /// Ignored while the module is off, so a late tap or callback cannot change anything
    public func add(water: Int = 0, stretch: Int = 0, now: Date = Date()) {
        guard isRunning else { return }
        let next = state.rolled(to: now).adding(water: water, stretch: stretch)
        state = next
        if let data = try? JSONEncoder().encode(next) { defaults.set(data, forKey: Self.storeKey) }
    }
}
