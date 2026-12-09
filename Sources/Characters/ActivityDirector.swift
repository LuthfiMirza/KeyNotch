import Cocoa
import Combine

final class ActivityDirector {
    static let shared = ActivityDirector()

    private static let weatherWindow: TimeInterval = 3 * 60 * 60
    private let panel = ScenePanel.shared
    private var toggle: AnyCancellable?
    private var observations = Set<AnyCancellable>()
    private var visibility: CharacterVisibility?
    private var engine = ActivityEngine.State()
    private var displayed: ActivityEngine.Scene?
    private var manualUntil: Date?
    private var timer: Timer?

    func start() {
        toggle = IslandState.shared.$characterAuto.removeDuplicates()
            .receive(on: DispatchQueue.main)
            .sink { [weak self] enabled in
                if enabled { self?.enable() } else { self?.disable() }
            }
    }

    private func enable() {
        guard visibility == nil else { return }
        let state = IslandState.shared
        visibility = CharacterVisibility { [weak self] in self?.refresh() }

        func changes<P: Publisher>(_ publisher: P) where P.Output: Equatable, P.Failure == Never {
            publisher.removeDuplicates().dropFirst().receive(on: DispatchQueue.main)
                .sink { [weak self] _ in self?.refresh() }
                .store(in: &observations)
        }
        func notice(_ center: NotificationCenter, _ name: Notification.Name) {
            center.publisher(for: name).receive(on: DispatchQueue.main)
                .sink { [weak self] _ in self?.refresh() }
                .store(in: &observations)
        }

        changes(AgentStatusService.shared.$claude)
        changes(AIUsageService.shared.$claudeCelebrating)
        changes(AIUsageService.shared.$codexCelebrating)
        changes(PomodoroService.shared.$lastFinishedAt)
        changes(BatteryService.shared.$batteryPercentage)
        changes(BatteryService.shared.$isConnectedToAC)
        changes(MediaRemoteService.shared.$isPlaying)
        changes(DailyInfoService.shared.$weather)
        changes(DailyInfoService.shared.$showWeather)
        changes(state.$characterDisabledActivities)
        changes(state.$characterRoster.map { $0.scenePerformers.count })
        notice(NSWorkspace.shared.notificationCenter, NSWorkspace.didWakeNotification)
        notice(.default, .NSSystemTimeZoneDidChange)
        notice(.default, .NSCalendarDayChanged)
        refresh()
    }

    private func disable() {
        observations.removeAll()
        visibility = nil
        engine.dismiss()
        if displayed != nil {
            displayed = nil
            panel.hide()
        }
        refresh()
    }

    /// Manual previews return why they could not be shown, or nil when they are on screen
    @discardableResult
    func preview(_ activity: Activity) -> String? {
        let performers = IslandState.shared.characterRoster.scenePerformers
        guard !performers.isEmpty, !activity.needsTwo || performers.count >= 2 else { return "Butuh dua karakter." }
        return preview { self.sceneView(activity, performers: performers, scale: 3) }
    }

    @discardableResult
    func previewEating(_ profile: CharacterProfile) -> String? {
        preview { EatingScene.view(for: profile) }
    }

    private func preview(_ content: () -> NSView) -> String? {
        let state = IslandState.shared
        if visibility != nil && AgentStatusService.shared.claude == .permission
            && !state.characterDisabledActivities.contains(Activity.call.rawValue) {
            refresh()
            return "Claude sedang menunggu izinmu."
        }

        let blocked = panel.show(content()) { [weak self] in self?.obscured() }
        displayed = nil
        engine.dismiss()
        manualUntil = blocked == nil ? Date().addingTimeInterval(30) : nil
        refresh()
        return blocked
    }

    private func sceneView(_ activity: Activity, performers: [CharacterProfile], scale: Int) -> NSView {
        if activity == .eat, performers.count == 1, let profile = performers.first, profile.kind == .hijab {
            let view = EatingScene.view(for: profile)
            view.setFrameSize(NSSize(width: ActivityScene.width * scale, height: ActivityScene.height * scale))
            view.layer?.contentsGravity = .resizeAspect
            return view
        }
        return ActivityScene.view(activity, profiles: performers, scale: scale)
    }

    private func obscured() {
        manualUntil = nil
        displayed = nil
        engine.dismiss()
        refresh()
    }

    private func refresh() {
        let now = Date()
        if let end = manualUntil, end <= now {
            manualUntil = nil
            panel.hide()
        }
        guard let visibility = visibility else { schedule(manualUntil); return }

        let state = IslandState.shared
        let daily = DailyInfoService.shared
        let weather = daily.showWeather ? daily.weather : nil
        let rain: Int? = weather.flatMap { sample in
            (0..<Self.weatherWindow).contains(now.timeIntervalSince(sample.fetchedAt)) ? sample.weatherCode : nil
        }
        let inputs = ActivityInputs(
            agent: AgentStatusService.shared.claude,
            celebrating: AIUsageService.shared.claudeCelebrating || AIUsageService.shared.codexCelebrating,
            timerFinishedAt: PomodoroService.shared.lastFinishedAt,
            battery: BatteryService.shared.batteryPercentage,
            onAC: BatteryService.shared.isConnectedToAC,
            musicPlaying: MediaRemoteService.shared.isPlaying,
            rainCode: rain
        )
        let calendar = Calendar.autoupdatingCurrent
        let performers = state.characterRoster.scenePerformers
        let visible = !visibility.shouldHide && NotchScreen.shared.current != nil
        if !visible, manualUntil != nil {
            manualUntil = nil
            panel.hide()
        }

        let next = engine.update(inputs, now: now, calendar: calendar, disabled: state.characterDisabledActivities,
                                 count: performers.count, visible: visible, manual: manualUntil != nil)
        if next != displayed {
            displayed = nil
            if let next = next {
                manualUntil = nil
                if panel.show(sceneView(next.activity, performers: performers, scale: 2),
                              onObscured: { [weak self] in self?.obscured() }) == nil {
                    displayed = next
                } else {
                    engine.dismiss()
                }
            } else {
                panel.hide()
            }
        }

        guard visible else { schedule(nil); return }
        // The same timer also clears time-limited input conditions, so fresh events can reopen them.
        let coffeeEnd = inputs.timerFinishedAt?.addingTimeInterval(ActivityEngine.coffeeWindow + 0.05)
        let weatherEnd = weather?.fetchedAt.addingTimeInterval(Self.weatherWindow)
        let deadlines = [manualUntil, displayed?.expiresAt, coffeeEnd, weatherEnd,
                         ActivityEngine.nextBoundary(after: now, calendar: calendar)]
        schedule(deadlines.compactMap { $0 }.filter { $0 > now }.min())
    }

    private func schedule(_ date: Date?) {
        if let timer = timer, timer.isValid, timer.fireDate == date { return }
        timer?.invalidate()
        timer = nil
        guard let date = date else { return }
        let timer = Timer(fire: date, interval: 0, repeats: false) { [weak self] _ in self?.refresh() }
        timer.tolerance = min(1, max(0, date.timeIntervalSinceNow * 0.05))
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }
}
