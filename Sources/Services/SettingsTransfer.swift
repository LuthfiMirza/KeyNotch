import Foundation

/// Export/import of a small, explicit allow-list of preferences (schema v1).
/// Everything not listed here is never exported and is ignored on import: city, custom ports,
/// integrations and opt-ins, hook/login state, caches, history, paths, clipboard, shelf, notes.
public enum SettingsTransfer {
    public enum Rule {
        case bool
        case ints([Int])
        case strings([String])
    }
    
    public struct Entry {
        public let key: String
        public let title: String
        public let rule: Rule
    }
    
    public static let version = 1
    public static let maxBytes = 16 * 1024
    private static let versionKey = "keynotch_settings_version"
    
    /// `tabs` are the tab ids this build knows, used to validate the default tab.
    public static func entries(tabs: [String]) -> [Entry] {
        [
            Entry(key: "autoHideOnFullScreen", title: "Sembunyikan saat layar penuh", rule: .bool),
            Entry(key: "isHoverPeekMode", title: "Hover peek", rule: .bool),
            Entry(key: "keynotch_show_ai_pets_compact", title: "AI dan pet di notch compact", rule: .bool),
            Entry(key: "keynotch_lyrics_all_players", title: "Lirik dari semua pemutar", rule: .bool),
            Entry(key: "keynotch_show_lyrics_compact", title: "Lirik di notch", rule: .bool),
            Entry(key: "keynotch_show_timer_compact", title: "Timer di notch compact", rule: .bool),
            Entry(key: "keynotch_char_walk_mascot", title: "Kepala saat jalan", rule: .bool),
            Entry(key: "keynotch_bt_connect_hud", title: "HUD koneksi Bluetooth", rule: .bool),
            Entry(key: "keynotch_ocr_accurate_mode", title: "OCR mode akurat", rule: .bool),
            Entry(key: "keynotch_weather_fahrenheit", title: "Cuaca dalam Fahrenheit", rule: .bool),
            Entry(key: "keynotch_prayer_auto_location", title: "Jadwal sholat ikuti lokasi", rule: .bool),
            Entry(key: "keynotch_expanded_width", title: "Lebar notch terbuka", rule: .ints([520, 540, 600])),
            Entry(key: "keynotch_pomodoro_default_mins", title: "Durasi pomodoro", rule: .ints([15, 20, 25, 30, 45, 50])),
            Entry(key: "keynotch_terminal_min_duration", title: "Durasi minimum notifikasi terminal", rule: .ints([5, 10, 15, 30, 60])),
            Entry(key: "keynotch_default_tab", title: "Tab awal", rule: .strings(["last"] + tabs)),
            Entry(key: "keynotch_pomodoro_sound", title: "Suara timer selesai", rule: .bool)
        ]
    }
    
    /// Strict: a Boolean is only a real Boolean, never 0/1; numbers must be whole and from the allowed set.
    static func isValid(_ value: Any, _ rule: Rule) -> Bool {
        switch rule {
        case .bool:
            guard let n = value as? NSNumber else { return false }
            return CFGetTypeID(n) == CFBooleanGetTypeID()
        case .ints(let allowed):
            guard let n = value as? NSNumber, CFGetTypeID(n) != CFBooleanGetTypeID(),
                  n.doubleValue == n.doubleValue.rounded() else { return false }
            return allowed.contains(n.intValue)
        case .strings(let allowed):
            guard let s = value as? String else { return false }
            return allowed.contains(s)
        }
    }
    
    /// Only allow-listed keys are read, and only values that are valid are written out.
    public static func export(entries: [Entry], read: (String) -> Any?) -> Data {
        var settings: [String: Any] = [:]
        for entry in entries {
            if let value = read(entry.key), isValid(value, entry.rule) { settings[entry.key] = value }
        }
        let root: [String: Any] = [versionKey: version, "settings": settings]
        return (try? JSONSerialization.data(withJSONObject: root, options: [.prettyPrinted, .sortedKeys])) ?? Data()
    }
    
    public enum ImportError: Error, Equatable {
        case tooLarge, notJSON, wrongVersion
        case invalidValue(String)   // a known key holds a value this version rejects
    }
    
    public struct Change: Equatable {
        public let key: String
        public let title: String
        public let current: String
        public let incoming: String
    }
    
    public struct Plan {
        public let changes: [Change]
        public let values: [String: Any]
        public let ignoredCount: Int
    }
    
    static func describe(_ value: Any?) -> String {
        guard let value = value else { return "bawaan" }
        if let n = value as? NSNumber {
            return CFGetTypeID(n) == CFBooleanGetTypeID() ? (n.boolValue ? "nyala" : "mati") : "\(n.intValue)"
        }
        return "\(value)"
    }
    
    /// Nothing is written here. A single invalid known value rejects the whole file.
    public static func plan(_ data: Data, entries: [Entry], current: (String) -> Any?) throws -> Plan {
        guard data.count <= maxBytes else { throw ImportError.tooLarge }
        guard let root = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any],
              let settings = root["settings"] as? [String: Any] else { throw ImportError.notJSON }
        guard (root[versionKey] as? NSNumber)?.intValue == version else { throw ImportError.wrongVersion }
        var changes: [Change] = []
        var values: [String: Any] = [:]
        var known = 0
        for entry in entries {
            guard let incoming = settings[entry.key] else { continue }
            known += 1
            guard isValid(incoming, entry.rule) else { throw ImportError.invalidValue(entry.key) }
            let existing = current(entry.key)
            if describe(existing) != describe(incoming) {
                changes.append(Change(key: entry.key, title: entry.title, current: describe(existing), incoming: describe(incoming)))
                values[entry.key] = incoming
            }
        }
        return Plan(changes: changes, values: values, ignoredCount: settings.count - known)
    }
}
