import Foundation

/// Connects the allow-list to the live objects so a change takes effect immediately and is saved
/// through the same code paths as the Settings controls.
enum SettingsTransferBridge {
    static var entries: [SettingsTransfer.Entry] { SettingsTransfer.entries(tabs: IslandTab.allCases.map { $0.rawValue }) }
    
    private struct Accessor { let get: () -> Any; let set: (Any) -> Void }
    
    private static func acc(_ get: @escaping () -> Any, _ set: @escaping (Any) -> Void) -> Accessor { Accessor(get: get, set: set) }
    
    private static var accessors: [String: Accessor] {
        let state = IslandState.shared
        return [
            "autoHideOnFullScreen": acc({ state.autoHideOnFullScreen }, { state.autoHideOnFullScreen = ($0 as! NSNumber).boolValue }),
            "isHoverPeekMode": acc({ state.isHoverPeekMode }, { state.isHoverPeekMode = ($0 as! NSNumber).boolValue }),
            "keynotch_show_ai_pets_compact": acc({ state.showAIPetsInCompactNotch }, { state.showAIPetsInCompactNotch = ($0 as! NSNumber).boolValue }),
            "keynotch_lyrics_all_players": acc({ state.lyricsFromAllPlayers }, { state.lyricsFromAllPlayers = ($0 as! NSNumber).boolValue }),
            "keynotch_show_lyrics_compact": acc({ state.showLyricsInCompactNotch }, { state.showLyricsInCompactNotch = ($0 as! NSNumber).boolValue }),
            "keynotch_show_timer_compact": acc({ state.showTimerInCompactNotch }, { state.showTimerInCompactNotch = ($0 as! NSNumber).boolValue }),
            "keynotch_char_walk_mascot": acc({ state.characterWalkMascot }, { state.characterWalkMascot = ($0 as! NSNumber).boolValue }),
            "keynotch_bt_connect_hud": acc({ BluetoothService.shared.showConnectHUD }, { BluetoothService.shared.showConnectHUD = ($0 as! NSNumber).boolValue }),
            "keynotch_ocr_accurate_mode": acc({ FileConverterService.shared.ocrAccurateMode }, { FileConverterService.shared.ocrAccurateMode = ($0 as! NSNumber).boolValue }),
            "keynotch_weather_fahrenheit": acc({ DailyInfoService.shared.useFahrenheit }, { DailyInfoService.shared.useFahrenheit = ($0 as! NSNumber).boolValue }),
            "keynotch_prayer_auto_location": acc({ DailyInfoService.shared.autoLocation }, { DailyInfoService.shared.autoLocation = ($0 as! NSNumber).boolValue }),
            "keynotch_expanded_width": acc({ state.expandedWidthPreset }, { state.expandedWidthPreset = ($0 as! NSNumber).intValue }),
            "keynotch_pomodoro_default_mins": acc({ PomodoroService.shared.defaultPomodoroMinutes }, { PomodoroService.shared.defaultPomodoroMinutes = ($0 as! NSNumber).intValue }),
            "keynotch_terminal_min_duration": acc({ DevToolsService.shared.terminalMinDuration }, { DevToolsService.shared.terminalMinDuration = ($0 as! NSNumber).intValue }),
            "keynotch_default_tab": acc({ state.defaultTabRawValue }, { state.defaultTabRawValue = $0 as! String }),
            "keynotch_pomodoro_sound": acc({ PomodoroService.shared.playSoundOnFinish }, { PomodoroService.shared.playSoundOnFinish = ($0 as! NSNumber).boolValue })
        ]
    }
    
    static func current(_ key: String) -> Any? { accessors[key]?.get() }
    static func exportData() -> Data { SettingsTransfer.export(entries: entries, read: current) }
    static func plan(_ data: Data) throws -> SettingsTransfer.Plan { try SettingsTransfer.plan(data, entries: entries, current: current) }
    
    static func apply(_ plan: SettingsTransfer.Plan) {
        let table = accessors
        for (key, value) in plan.values { table[key]?.set(value) }
    }
}
