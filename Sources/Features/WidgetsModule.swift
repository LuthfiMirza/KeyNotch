import Combine
import Foundation

enum WidgetKind: String, CaseIterable, Identifiable {
    case weather, week, prayer, water, worldClock, moon

    var id: Self { self }

    var title: String {
        switch self {
        case .weather: return "Tanggal dan cuaca"
        case .week: return "Minggu ini"
        case .prayer: return "Sholat berikutnya"
        case .water: return "Air minum"
        case .worldClock: return "Jam dunia"
        case .moon: return "Fase bulan"
        }
    }

    var icon: String {
        switch self {
        case .weather: return "cloud.sun"
        case .week: return "calendar"
        case .prayer: return "moon.stars"
        case .water: return "drop"
        case .worldClock: return "globe"
        case .moon: return "moon"
        }
    }
}

struct WidgetChoices: Equatable {
    var left: WidgetKind
    var right: WidgetKind

    static let initial = WidgetChoices(left: .weather, right: .week)

    init(left: WidgetKind, right: WidgetKind) {
        self.left = left
        self.right = right
    }

    init(stored: [String]?) {
        guard let stored = stored, stored.count == 2,
              let left = WidgetKind(rawValue: stored[0]), let right = WidgetKind(rawValue: stored[1]),
              left != right else {
            self = .initial
            return
        }
        self.init(left: left, right: right)
    }

    func choosing(_ kind: WidgetKind, at side: KeyPath<Self, WidgetKind>) -> Self {
        if side == \.left {
            return Self(left: kind, right: kind == right ? left : right)
        }
        return Self(left: kind == left ? right : left, right: kind)
    }
}

final class WidgetsModule: FeatureModule, ObservableObject {
    static let id = "widgets"
    private static let choicesKey = "keynotch_widget_cards"
    private let defaults: UserDefaults
    private var running = false
    @Published private(set) var choices: WidgetChoices = .initial

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    func start() {
        guard !running else { return }
        running = true
        choices = WidgetChoices(stored: defaults.stringArray(forKey: Self.choicesKey))
    }

    func stop() { running = false }

    func choose(_ kind: WidgetKind, at side: KeyPath<WidgetChoices, WidgetKind>) {
        guard running else { return }
        choices = choices.choosing(kind, at: side)
        defaults.set([choices.left.rawValue, choices.right.rawValue], forKey: Self.choicesKey)
    }
}
