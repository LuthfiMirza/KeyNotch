import Foundation
import Combine

public struct PrayerTimeItem: Identifiable, Codable, Equatable {
    public let id: String
    public let name: String
    public let timeString: String // "HH:mm"
    
    public init(id: String, name: String, timeString: String) {
        self.id = id
        self.name = name
        self.timeString = timeString
    }
}

public struct WeatherSnapshot: Codable, Equatable {
    public let temperatureC: Double
    public let weatherCode: Int
    public let fetchedAt: Date
    
    public var tempString: String {
        "\(Int(round(temperatureC)))°"
    }
    
    public var iconName: String {
        switch weatherCode {
        case 0: return "sun.max.fill"
        case 1, 2: return "cloud.sun.fill"
        case 3: return "cloud.fill"
        case 45, 48: return "cloud.fog.fill"
        case 51...57: return "cloud.drizzle.fill"
        case 61...67, 80...82: return "cloud.rain.fill"
        case 71...77: return "cloud.snow.fill"
        case 95...99: return "cloud.bolt.rain.fill"
        default: return "cloud.sun.fill"
        }
    }
}

public final class DailyInfoService: ObservableObject {
    public static let shared = DailyInfoService()
    
    public static let presetCities: [String] = [
        "Jakarta", "Bandung", "Surabaya", "Yogyakarta",
        "Semarang", "Medan", "Makassar", "Denpasar", "Bekasi", "Tangerang"
    ]
    
    @Published public var showPrayerTimes: Bool {
        didSet {
            UserDefaults.standard.set(showPrayerTimes, forKey: "keynotch_show_prayer_times")
            if showPrayerTimes { refreshIfNeeded() }
        }
    }
    
    @Published public var showWeather: Bool {
        didSet {
            UserDefaults.standard.set(showWeather, forKey: "keynotch_show_weather")
            if showWeather { refreshIfNeeded() }
        }
    }
    
    @Published public var city: String {
        didSet {
            let trimmed = city.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { return }
            UserDefaults.standard.set(trimmed, forKey: "keynotch_daily_city")
            if oldValue != trimmed {
                cachedCoords = nil
                refresh(force: true)
            }
        }
    }
    
    @Published public private(set) var prayers: [PrayerTimeItem] = []
    @Published public private(set) var nextPrayerName: String? = nil
    @Published public private(set) var nextPrayerTime: String? = nil
    @Published public private(set) var nextPrayerCountdown: String? = nil
    @Published public private(set) var weather: WeatherSnapshot? = nil
    @Published public private(set) var isRefreshing: Bool = false
    
    private var lastPrayerCacheKey: String = ""
    private var cachedCoords: (city: String, lat: Double, lon: Double)? = nil
    private var cancellables = Set<AnyCancellable>()
    
    private let session: URLSession = {
        let cfg = URLSessionConfiguration.ephemeral
        cfg.timeoutIntervalForRequest = 12
        return URLSession(configuration: cfg)
    }()
    
    private init() {
        let ud = UserDefaults.standard
        self.showPrayerTimes = ud.object(forKey: "keynotch_show_prayer_times") as? Bool ?? true
        self.showWeather = ud.object(forKey: "keynotch_show_weather") as? Bool ?? true
        self.city = ud.string(forKey: "keynotch_daily_city") ?? "Jakarta"
        
        loadCachedData()
        recomputeNextPrayer()
        
        // Zero-CPU idle: refresh lazily only when the notch expands
        IslandState.shared.$isExpanded
            .receive(on: RunLoop.main)
            .sink { [weak self] expanded in
                guard let self = self, expanded else { return }
                self.recomputeNextPrayer()
                self.refreshIfNeeded()
            }
            .store(in: &cancellables)
        
        // Initial fetch once at launch
        refreshIfNeeded()
    }
    
    public var headerSummaryText: String? {
        var parts: [String] = []
        if showWeather, let w = weather {
            parts.append(w.tempString)
        }
        if showPrayerTimes, let name = nextPrayerName, let time = nextPrayerTime {
            if let cd = nextPrayerCountdown {
                parts.append("\(name) \(time) (\(cd))")
            } else {
                parts.append("\(name) \(time)")
            }
        }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }
    
    public func refreshIfNeeded() {
        let todayKey = "\(todayDateKey())|\(city.lowercased())"
        if showPrayerTimes && (lastPrayerCacheKey != todayKey || prayers.isEmpty) {
            fetchPrayerTimes(cacheKey: todayKey)
        }
        if showWeather {
            let stale = weather.map { Date().timeIntervalSince($0.fetchedAt) > 3600 } ?? true
            if stale {
                fetchWeather()
            }
        }
    }
    
    public func refresh(force: Bool = false) {
        if force {
            lastPrayerCacheKey = ""
        }
        let todayKey = "\(todayDateKey())|\(city.lowercased())"
        if showPrayerTimes {
            fetchPrayerTimes(cacheKey: todayKey)
        }
        if showWeather {
            fetchWeather()
        }
    }
    
    // MARK: - Jadwal Sholat (Aladhan API · Method 20 Kemenag RI)
    
    private func fetchPrayerTimes(cacheKey: String) {
        let encodedCity = city.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? "Jakarta"
        guard let url = URL(string: "https://api.aladhan.com/v1/timingsByCity?city=\(encodedCity)&country=Indonesia&method=20") else { return }
        
        isRefreshing = true
        session.dataTask(with: url) { [weak self] data, _, _ in
            defer {
                DispatchQueue.main.async { self?.isRefreshing = false }
            }
            guard let self = self,
                  let data = data,
                  let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let dataObj = json["data"] as? [String: Any],
                  let timings = dataObj["timings"] as? [String: Any] else { return }
            
            let mapping: [(key: String, label: String)] = [
                ("Fajr", "Subuh"),
                ("Dhuhr", "Dzuhur"),
                ("Asr", "Ashar"),
                ("Maghrib", "Maghrib"),
                ("Isha", "Isya")
            ]
            
            var parsed: [PrayerTimeItem] = []
            for entry in mapping {
                if let raw = timings[entry.key] as? String {
                    let clean = String(raw.prefix(5)) // "04:32 (WIB)" -> "04:32"
                    parsed.append(PrayerTimeItem(id: entry.key, name: entry.label, timeString: clean))
                }
            }
            
            guard !parsed.isEmpty else { return }
            
            DispatchQueue.main.async {
                self.prayers = parsed
                self.lastPrayerCacheKey = cacheKey
                self.savePrayerCache(parsed, key: cacheKey)
                self.recomputeNextPrayer()
            }
        }.resume()
    }
    
    public func recomputeNextPrayer() {
        guard !prayers.isEmpty else {
            nextPrayerName = nil
            nextPrayerTime = nil
            nextPrayerCountdown = nil
            return
        }
        
        let cal = Calendar.current
        let now = Date()
        let comps = cal.dateComponents([.year, .month, .day], from: now)
        
        for item in prayers {
            let parts = item.timeString.split(separator: ":").compactMap { Int($0) }
            guard parts.count == 2 else { continue }
            var targetComps = comps
            targetComps.hour = parts[0]
            targetComps.minute = parts[1]
            targetComps.second = 0
            
            if let prayerDate = cal.date(from: targetComps), prayerDate > now {
                nextPrayerName = item.name
                nextPrayerTime = item.timeString
                nextPrayerCountdown = formatCountdown(prayerDate.timeIntervalSince(now))
                return
            }
        }
        
        // Past Isya -> next is tomorrow's Subuh
        if let first = prayers.first {
            nextPrayerName = first.name
            nextPrayerTime = first.timeString
            let parts = first.timeString.split(separator: ":").compactMap { Int($0) }
            if parts.count == 2,
               let tomorrow = cal.date(byAdding: .day, value: 1, to: now) {
                var tc = cal.dateComponents([.year, .month, .day], from: tomorrow)
                tc.hour = parts[0]
                tc.minute = parts[1]
                if let target = cal.date(from: tc) {
                    nextPrayerCountdown = formatCountdown(target.timeIntervalSince(now))
                    return
                }
            }
            nextPrayerCountdown = nil
        }
    }
    
    private func formatCountdown(_ interval: TimeInterval) -> String {
        let mins = max(1, Int(interval / 60))
        if mins < 60 { return "\(mins)m" }
        let h = mins / 60
        let m = mins % 60
        return m > 0 ? "\(h)h \(m)m" : "\(h)h"
    }
    
    // MARK: - Mini Cuaca (Open-Meteo Free API, No Key Required)
    
    private func fetchWeather() {
        let targetCity = city
        if let cached = cachedCoords, cached.city.lowercased() == targetCity.lowercased() {
            fetchForecast(lat: cached.lat, lon: cached.lon)
            return
        }
        
        let encoded = targetCity.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? "Jakarta"
        guard let geoURL = URL(string: "https://geocoding-api.open-meteo.com/v1/search?name=\(encoded)&count=1&language=id&format=json") else { return }
        
        session.dataTask(with: geoURL) { [weak self] data, _, _ in
            guard let self = self,
                  let data = data,
                  let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let results = json["results"] as? [[String: Any]],
                  let first = results.first,
                  let lat = first["latitude"] as? Double,
                  let lon = first["longitude"] as? Double else { return }
            
            self.cachedCoords = (targetCity, lat, lon)
            self.fetchForecast(lat: lat, lon: lon)
        }.resume()
    }
    
    private func fetchForecast(lat: Double, lon: Double) {
        guard let url = URL(string: "https://api.open-meteo.com/v1/forecast?latitude=\(lat)&longitude=\(lon)&current=temperature_2m,weather_code&timezone=auto") else { return }
        
        session.dataTask(with: url) { [weak self] data, _, _ in
            guard let self = self,
                  let data = data,
                  let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let current = json["current"] as? [String: Any],
                  let temp = current["temperature_2m"] as? Double else { return }
            let code = current["weather_code"] as? Int ?? 0
            let snap = WeatherSnapshot(temperatureC: temp, weatherCode: code, fetchedAt: Date())
            
            DispatchQueue.main.async {
                self.weather = snap
                if let encoded = try? JSONEncoder().encode(snap) {
                    UserDefaults.standard.set(encoded, forKey: "keynotch_weather_cache_v1")
                }
            }
        }.resume()
    }
    
    // MARK: - Cache Helpers
    
    private func todayDateKey() -> String {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        return f.string(from: Date())
    }
    
    private func savePrayerCache(_ items: [PrayerTimeItem], key: String) {
        if let data = try? JSONEncoder().encode(items) {
            UserDefaults.standard.set(data, forKey: "keynotch_prayers_cache_v1")
            UserDefaults.standard.set(key, forKey: "keynotch_prayers_cache_key")
        }
    }
    
    private func loadCachedData() {
        let ud = UserDefaults.standard
        if let key = ud.string(forKey: "keynotch_prayers_cache_key"),
           let data = ud.data(forKey: "keynotch_prayers_cache_v1"),
           let saved = try? JSONDecoder().decode([PrayerTimeItem].self, from: data),
           key == "\(todayDateKey())|\(city.lowercased())" {
            self.prayers = saved
            self.lastPrayerCacheKey = key
        }
        
        if let wData = ud.data(forKey: "keynotch_weather_cache_v1"),
           let savedWeather = try? JSONDecoder().decode(WeatherSnapshot.self, from: wData) {
            self.weather = savedWeather
        }
    }
}
