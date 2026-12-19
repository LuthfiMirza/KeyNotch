import Foundation

@main
struct BatteryAlertsTests {
    static func main() {
        var s = BatteryAlertState()
        func eval(_ percent: Int, ac: Bool) -> BatteryAlert? { BatteryAlerts.evaluate(percent: percent, onAC: ac, state: &s) }

        // On battery: nothing above 20, one warning at 20, none again until re-armed
        precondition(eval(50, ac: false) == nil)
        precondition(eval(21, ac: false) == nil)
        precondition(eval(20, ac: false) == .low(20))
        precondition(eval(19, ac: false) == nil, "tidak berulang")
        precondition(eval(15, ac: false) == nil)

        // 10 % is its own warning
        precondition(eval(10, ac: false) == .low(10))
        precondition(eval(9, ac: false) == nil)

        // Plugging in re-arms both; unplugged again low warns again
        precondition(eval(9, ac: true) == nil)
        precondition(eval(20, ac: false) == .low(20), "setelah dicolok, peringatan aktif lagi")

        // Jumping straight past 20 to 9 gives only the 10 % warning, once
        s = BatteryAlertState()
        precondition(eval(40, ac: false) == nil)
        precondition(eval(9, ac: false) == .low(10))
        precondition(eval(8, ac: false) == nil)

        // Launching at 8 % on battery warns once
        s = BatteryAlertState()
        precondition(eval(8, ac: false) == .low(10))
        precondition(eval(8, ac: false) == nil)

        // Full: announced once on AC at 100, silent on battery, re-armed after dropping to 95
        s = BatteryAlertState()
        precondition(eval(99, ac: true) == nil)
        precondition(eval(100, ac: true) == .full)
        precondition(eval(100, ac: true) == nil)
        precondition(eval(97, ac: true) == nil && eval(100, ac: true) == nil, "histeresis: belum cukup turun")
        precondition(eval(94, ac: true) == nil)
        precondition(eval(100, ac: true) == .full)
        s = BatteryAlertState()
        precondition(eval(100, ac: false) == nil, "di baterai tidak ada pengumuman penuh")

        // Duration text
        precondition(BatteryText.duration(minutes: nil) == nil)
        precondition(BatteryText.duration(minutes: -1) == nil, "tidak diketahui")
        precondition(BatteryText.duration(minutes: 0) == "kurang dari 1 mnt")
        precondition(BatteryText.duration(minutes: 45) == "45 mnt")
        precondition(BatteryText.duration(minutes: 60) == "1 j")
        precondition(BatteryText.duration(minutes: 80) == "1 j 20 m")
        precondition(BatteryText.duration(minutes: 600) == "10 j")

        // HUD subtitles
        precondition(BatteryText.chargingSubtitle(watts: nil, minutesToFull: nil) == "Charger connected")
        precondition(BatteryText.chargingSubtitle(watts: 35, minutesToFull: nil) == "Charger 35W")
        precondition(BatteryText.chargingSubtitle(watts: nil, minutesToFull: 80) == "Charger connected · ±1 j 20 m ke penuh")
        precondition(BatteryText.chargingSubtitle(watts: 96, minutesToFull: 45) == "Charger 96W · ±45 mnt ke penuh")
        precondition(BatteryText.chargingSubtitle(watts: 0, minutesToFull: nil) == "Charger connected", "0 W = tidak diketahui")
        precondition(BatteryText.unplugSubtitle(minutesToEmpty: nil) == "Using battery power")
        precondition(BatteryText.unplugSubtitle(minutesToEmpty: 150) == "Memakai baterai · ±2 j 30 m tersisa")
        precondition(BatteryText.lowSubtitle(percent: 20, minutesToEmpty: nil) == "Sisa 20%, colok charger")
        precondition(BatteryText.lowSubtitle(percent: 10, minutesToEmpty: 12) == "Sisa 10% · ±12 mnt, colok charger")

        print("BatteryAlertsTests passed")
    }
}
