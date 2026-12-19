import SwiftUI
import Combine

public enum IslandTab: String, CaseIterable, Identifiable {
    case controls = "Controls"
    case music = "Music"
    case notes = "Reminders"
    case devices = "Devices"
    case shelf = "Shelf"
    case ai = "AI"
    case widgets = "Widget"
    case tasks = "Tugas"
    
    public var id: String { rawValue }

    /// What people read. The raw value stays as it is because it is stored in preferences.
    var title: String {
        switch self {
        case .controls: return "Kontrol"
        case .music: return "Musik"
        case .notes: return "Catatan"
        case .devices: return "Perangkat"
        case .shelf: return "Shelf"
        case .ai: return "AI"
        case .widgets: return "Widget"
        case .tasks: return "Tugas"
        }
    }
    
    var isOptional: Bool { self == .widgets || self == .tasks }

    public var iconName: String {
        switch self {
        case .controls: return "slider.horizontal.3"
        case .music: return "music.note"
        case .notes: return "checklist"
        case .devices: return "bolt.horizontal.fill"
        case .shelf: return "tray.and.arrow.down.fill"
        case .ai: return "gauge"
        case .widgets: return "square.grid.2x2"
        case .tasks: return "checkmark.circle"
        }
    }
}

public enum HUDType {
    case volume
    case brightness
    case capsLock
    case battery
    case bluetooth
    case custom
    case whatsapp
    case incomingCall
}

public struct ActiveCallState: Equatable {
    public let callerName: String
    public let callSource: String // e.g. "from iPhone", "WhatsApp Audio", "FaceTime"
    public let startDate: Date
    public let isVideo: Bool
    public var isMuted: Bool
    public let avatarImagePath: String?
    
    public init(
        callerName: String,
        callSource: String = "WhatsApp Audio",
        startDate: Date = Date(),
        isVideo: Bool = false,
        isMuted: Bool = false,
        avatarImagePath: String? = nil
    ) {
        self.callerName = callerName
        self.callSource = callSource
        self.startDate = startDate
        self.isVideo = isVideo
        self.isMuted = isMuted
        self.avatarImagePath = avatarImagePath
    }
}

public struct HUDPayload: Identifiable, Equatable {
    public let id: UUID = UUID()
    public let type: HUDType
    public let title: String
    public let subtitle: String?
    public let iconName: String
    public let value: Float? // 0.0 ... 1.0 (for progress ring or volume slider)
    public let rightDetail: String?
    public let customBadgeIcon: String?
    public let isSuccess: Bool
    public let avatarImagePath: String?
    public let timestampText: String?
    
    public init(
        type: HUDType,
        title: String,
        subtitle: String? = nil,
        iconName: String,
        value: Float? = nil,
        rightDetail: String? = nil,
        customBadgeIcon: String? = nil,
        isSuccess: Bool = true,
        avatarImagePath: String? = nil,
        timestampText: String? = nil
    ) {
        self.type = type
        self.title = title
        self.subtitle = subtitle
        self.iconName = iconName
        self.value = value
        self.rightDetail = rightDetail
        self.customBadgeIcon = customBadgeIcon
        self.isSuccess = isSuccess
        self.avatarImagePath = avatarImagePath
        self.timestampText = timestampText
    }
    
    public static func == (lhs: HUDPayload, rhs: HUDPayload) -> Bool {
        lhs.id == rhs.id
    }
}

public final class IslandState: ObservableObject {
    public static let shared = IslandState()
    
    // Core Display States
    @Published public var isExpanded: Bool = false
    @Published public var isHoverPeekMode: Bool {
        didSet {
            UserDefaults.standard.set(isHoverPeekMode, forKey: "isHoverPeekMode")
        }
    }
    @Published public var isPeeking: Bool = false
    @Published public var isHidden: Bool = false
    @Published public var selectedTab: IslandTab = .controls
    @Published public var activeHUD: HUDPayload? = nil
    @Published public var activeCall: ActiveCallState? = nil
    @Published public var isReplyingWhatsApp: Bool = false
    @Published var isEditingTask = false

    var acceptsTaskInput: Bool { isExpanded && selectedTab == .tasks && isEditingTask && activeHUD == nil }
    /// The clipboard search field is open, so the panel may become key to receive typing.
    @Published var isSearchingClipboard = false
    var acceptsClipboardSearch: Bool { isExpanded && selectedTab == .shelf && isSearchingClipboard && activeHUD == nil }
    
    // Tab Customization (Show/Hide tabs & Default tab)
    @Published public var hiddenTabRawValues: Set<String> {
        didSet {
            UserDefaults.standard.set(Array(hiddenTabRawValues), forKey: "keynotch_hidden_tabs")
            ensureSelectedTabIsVisible()
        }
    }
    @Published public var defaultTabRawValue: String {
        didSet {
            UserDefaults.standard.set(defaultTabRawValue, forKey: "keynotch_default_tab")
        }
    }
    
    // Notch Appearance & Compact Widget Preferences
    @Published public var expandedWidthPreset: Int {
        didSet {
            UserDefaults.standard.set(expandedWidthPreset, forKey: "keynotch_expanded_width")
        }
    }
    @Published public var showAIPetsInCompactNotch: Bool {
        didSet {
            UserDefaults.standard.set(showAIPetsInCompactNotch, forKey: "keynotch_show_ai_pets_compact")
        }
    }
    @Published var characterRoster: CharacterRoster {
        didSet {
            if characterRoster != oldValue { characterRoster.save(to: .standard) }
        }
    }
    /// Characters with the mascot head walking beside the notch (off by default)
    @Published public var characterWalk: Bool {
        didSet { UserDefaults.standard.set(characterWalk, forKey: "keynotch_char_desktop") }
    }
    /// Walkers wear the mascot head (otherwise their own face)
    @Published public var characterWalkMascot: Bool {
        didSet { UserDefaults.standard.set(characterWalkMascot, forKey: "keynotch_char_walk_mascot") }
    }
    @Published var characterAuto: Bool {
        didSet { UserDefaults.standard.set(characterAuto, forKey: "keynotch_char_auto") }
    }
    @Published var characterDisabledActivities: Set<String> {
        didSet { UserDefaults.standard.set(characterDisabledActivities.sorted(), forKey: "keynotch_char_disabled_activities") }
    }
    @Published public var useCouplePet: Bool {
        didSet {
            UserDefaults.standard.set(useCouplePet, forKey: "keynotch_couple_pet")
        }
    }
    /// false = lyrics only while Spotify is the active player; true = any player (YouTube, Music, ...)
    @Published public var lyricsFromAllPlayers: Bool {
        didSet { UserDefaults.standard.set(lyricsFromAllPlayers, forKey: "keynotch_lyrics_all_players") }
    }
    /// Low-battery (20 and 10 percent) and fully-charged HUDs
    @Published public var batteryAlertsEnabled: Bool {
        didSet { UserDefaults.standard.set(batteryAlertsEnabled, forKey: "keynotch_battery_alerts") }
    }
    @Published public var showLyricsInCompactNotch: Bool {
        didSet { UserDefaults.standard.set(showLyricsInCompactNotch, forKey: "keynotch_show_lyrics_compact") }
    }
    @Published public var showTimerInCompactNotch: Bool {
        didSet {
            UserDefaults.standard.set(showTimerInCompactNotch, forKey: "keynotch_show_timer_compact")
        }
    }
    
    public var visibleTabs: [IslandTab] {
        let filtered = IslandTab.allCases.filter { tab in
            if tab == .widgets { return ModuleRegistry.shared.isEnabled(WidgetsModule.id) }
            if tab == .tasks { return TasksModule.isAvailable(ModuleRegistry.shared) }
            return !hiddenTabRawValues.contains(tab.rawValue)
        }
        return filtered.isEmpty ? [.controls] : filtered
    }
    
    public func isTabEnabled(_ tab: IslandTab) -> Bool {
        !hiddenTabRawValues.contains(tab.rawValue)
    }
    
    public func setTabEnabled(_ tab: IslandTab, enabled: Bool) {
        guard !tab.isOptional else { return }
        if enabled {
            hiddenTabRawValues.remove(tab.rawValue)
        } else {
            // Always keep at least 1 tab visible
            guard visibleTabs.filter({ !$0.isOptional }).count > 1 else { return }
            hiddenTabRawValues.insert(tab.rawValue)
        }
    }
    
    func ensureSelectedTabIsVisible() {
        if !visibleTabs.contains(selectedTab), let first = visibleTabs.first {
            selectedTab = first
        }
    }
    
    // Notch Dimensions & Hardware Awareness
    @Published public var hasPhysicalNotch: Bool = false
    @Published public var notchWidth: CGFloat = 210
    @Published public var notchHeight: CGFloat = 36
    
    // Full Screen Auto-Hide
    @Published public var autoHideOnFullScreen: Bool {
        didSet {
            UserDefaults.standard.set(autoHideOnFullScreen, forKey: "autoHideOnFullScreen")
        }
    }
    @Published public var isFullScreenAppActive: Bool = false
    
    public var shouldHideForFullScreen: Bool {
        autoHideOnFullScreen && isFullScreenAppActive && !isPeeking && !isExpanded && activeHUD == nil
    }
    
    private var hudDismissTimer: AnyCancellable?
    
    private init() {
        let savedHidden = UserDefaults.standard.stringArray(forKey: "keynotch_hidden_tabs") ?? []
        self.hiddenTabRawValues = Set(savedHidden)
        self.defaultTabRawValue = UserDefaults.standard.string(forKey: "keynotch_default_tab") ?? "last"
        let savedWidth = UserDefaults.standard.integer(forKey: "keynotch_expanded_width")
        self.expandedWidthPreset = [520, 540, 600].contains(savedWidth) ? savedWidth : 540
        self.showAIPetsInCompactNotch = UserDefaults.standard.object(forKey: "keynotch_show_ai_pets_compact") as? Bool ?? true
        self.characterRoster = CharacterRoster.load(from: .standard)
        self.characterWalk = UserDefaults.standard.bool(forKey: "keynotch_char_desktop")
        self.characterWalkMascot = UserDefaults.standard.object(forKey: "keynotch_char_walk_mascot") as? Bool ?? true
        self.characterAuto = UserDefaults.standard.bool(forKey: "keynotch_char_auto")
        self.characterDisabledActivities = Set(UserDefaults.standard.stringArray(forKey: "keynotch_char_disabled_activities") ?? [])
        self.useCouplePet = UserDefaults.standard.object(forKey: "keynotch_couple_pet") as? Bool ?? false
        self.showTimerInCompactNotch = UserDefaults.standard.object(forKey: "keynotch_show_timer_compact") as? Bool ?? true
        self.lyricsFromAllPlayers = UserDefaults.standard.object(forKey: "keynotch_lyrics_all_players") as? Bool ?? false
        self.showLyricsInCompactNotch = UserDefaults.standard.object(forKey: "keynotch_show_lyrics_compact") as? Bool ?? true
        self.batteryAlertsEnabled = UserDefaults.standard.object(forKey: "keynotch_battery_alerts") as? Bool ?? true
        self.isHoverPeekMode = UserDefaults.standard.bool(forKey: "isHoverPeekMode")
        if UserDefaults.standard.object(forKey: "autoHideOnFullScreen") == nil {
            self.autoHideOnFullScreen = true
        } else {
            self.autoHideOnFullScreen = UserDefaults.standard.bool(forKey: "autoHideOnFullScreen")
        }
        ensureSelectedTabIsVisible()
        updateScreenMetrics()
    }
    
    public func toggleAutoHideFullScreen() {
        withAnimation(.spring(response: 0.35, dampingFraction: 0.78)) {
            autoHideOnFullScreen.toggle()
        }
    }
    
    public func updateScreenMetrics() {
        guard let screen = NotchScreen.shared.current else { return }
        
        var hasNotch = false
        var height: CGFloat = 36
        var width: CGFloat = 210
        
        if #available(macOS 12.0, *) {
            let topInset = screen.safeAreaInsets.top
            if topInset > 0 {
                hasNotch = true
                height = max(32, topInset)
            }
            if let leftAux = screen.auxiliaryTopLeftArea, let rightAux = screen.auxiliaryTopRightArea {
                hasNotch = true
                let gap = rightAux.minX - leftAux.maxX
                if gap > 100 {
                    width = gap
                }
            }
        }
        
        self.hasPhysicalNotch = hasNotch
        self.notchHeight = hasNotch ? height : 36
        self.notchWidth = hasNotch ? width : 210
    }
    
    // MARK: - Actions
    
    public func toggleExpand() {
        withAnimation(.spring(response: 0.35, dampingFraction: 0.78)) {
            isExpanded.toggle()
            if isExpanded {
                applyDefaultTabIfConfigured()
                isPeeking = false
                activeHUD = nil
            }
        }
    }
    
    public func expand(tab: IslandTab? = nil) {
        withAnimation(.spring(response: 0.35, dampingFraction: 0.78)) {
            if let tab = tab {
                selectedTab = tab
            } else {
                applyDefaultTabIfConfigured()
            }
            isExpanded = true
            isPeeking = false
            activeHUD = nil
        }
    }
    
    private func applyDefaultTabIfConfigured() {
        if defaultTabRawValue != "last",
           let configured = IslandTab(rawValue: defaultTabRawValue),
           visibleTabs.contains(configured) {
            selectedTab = configured
        } else {
            ensureSelectedTabIsVisible()
        }
    }
    
    public func collapse() {
        withAnimation(.spring(response: 0.35, dampingFraction: 0.78)) {
            isExpanded = false
            isPeeking = false
        }
    }
    
    public func setHoverPeekMode(_ enabled: Bool) {
        isHoverPeekMode = enabled
        if !enabled {
            isPeeking = false
        }
    }
    
    public func toggleHoverPeekMode() {
        setHoverPeekMode(!isHoverPeekMode)
    }
    
    public func toggleHidden() {
        withAnimation(.spring(response: 0.35, dampingFraction: 0.78)) {
            isHidden.toggle()
            if isHidden {
                isExpanded = false
                isPeeking = false
            }
        }
    }
    
    public enum PageSlideDirection {
        case forward
        case backward
    }
    
    @Published public var slideDirection: PageSlideDirection = .forward
    
    public func selectTab(at index: Int) {
        let tabs = visibleTabs
        guard index >= 0 && index < tabs.count else { return }
        let current = tabs.firstIndex(of: selectedTab) ?? 0
        slideDirection = (index >= current) ? .forward : .backward
        withAnimation(.spring(response: 0.35, dampingFraction: 0.78)) {
            selectedTab = tabs[index]
        }
    }
    
    public func selectNextTab() {
        let tabs = visibleTabs
        guard let current = tabs.firstIndex(of: selectedTab), current < tabs.count - 1 else { return }
        slideDirection = .forward
        withAnimation(.spring(response: 0.35, dampingFraction: 0.78)) {
            selectedTab = tabs[current + 1]
        }
    }
    
    public func selectPreviousTab() {
        let tabs = visibleTabs
        guard let current = tabs.firstIndex(of: selectedTab), current > 0 else { return }
        slideDirection = .backward
        withAnimation(.spring(response: 0.35, dampingFraction: 0.78)) {
            selectedTab = tabs[current - 1]
        }
    }
    
    public func triggerHUD(_ payload: HUDPayload, duration: TimeInterval = 1.4, passive: Bool = false,
                           throughQuiet: Bool = false) {
        // Only show HUD if not already fully expanded
        guard !isExpanded else { return }
        
        // Active profile (Meeting, Presentation...) may hold back messages and passive notifications.
        // Incoming calls and feedback for the user's own actions are never held back.
        let kind: HUDKind = payload.type == .whatsapp ? .message : (passive ? .passive : .feedback)
        if ProfileService.shared.suppresses(kind, throughQuiet: throughQuiet) { return }
        
        // Protect Incoming Call: incoming calls are high-priority and shouldn't be interrupted by chat messages or volume
        if let active = activeHUD, active.type == .incomingCall && payload.type != .incomingCall {
            return
        }
        
        hudDismissTimer?.cancel()
        self.isReplyingWhatsApp = false
        withAnimation(.spring(response: 0.38, dampingFraction: 0.72)) {
            activeHUD = payload
        }
        
        hudDismissTimer = Just(())
            .delay(for: .seconds(duration), scheduler: RunLoop.main)
            .sink { [weak self] _ in
                withAnimation(.spring(response: 0.35, dampingFraction: 0.78)) {
                    self?.activeHUD = nil
                    self?.isReplyingWhatsApp = false
                }
            }
    }
    
    public func enterWhatsAppReplyMode() {
        hudDismissTimer?.cancel()
        withAnimation(.spring(response: 0.35, dampingFraction: 0.78)) {
            self.isReplyingWhatsApp = true
        }
    }
    
    public func dismissHUD() {
        hudDismissTimer?.cancel()
        withAnimation(.spring(response: 0.35, dampingFraction: 0.78)) {
            self.activeHUD = nil
            self.isReplyingWhatsApp = false
        }
    }
    
    // MARK: - Active Ongoing Call (Compact Notch Live Activity)
    
    public func startActiveCall(caller: String, source: String = "from iPhone", isVideo: Bool = false, avatarImagePath: String? = nil) {
        withAnimation(.spring(response: 0.35, dampingFraction: 0.78)) {
            self.activeHUD = nil
            self.activeCall = ActiveCallState(
                callerName: caller,
                callSource: source,
                startDate: Date(),
                isVideo: isVideo,
                isMuted: false,
                avatarImagePath: avatarImagePath
            )
        }
    }
    
    public func endActiveCall() {
        withAnimation(.spring(response: 0.35, dampingFraction: 0.78)) {
            self.activeCall = nil
        }
    }
    
    public func toggleCallMute() {
        guard var call = activeCall else { return }
        call.isMuted.toggle()
        withAnimation(.easeInOut(duration: 0.2)) {
            self.activeCall = call
        }
    }
}
