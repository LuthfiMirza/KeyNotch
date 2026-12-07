import Foundation

@main
struct ActivityEngineTests {
    static func main() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 7 * 3600)!
        func time(_ hour: Int, _ minute: Int = 0, day: Int = 7) -> Date {
            calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour, minute: minute))!
        }

        let morning = time(10)
        let idle = ActivityInputs(agent: .idle, celebrating: false, timerFinishedAt: nil,
                                  battery: 100, onAC: true, musicPlaying: false, rainCode: nil)
        func expect(_ inputs: ActivityInputs = idle, _ activity: Activity? = nil, _ duration: TimeInterval? = nil,
                    at now: Date = morning, disabled: Set<String> = [], count: Int = 2) {
            let actual = ActivityEngine.resolve(inputs, now: now, calendar: calendar, disabled: disabled, count: count)
            assert(actual == activity.map { ActivityDecision(activity: $0, duration: duration) },
                   "Expected \(String(describing: activity)) at \(now), got \(String(describing: actual))")
        }
        expect()
        var signals = idle
        signals.agent = .permission
        signals.celebrating = true
        signals.battery = 19
        signals.onAC = false
        signals.timerFinishedAt = morning
        signals.musicPlaying = true
        signals.rainCode = 61
        expect(signals, .call)
        expect(signals, .celebrate, 8, disabled: ["call"])
        expect(signals, .highFive, 8, disabled: ["call", "celebrate"])
        expect(signals, .lowBattery, 15, disabled: ["call", "celebrate"], count: 1)
        expect(signals, .lowBattery, 15, disabled: ["call", "celebrate", "highFive"])
        expect(signals, count: 0)

        signals.agent = .working
        signals.celebrating = false
        expect(signals, .lowBattery, 15)
        signals.battery = 20
        expect(signals, .typing, 20)
        expect(signals, .coffee, 30, at: time(10, 5), disabled: ["typing"])
        expect(signals, .dance, 20, at: time(10, 5).addingTimeInterval(1), disabled: ["typing"])
        expect(signals, .dance, 20, at: morning.addingTimeInterval(-1), disabled: ["typing"])
        expect(signals, .umbrella, 15, disabled: ["typing", "coffee", "dance"])
        signals.agent = .done
        expect(signals, .celebrate, 8)
        signals = idle
        signals.battery = 10
        expect(signals)
        for code in [51, 67, 80, 82, 95, 99] {
            signals.rainCode = code
            expect(signals, .umbrella, 15)
        }
        for code in [50, 68, 79, 83, 94, 100] {
            signals.rainCode = code
            expect(signals)
        }

        expect(at: time(11, 59))
        expect(idle, .eat, 30, at: time(12))
        expect(idle, .eat, 30, at: time(12, 59))
        expect(at: time(13))
        expect(at: time(15, 59))
        expect(idle, .holdHands, 20, at: time(16))
        expect(idle, .holdHands, 20, at: time(17, 59))
        expect(at: time(16), count: 1)
        expect(at: time(18))
        expect(at: time(21, 59))
        expect(idle, .sleep, 20, at: time(22))
        expect(idle, .sleep, 20, at: time(23, 59))
        expect(idle, .sleep, 20, at: time(0, day: 8))
        expect(idle, .sleep, 20, at: time(5, 59, day: 8))
        expect(at: time(6, day: 8))
        assert(ActivityEngine.nextBoundary(after: time(11, 59), calendar: calendar) == time(12))
        assert(ActivityEngine.nextBoundary(after: time(23, 59), calendar: calendar) == time(6, day: 8))

        func step(_ state: inout ActivityEngine.State, _ inputs: ActivityInputs, _ now: Date,
                  visible: Bool = true, manual: Bool = false) -> Activity? {
            state.update(inputs, now: now, calendar: calendar, disabled: [], count: 2,
                         visible: visible, manual: manual)?.activity
        }

        var state = ActivityEngine.State()
        var music = idle
        music.musicPlaying = true
        assert(step(&state, music, morning) == .dance)
        assert(step(&state, music, morning.addingTimeInterval(21)) == nil)
        assert(step(&state, music, time(10, 15)) == nil)
        assert(step(&state, idle, time(10, 16)) == nil)
        assert(step(&state, music, time(10, 17)) == .dance)

        state = ActivityEngine.State()
        var work = idle
        work.agent = .working
        assert(step(&state, work, morning) == .typing)
        assert(step(&state, idle, time(10, 1)) == nil)
        assert(step(&state, work, time(10, 9)) == nil)
        assert(step(&state, idle, time(10, 9).addingTimeInterval(59)) == nil)
        assert(step(&state, work, time(10, 10)) == .typing)

        var urgent = work
        urgent.agent = .permission
        assert(step(&state, urgent, time(10, 10).addingTimeInterval(1), manual: true) == .call)
        assert(state.scene?.expiresAt == nil)
        assert(step(&state, urgent, time(10, 10).addingTimeInterval(2), visible: false) == nil)
        assert(step(&state, urgent, time(10, 11)) == .call)
        assert(step(&state, idle, time(10, 12)) == nil)

        state = ActivityEngine.State()
        assert(step(&state, work, morning, visible: false) == nil)
        assert(step(&state, work, morning.addingTimeInterval(1)) == .typing)
        var mixed = work
        mixed.musicPlaying = true
        assert(step(&state, mixed, morning.addingTimeInterval(5)) == .typing)
        assert(step(&state, mixed, morning.addingTimeInterval(21)) == .dance)
        assert(step(&state, mixed, morning.addingTimeInterval(42)) == nil)
        state = ActivityEngine.State()
        assert(step(&state, music, morning, manual: true) == nil)
        assert(step(&state, music, morning.addingTimeInterval(31)) == .dance)

        // Lunch that starts during another scene plays afterwards; a condition that ended does not
        state = ActivityEngine.State()
        assert(step(&state, work, time(11, 59).addingTimeInterval(50)) == .typing)
        assert(step(&state, work, time(12)) == .typing)
        assert(step(&state, work, time(12).addingTimeInterval(11)) == .eat)
        state = ActivityEngine.State()
        assert(step(&state, work, morning) == .typing)
        assert(step(&state, mixed, morning.addingTimeInterval(5)) == .typing)
        assert(step(&state, work, morning.addingTimeInterval(10)) == .typing)
        assert(step(&state, work, morning.addingTimeInterval(21)) == nil)

        state = ActivityEngine.State()
        var battery = idle
        battery.onAC = false
        battery.battery = 19
        assert(step(&state, battery, morning) == .lowBattery)
        battery.battery = 21
        assert(step(&state, battery, time(10, 1)) == nil)
        battery.battery = 18
        assert(step(&state, battery, time(10, 2)) == nil)
        battery.onAC = true
        assert(step(&state, battery, time(10, 3)) == nil)
        battery.onAC = false
        assert(step(&state, battery, time(10, 4)) == .lowBattery)

        state = ActivityEngine.State()
        var rain = idle
        rain.rainCode = 80
        assert(step(&state, rain, morning) == .umbrella)
        assert(step(&state, idle, time(10, 1)) == nil)
        assert(step(&state, rain, time(10, 2)) == nil)
        assert(step(&state, idle, time(10, day: 8)) == nil)
        assert(step(&state, rain, time(10, 1, day: 8)) == .umbrella)

        state = ActivityEngine.State()
        assert(step(&state, idle, time(12)) == .eat)
        assert(step(&state, idle, time(12, 59)) == nil)
        assert(step(&state, idle, time(13)) == nil)
        assert(step(&state, idle, time(12, day: 8)) == .eat)
        assert(step(&state, idle, time(16, day: 8)) == .holdHands)
        assert(step(&state, idle, time(17, day: 8)) == nil)
        assert(step(&state, idle, time(22, day: 8)) == .sleep)
        assert(step(&state, idle, time(0, day: 9)) == nil)
        assert(step(&state, idle, time(6, day: 9)) == nil)
        assert(step(&state, idle, time(22, day: 9)) == .sleep)

        print("ActivityEngine: pemicu, batas jam, prioritas, cooldown, manual, dan visibilitas lulus")
    }
}
