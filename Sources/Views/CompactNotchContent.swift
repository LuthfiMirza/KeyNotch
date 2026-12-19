import Combine
import Foundation

struct CompactNotchContent {
    let showsWaiting: Bool
    let showsTimer: Bool
    let showsClaude: Bool
    let characters: [CharacterProfile]
    let agendaEvent: AgendaEvent?
    let lyricLine: String?
    let layout: CompactLayout

    init() {
        let state = IslandState.shared
        let agents = AgentStatusService.shared
        let privacy = PrivacyGuardService.shared
        let market = MarketTickerService.shared
        let showsAI = state.showAIPetsInCompactNotch && !ProfileService.shared.hidesCompactAI
        let transfer = DownloadTransferService.shared.primaryTransfer
        let hasPrivacyIndicator = privacy.isCameraInUse || privacy.isMicInUse
        let canUseLeft = !hasPrivacyIndicator && transfer == nil
        let timerEnabled = PomodoroService.shared.isRunning && state.showTimerInCompactNotch
        let physical = state.hasPhysicalNotch

        showsWaiting = canUseLeft && showsAI && agents.waitingCount > 0
        showsTimer = canUseLeft && !showsWaiting && timerEnabled
        showsClaude = canUseLeft && !showsWaiting && !showsTimer && showsAI
            && (AIUsageService.shared.claude != nil || agents.claude != .sleeping)
        let reservesClaudeSlot = physical
            ? showsAI && (AIUsageService.shared.claude != nil || agents.claude != .sleeping)
            : showsClaude
        characters = state.characterRoster.compactCharacters(enabled: reservesClaudeSlot && state.useCouplePet)

        let showsMarket = market.showTickerInCompactNotch && (physical || market.pinnedItem != nil)
        let calendar = CalendarMeetingService.shared
        let meeting = calendar.nextMeeting?.isImminent == true
        let music = MediaRemoteService.shared.isPlaying
        let nextEvent = calendar.nextAgendaEvent
        agendaEvent = CompactLayout.showsAgenda(hasEvent: nextEvent != nil, meeting: meeting, transfer: transfer != nil,
                                                privacy: hasPrivacyIndicator, music: music) ? nextEvent : nil
        let hasWideRight = hasPrivacyIndicator || transfer != nil || meeting
            || (!music &&
                (showsMarket || NetworkMonitorService.shared.showInCompactNotch || DailyInfoService.shared.compactBadgeText != nil))
        // Only when nothing more urgent owns the notch
        lyricLine = (meeting || transfer != nil || hasPrivacyIndicator) ? nil : LyricsService.shared.compactLine
        layout = CompactLayout(notchWidth: state.notchWidth, hasPhysicalNotch: physical,
                               showsTimer: physical ? timerEnabled : showsTimer,
                               characterCount: characters.count, hasWideRight: hasWideRight,
                               showsAgenda: agendaEvent != nil, showsLyrics: lyricLine != nil)
    }
}

final class CompactNotchWidth: ObservableObject {
    static let shared = CompactNotchWidth()

    @Published private(set) var width = CompactNotchContent().layout.width
    private var observation: AnyCancellable?

    var visibleWidth: CGFloat {
        let state = IslandState.shared
        if state.isHoverPeekMode && !state.isPeeking { return CompactLayout.peekLipWidth }
        return state.hasPhysicalNotch ? state.notchWidth : width
    }

    private init() {
        let state = IslandState.shared
        let privacy = PrivacyGuardService.shared
        let market = MarketTickerService.shared
        let agents = AgentStatusService.shared
        let changes: [AnyPublisher<Void, Never>] = [
            state.$notchWidth.map { _ in () }.eraseToAnyPublisher(),
            state.$hasPhysicalNotch.map { _ in () }.eraseToAnyPublisher(),
            state.$showAIPetsInCompactNotch.map { _ in () }.eraseToAnyPublisher(),
            state.$useCouplePet.map { _ in () }.eraseToAnyPublisher(),
            state.$characterRoster.map { _ in () }.eraseToAnyPublisher(),
            state.$showLyricsInCompactNotch.map { _ in () }.eraseToAnyPublisher(),
            LyricsService.shared.$lyrics.map { $0.isEmpty }.removeDuplicates().map { _ in () }.eraseToAnyPublisher(),
            state.$showTimerInCompactNotch.map { _ in () }.eraseToAnyPublisher(),
            PomodoroService.shared.$isRunning.removeDuplicates().map { _ in () }.eraseToAnyPublisher(),
            privacy.$isCameraInUse.removeDuplicates().map { _ in () }.eraseToAnyPublisher(),
            privacy.$isMicInUse.removeDuplicates().map { _ in () }.eraseToAnyPublisher(),
            DownloadTransferService.shared.$primaryTransfer.map { $0 != nil }.removeDuplicates().map { _ in () }.eraseToAnyPublisher(),
            CalendarMeetingService.shared.objectWillChange.eraseToAnyPublisher(),
            MediaRemoteService.shared.$isPlaying.removeDuplicates().map { _ in () }.eraseToAnyPublisher(),
            market.$showTickerInCompactNotch.map { _ in () }.eraseToAnyPublisher(),
            market.$pinnedTickerId.map { _ in () }.eraseToAnyPublisher(),
            market.$items.map { _ in () }.eraseToAnyPublisher(),
            NetworkMonitorService.shared.$showInCompactNotch.map { _ in () }.eraseToAnyPublisher(),
            DailyInfoService.shared.objectWillChange.eraseToAnyPublisher(),
            ProfileService.shared.objectWillChange.eraseToAnyPublisher(),
            AIUsageService.shared.$claude.map { $0 != nil }.removeDuplicates().map { _ in () }.eraseToAnyPublisher(),
            agents.$claude.removeDuplicates().map { _ in () }.eraseToAnyPublisher(),
            agents.$waitingCount.map { $0 > 0 }.removeDuplicates().map { _ in () }.eraseToAnyPublisher(),
        ]
        observation = Publishers.MergeMany(changes)
            .receive(on: DispatchQueue.main)
            .map { CompactNotchContent().layout.width }
            .removeDuplicates()
            .sink { [weak self] width in
                if let self = self, self.width != width { self.width = width }
            }
    }
}
