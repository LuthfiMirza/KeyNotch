import Foundation

enum BatteryAlert: Equatable {
    /// Battery crossed 20 or 10 percent while unplugged
    case low(Int)
    /// Reached 100 percent on the charger
    case full
}

/// Which warnings are still armed. A warning fires once, then waits to be re-armed.
struct BatteryAlertState {
    var armed20 = true
    var armed10 = true
    var announcedFull = false
}

/// Pure rules for the battery warnings, kept apart from IOKit so they can be tested.
enum BatteryAlerts {
    static func evaluate(percent: Int, onAC: Bool, state: inout BatteryAlertState) -> BatteryAlert? {
        if onAC {
            // A charger re-arms the low warnings for the next time on battery
            state.armed20 = true
            state.armed10 = true
            if percent <= 95 { state.announcedFull = false }
            if percent >= 100, !state.announcedFull {
                state.announcedFull = true
                return .full
            }
            return nil
        }

        if percent >= 25 { state.armed20 = true }
        if percent >= 15 { state.armed10 = true }
        if percent <= 95 { state.announcedFull = false }

        if percent <= 10, state.armed10 {
            // Jumping straight past 20 must not also give the 20 warning later
            state.armed10 = false
            state.armed20 = false
            return .low(10)
        }
        if percent <= 20, state.armed20 {
            state.armed20 = false
            return .low(20)
        }
        return nil
    }
}

/// Text for the battery HUD. Estimates come from the system and are often unknown right after a change.
enum BatteryText {
    static func duration(minutes: Int?) -> String? {
        guard let minutes, minutes >= 0 else { return nil }
        if minutes == 0 { return "kurang dari 1 mnt" }
        if minutes < 60 { return "\(minutes) mnt" }
        let h = minutes / 60, m = minutes % 60
        return m == 0 ? "\(h) j" : "\(h) j \(m) m"
    }

    /// A zero or missing estimate says nothing useful, so it is left out of a sentence
    private static func estimate(_ minutes: Int?) -> String? {
        guard let minutes, minutes > 0 else { return nil }
        return duration(minutes: minutes)
    }

    static func chargingSubtitle(watts: Int?, minutesToFull: Int?) -> String {
        var text = (watts ?? 0) > 0 ? "Charger \(watts!)W" : "Charger connected"
        if let eta = estimate(minutesToFull) { text += " · ±\(eta) ke penuh" }
        return text
    }

    static func unplugSubtitle(minutesToEmpty: Int?) -> String {
        guard let eta = estimate(minutesToEmpty) else { return "Using battery power" }
        return "Memakai baterai · ±\(eta) tersisa"
    }

    static func lowSubtitle(percent: Int, minutesToEmpty: Int?) -> String {
        guard let eta = estimate(minutesToEmpty) else { return "Sisa \(percent)%, colok charger" }
        return "Sisa \(percent)% · ±\(eta), colok charger"
    }
}
