import Foundation

/// A regency or city in the Kemenag schedule served by myQuran, e.g. id 1225, "KOTA DEPOK".
struct PrayerRegion: Equatable {
    let id: String
    let name: String
}

/// Pure parsing and matching for the Indonesian schedule; the network calls live in DailyInfoService.
enum PrayerRegions {
    private enum Kind { case city, regency }

    static func parseList(_ data: Data) -> [PrayerRegion] {
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let items = json["data"] as? [[String: Any]] else { return [] }
        return items.compactMap { item in
            guard let id = item["id"] as? String, let name = item["lokasi"] as? String else { return nil }
            return PrayerRegion(id: id, name: name)
        }
    }

    /// Splits "Kab. Bogor", "Bogor Regency" or "KOTA DEPOK" into the kind and the bare name
    private static func parts(_ text: String) -> (kind: Kind?, name: String) {
        var words = text.lowercased().replacingOccurrences(of: ".", with: " ")
            .split(separator: " ").map(String.init)
        var kind: Kind?
        if words.first == "kota" { kind = .city; words.removeFirst() }
        else if words.first == "kab" || words.first == "kabupaten" { kind = .regency; words.removeFirst() }
        if words.last == "city" { kind = kind ?? .city; words.removeLast() }
        else if words.last == "regency" { kind = .regency; words.removeLast() }
        // Jakarta has one schedule for all of its administrative cities
        if words.contains("jakarta") { return (nil, "jakarta") }
        return (kind, words.joined())
    }

    /// The region named by `query`, or nil. Without a kind the city wins over the regency of the same name.
    static func match(_ query: String, in list: [PrayerRegion]) -> PrayerRegion? {
        let wanted = parts(query)
        guard !wanted.name.isEmpty else { return nil }
        let same = list.filter { parts($0.name).name == wanted.name }
        if let kind = wanted.kind { return same.first { parts($0.name).kind == kind } }
        return same.first { parts($0.name).kind == .city } ?? same.first
    }

    /// "Kab. Bogor" or "Kota Depok" without the kind, for services that only know place names
    static func placeName(_ text: String) -> String {
        for prefix in ["kota ", "kabupaten ", "kab. ", "kab "] where text.lowercased().hasPrefix(prefix) {
            return String(text.dropFirst(prefix.count)).trimmingCharacters(in: .whitespaces)
        }
        return text
    }

    /// "KAB. BOGOR" reads as "Kab. Bogor"
    static func displayName(_ region: PrayerRegion) -> String { region.name.capitalized }

    /// The day's times under the same keys the Aladhan response uses; nil unless all five prayers are valid.
    static func timings(fromSchedule data: Data) -> [String: String]? {
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let body = json["data"] as? [String: Any],
              let day = body["jadwal"] as? [String: Any] else { return nil }
        var result: [String: String] = [:]
        for (source, key) in [("subuh", "Fajr"), ("dzuhur", "Dhuhr"), ("ashar", "Asr"),
                              ("maghrib", "Maghrib"), ("isya", "Isha"), ("imsak", "Imsak")] {
            if let time = day[source] as? String, isTime(time) { result[key] = time }
            else if key != "Imsak" { return nil }
        }
        return result
    }

    private static func isTime(_ text: String) -> Bool {
        let fields = text.split(separator: ":").compactMap { Int($0) }
        return text.count == 5 && fields.count == 2 && (0...23).contains(fields[0]) && (0...59).contains(fields[1])
    }
}
