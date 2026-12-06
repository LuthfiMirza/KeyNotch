import Foundation
import Carbon

/// Daily counter state. The day is part of it, so a new local day starts from zero lazily when read.
public struct TasbihState: Codable, Equatable {
    public var day: String
    public var count: Int
    public var rounds: Int          // how many times the target was reached today
    
    public static func dayString(_ date: Date, calendar: Calendar = .current) -> String {
        HydrationState.dayString(date, calendar: calendar)
    }
    
    public static func fresh(for date: Date, calendar: Calendar = .current) -> TasbihState {
        TasbihState(day: dayString(date, calendar: calendar), count: 0, rounds: 0)
    }
    
    public func rolled(to date: Date, calendar: Calendar = .current) -> TasbihState {
        day == Self.dayString(date, calendar: calendar) ? self : .fresh(for: date, calendar: calendar)
    }
    
    public static let targets = 1...1000
    
    /// One more bead. Reaching the target completes a round and starts the next from zero.
    public func tapped(target: Int) -> (state: TasbihState, completedRound: Bool) {
        var next = self
        next.count += 1
        if next.count >= target {
            next.count = 0
            next.rounds = min(9999, next.rounds + 1)
            return (next, true)
        }
        return (next, false)
    }
    
    public func undone() -> TasbihState {
        var next = self
        next.count = max(0, count - 1)
        return next
    }
}

/// Where the global shortcut comes from. The real one is Carbon; tests use a fake.
protocol TasbihHotKey: AnyObject {
    func register(_ onPress: @escaping () -> Void) -> Bool
    func unregister()
}

/// ⌥⇧T through Carbon's RegisterEventHotKey (no Accessibility permission). Owns its own handler,
/// so turning the module off removes both the key and the handler.
final class CarbonTasbihHotKey: TasbihHotKey {
    private var keyRef: EventHotKeyRef?
    private var handler: EventHandlerRef?
    private var onPress: (() -> Void)?
    
    func register(_ onPress: @escaping () -> Void) -> Bool {
        guard keyRef == nil else { return true }
        self.onPress = onPress
        var type = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        let status = InstallEventHandler(GetApplicationEventTarget(), { _, event, userData -> OSStatus in
            guard let userData = userData else { return OSStatus(eventNotHandledErr) }
            var id = EventHotKeyID()
            let got = GetEventParameter(event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID), nil,
                                        MemoryLayout<EventHotKeyID>.size, nil, &id)
            guard got == noErr, id.signature == OSType(0x4B4E5453), id.id == 100 else { return OSStatus(eventNotHandledErr) }
            let me = Unmanaged<CarbonTasbihHotKey>.fromOpaque(userData).takeUnretainedValue()
            DispatchQueue.main.async { me.onPress?() }
            return noErr
        }, 1, &type, Unmanaged.passUnretained(self).toOpaque(), &handler)
        guard status == noErr else { handler = nil; return false }
        let id = EventHotKeyID(signature: OSType(0x4B4E5453), id: 100)   // 'KNTS'
        let keyStatus = RegisterEventHotKey(UInt32(kVK_ANSI_T), UInt32(optionKey | shiftKey), id, GetApplicationEventTarget(), 0, &keyRef)
        if keyStatus != noErr {
            if let handler = handler { RemoveEventHandler(handler) }
            handler = nil
            keyRef = nil
            return false
        }
        return true
    }
    
    func unregister() {
        if let keyRef = keyRef { UnregisterEventHotKey(keyRef) }
        if let handler = handler { RemoveEventHandler(handler) }
        keyRef = nil
        handler = nil
        onPress = nil
    }
}

/// Tasbih counter: ⌥⇧T adds one, with a short HUD. No timer; the only resource it owns is the hotkey.
public final class TasbihModule: ObservableObject, FeatureModule {
    public static let shared = TasbihModule(hotKey: CarbonTasbihHotKey(), show: { title, subtitle, done in
        IslandState.shared.triggerHUD(
            HUDPayload(type: .custom, title: title, subtitle: subtitle, iconName: done ? "checkmark.circle.fill" : "circle.dotted", isSuccess: true),
            duration: done ? 2.2 : 0.7)
    })
    
    static let storeKey = "keynotch_tasbih_v1"
    static let targetKey = "keynotch_tasbih_target"
    public static let presets = [33, 99, 100]
    
    @Published public private(set) var state: TasbihState = .fresh(for: Date())
    @Published public private(set) var isRunning = false
    @Published public private(set) var shortcutWorks = true
    
    private let hotKey: TasbihHotKey
    private let show: (String, String, Bool) -> Void
    private let defaults: UserDefaults
    
    init(hotKey: TasbihHotKey, show: @escaping (String, String, Bool) -> Void, defaults: UserDefaults = .standard) {
        self.hotKey = hotKey
        self.show = show
        self.defaults = defaults
    }
    
    public var target: Int {
        let t = defaults.integer(forKey: Self.targetKey)
        return TasbihState.targets.contains(t) ? t : 33
    }
    
    public func setTarget(_ value: Int) {
        guard isRunning, TasbihState.targets.contains(value) else { return }
        defaults.set(value, forKey: Self.targetKey)
        objectWillChange.send()
    }
    
    public func start() {
        guard !isRunning else { return }
        isRunning = true
        load()
        shortcutWorks = hotKey.register { [weak self] in self?.tap() }
    }
    
    public func stop() {
        guard isRunning else { return }
        isRunning = false
        hotKey.unregister()
    }
    
    public func load(now: Date = Date()) {
        guard isRunning else { return }
        let saved = defaults.data(forKey: Self.storeKey).flatMap { try? JSONDecoder().decode(TasbihState.self, from: $0) }
        let current = (saved ?? .fresh(for: now)).rolled(to: now)
        if current != state { state = current }
    }
    
    private func save() {
        if let data = try? JSONEncoder().encode(state) { defaults.set(data, forKey: Self.storeKey) }
    }
    
    /// Ignored while the module is off, so a late key press cannot change anything
    public func tap(now: Date = Date()) {
        guard isRunning else { return }
        let result = state.rolled(to: now).tapped(target: target)
        state = result.state
        save()
        if result.completedRound {
            show("\(target) tercapai", "Putaran ke-\(state.rounds) hari ini", true)
        } else {
            show("\(state.count) / \(target)", "Putaran \(state.rounds + 1)", false)
        }
    }
    
    public func undo(now: Date = Date()) {
        guard isRunning else { return }
        state = state.rolled(to: now).undone()
        save()
    }
    
    public func reset(now: Date = Date()) {
        guard isRunning else { return }
        state = .fresh(for: now)
        save()
    }
}
