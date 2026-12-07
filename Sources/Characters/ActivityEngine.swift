import Foundation

enum Activity: String, CaseIterable, Identifiable {
    case walk, coffee, typing, call, celebrate, sleep, dance, eat, highFive, holdHands, umbrella, lowBattery

    var id: String { rawValue }

    var title: String {
        switch self {
        case .walk: return "Jalan"
        case .coffee: return "Ngopi"
        case .typing: return "Ngetik"
        case .call: return "Manggil kamu"
        case .celebrate: return "Selebrasi"
        case .sleep: return "Tidur"
        case .dance: return "Joget"
        case .eat: return "Makan bareng"
        case .highFive: return "Tos"
        case .holdHands: return "Gandengan"
        case .umbrella: return "Payungan"
        case .lowBattery: return "Lemas"
        }
    }

    var needsTwo: Bool { self == .highFive || self == .holdHands }
}

struct ActivityInputs: Equatable {
    var agent: AgentActivity
    var celebrating: Bool
    var timerFinishedAt: Date?
    var battery: Int
    var onAC: Bool
    var musicPlaying: Bool
    var rainCode: Int?
}

struct ActivityDecision: Equatable {
    var activity: Activity
    var duration: TimeInterval?
}

enum ActivityEngine {
    static let coffeeWindow: TimeInterval = 5 * 60

    private static let priorities: [Set<Activity>] = [
        [.call], [.celebrate, .highFive], [.lowBattery], [.typing], [.coffee],
        [.dance], [.umbrella], [.eat], [.holdHands], [.sleep],
    ]

    private static func priority(_ activity: Activity) -> Int {
        priorities.firstIndex { $0.contains(activity) } ?? priorities.count
    }

    static func resolve(_ inputs: ActivityInputs, now: Date, calendar: Calendar,
                        disabled: Set<String>, count: Int) -> ActivityDecision? {
        candidates(inputs, now: now, calendar: calendar, disabled: disabled, count: count).first
    }

    private static func candidates(_ inputs: ActivityInputs, now: Date, calendar: Calendar,
                                   disabled: Set<String>, count: Int) -> [ActivityDecision] {
        guard count > 0 else { return [] }
        let hour = calendar.component(.hour, from: now)
        let coffee = inputs.timerFinishedAt.map { (0...coffeeWindow).contains(now.timeIntervalSince($0)) } ?? false
        let rain = inputs.rainCode.map { (51...67).contains($0) || (80...82).contains($0) || (95...99).contains($0) } ?? false
        let celebration: Activity = disabled.contains(Activity.celebrate.rawValue) ? .highFive : .celebrate

        let conditions: [(Activity, TimeInterval?, Bool)] = [
            (.call, nil, inputs.agent == .permission),
            (celebration, 8, inputs.agent == .done || inputs.celebrating),
            (.lowBattery, 15, inputs.battery < 20 && !inputs.onAC),
            (.typing, 20, inputs.agent == .working),
            (.coffee, 30, coffee),
            (.dance, 20, inputs.musicPlaying),
            (.umbrella, 15, rain),
            (.eat, 30, hour == 12),
            (.holdHands, 20, (16..<18).contains(hour)),
            (.sleep, 20, hour >= 22 || hour < 6),
        ]
        return conditions.compactMap { activity, duration, eligible in
            guard eligible, !disabled.contains(activity.rawValue), !activity.needsTwo || count >= 2 else { return nil }
            return ActivityDecision(activity: activity, duration: duration)
        }
    }

    /// The starts and ends of local time windows, including the end of the overnight window.
    static func nextBoundary(after now: Date, calendar: Calendar) -> Date? {
        [6, 12, 13, 16, 18, 22].compactMap { hour in
            calendar.nextDate(after: now, matching: DateComponents(hour: hour, minute: 0, second: 0),
                              matchingPolicy: .nextTime)
        }.min()
    }

    struct Scene: Equatable {
        let activity: Activity
        let expiresAt: Date?
    }

    struct State {
        /// Conditions already played or turned down. A blocked one is not listed, so it can still play later.
        private var handled: Set<Activity> = []
        private var lastShown: [Activity: Date] = [:]
        private var lowBatteryShown = false
        private(set) var scene: Scene?

        mutating func dismiss() { scene = nil }

        @discardableResult
        mutating func update(_ inputs: ActivityInputs, now: Date, calendar: Calendar,
                             disabled: Set<String>, count: Int, visible: Bool = true, manual: Bool = false) -> Scene? {
            let ordered = ActivityEngine.candidates(inputs, now: now, calendar: calendar, disabled: disabled, count: count)
            let current = Set(ordered.map { Self.episode($0.activity) })
            if inputs.onAC { lowBatteryShown = false }

            guard visible else {
                // Keep already handled conditions, while allowing new ones that are still valid at reveal.
                handled.formIntersection(current)
                dismiss()
                return nil
            }

            handled.formIntersection(current)
            if let shown = scene {
                let activity = shown.activity
                if disabled.contains(activity.rawValue) || count == 0 || (activity.needsTwo && count < 2)
                    || (activity == .call && !current.contains(.call))
                    || (activity == .lowBattery && inputs.onAC)
                    || (manual && activity != .call) || (shown.expiresAt.map { $0 <= now } ?? false) {
                    dismiss()
                }
            }

            for decision in ordered {
                let activity = decision.activity
                if let shown = scene, ActivityEngine.priority(activity) >= ActivityEngine.priority(shown.activity) { break }
                guard activity == .call || (!manual && !handled.contains(Self.episode(activity))) else { continue }
                handled.insert(Self.episode(activity))
                guard canPlay(activity, now: now, calendar: calendar) else { continue }
                scene = Scene(activity: activity, expiresAt: decision.duration.map { now.addingTimeInterval($0) })
                lastShown[Self.episode(activity)] = now
                if activity == .lowBattery { lowBatteryShown = true }
                break
            }

            return scene
        }

        private static func episode(_ activity: Activity) -> Activity { activity == .highFive ? .celebrate : activity }

        private func canPlay(_ activity: Activity, now: Date, calendar: Calendar) -> Bool {
            if activity == .lowBattery { return !lowBatteryShown }
            guard let last = lastShown[Self.episode(activity)] else { return true }
            switch activity {
            case .typing, .dance: return now.timeIntervalSince(last) >= 10 * 60
            case .eat, .holdHands, .sleep, .umbrella: return !calendar.isDate(last, inSameDayAs: now)
            default: return true
            }
        }
    }
}
