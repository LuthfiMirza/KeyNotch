import Cocoa
import Foundation
import Combine

public enum PrayerCalculationMethod: Int, CaseIterable, Identifiable {
    case kemenagRI = 20
    case muisSingapore = 11
    case jakimMalaysia = 17
    case mwl = 3
    case ummAlQura = 4
    case isna = 2
    
    public var id: Int { rawValue }
    
    public var displayName: String {
        switch self {
        case .kemenagRI: return "Kemenag RI (Indonesia)"
        case .muisSingapore: return "MUIS (Singapura)"
        case .jakimMalaysia: return "JAKIM (Malaysia)"
        case .mwl: return "Muslim World League"
        case .ummAlQura: return "Umm Al-Qura (Makkah)"
        case .isna: return "ISNA (North America)"
        }
    }
}

public final class DailyInfoService: ObservableObject {
    public static let shared = DailyInfoService()
    
    public static let presetCities: [String] = [
        "Jakarta", "Bandung", "Surabaya", "Yogyakarta",
        "Semarang", "Medan", "Makassar", "Denpasar",
        "Bekasi", "Tangerang", "Depok", "Bogor", "Kab. Bogor", "Malang", "Palembang"
    ]
    
    // MARK: - User-Customizable Settings
    
    @Published public var showPrayerTimes: Bool {
        didSet {
            UserDefaults.standard.set(showPrayerTimes, forKey: "keynotch_show_prayer_times")
            if showPrayerTimes {
                refreshIfNeeded()
                scheduleNextPrayerAlert()
            } else {
                cancelPrayerAlertTimer()
            }
        }
    }
    
    @Published public var showWeather: Bool {
        didSet {
            UserDefaults.standard.set(showWeather, forKey: "keynotch_show_weather")
            if showWeather { refreshIfNeeded() }
        }
    }
    
    @Published public var showInCompactNotch: Bool {
        didSet {
            UserDefaults.standard.set(showInCompactNotch, forKey: "keynotch_daily_in_compact")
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
    
    @Published public var country: String {
        didSet {
            let trimmed = country.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { return }
            UserDefaults.standard.set(trimmed, forKey: "keynotch_daily_country")
            if oldValue != trimmed {
                cachedCoords = nil
                refresh(force: true)
            }
        }
    }
    
    @Published public var calculationMethodRaw: Int {
        didSet {
            UserDefaults.standard.set(calculationMethodRaw, forKey: "keynotch_prayer_method")
            if oldValue != calculationMethodRaw {
                refresh(force: true)
            }
        }
    }
    
    @Published public var prayerReminderEnabled: Bool {
        didSet {
            UserDefaults.standard.set(prayerReminderEnabled, forKey: "keynotch_prayer_reminder_enabled")
            scheduleNextPrayerAlert()
        }
    }
    
    /// Minutes before prayer time to fire HUD reminder (0 = exact time, 5, 10, 15)
    @Published public var prayerReminderMinutesBefore: Int {
        didSet {
            UserDefaults.standard.set(prayerReminderMinutesBefore, forKey: "keynotch_prayer_reminder_minutes")
            scheduleNextPrayerAlert()
        }
    }
    
    @Published public var prayerReminderSound: Bool {
        didSet {
            UserDefaults.standard.set(prayerReminderSound, forKey: "keynotch_prayer_reminder_sound")
        }
    }
    
    @Published public var useFahrenheit: Bool {
        didSet {
            UserDefaults.standard.set(useFahrenheit, forKey: "keynotch_weather_fahrenheit")
        }
    }
    
    /// Follow the Mac's location instead of the typed city. Off until the user turns it on.
    @Published public var autoLocation: Bool {
        didSet {
            UserDefaults.standard.set(autoLocation, forKey: "keynotch_prayer_auto_location")
            if autoLocation && !oldValue { detectLocation() }
            if !autoLocation { locationStatus = nil }
        }
    }
    
    // MARK: - Live State
    
    @Published public private(set) var locationStatus: String? = nil
    private let locator = LocationRegionService()
    private var lastLocationCheck = Date.distantPast
    
    @Published public private(set) var prayers: [PrayerTimeItem] = []
    @Published public private(set) var nextPrayerName: String? = nil
    @Published public private(set) var nextPrayerTime: String? = nil
    @Published public private(set) var nextPrayerCountdown: String? = nil
    /// Imsak as published by the schedule source (never derived from Subuh); nil = not available.
    /// Deliberately not part of `prayers`.
    @Published public private(set) var imsakTime: String? = nil
    /// Set by the fasting module while it is on: an absolute time such as "Buka 17:58" for the compact notch
    @Published public var fastingBadge: String? = nil
    @Published public private(set) var weather: WeatherSnapshot? = nil
    @Published public private(set) var isRefreshing: Bool = false
    /// Where today's prayer times came from, for the settings card
    @Published public private(set) var prayerSource: String? = nil
    private var regionList: [PrayerRegion] = []
    
    private var lastPrayerCacheKey: String = ""
    private var imsakCacheKey: String = ""
    private var cachedCoords: (city: String, lat: Double, lon: Double)? = nil
    private var alertTimer: Timer?
    private var lastAlertFiredKey: String = ""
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
        self.showInCompactNotch = ud.bool(forKey: "keynotch_daily_in_compact")
        self.city = ud.string(forKey: "keynotch_daily_city") ?? "Jakarta"
        self.country = ud.string(forKey: "keynotch_daily_country") ?? "Indonesia"
        self.calculationMethodRaw = ud.object(forKey: "keynotch_prayer_method") as? Int ?? PrayerCalculationMethod.kemenagRI.rawValue
        self.prayerReminderEnabled = ud.object(forKey: "keynotch_prayer_reminder_enabled") as? Bool ?? true
        self.prayerReminderMinutesBefore = ud.object(forKey: "keynotch_prayer_reminder_minutes") as? Int ?? 5
        self.prayerReminderSound = ud.object(forKey: "keynotch_prayer_reminder_sound") as? Bool ?? true
        self.useFahrenheit = ud.bool(forKey: "keynotch_weather_fahrenheit")
        self.autoLocation = ud.bool(forKey: "keynotch_prayer_auto_location")
        
        loadCachedData()
        recomputeNextPrayer()
        scheduleNextPrayerAlert()
        
        // Zero-CPU idle: refresh lazily only when the notch expands
        IslandState.shared.$isExpanded
            .receive(on: RunLoop.main)
            .sink { [weak self] expanded in
                guard let self = self, expanded else { return }
                self.recomputeNextPrayer()
                self.refreshIfNeeded()
                if Date().timeIntervalSince(self.lastLocationCheck) > 6 * 3600 { self.detectLocation() }
            }
            .store(in: &cancellables)
        
        // A Mac that was asleep may have travelled
        NSWorkspace.shared.notificationCenter.publisher(for: NSWorkspace.didWakeNotification)
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in self?.detectLocation() }
            .store(in: &cancellables)
        
        refreshIfNeeded()
        // Deferred: detecting touches other singletons that may still be starting up
        DispatchQueue.main.async { [weak self] in self?.detectLocation() }
    }
    
    deinit {
        cancelPrayerAlertTimer()
    }
    
    public var headerSummaryText: String? {
        var parts: [String] = []
        if showWeather, let w = weather {
            parts.append(w.compactTempString(useFahrenheit: useFahrenheit))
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
    
    public var compactBadgeText: String? {
        if let fasting = fastingBadge { return fasting }
        guard showInCompactNotch else { return nil }
        if showPrayerTimes, let name = nextPrayerName, let time = nextPrayerTime {
            return "\(name) \(time)"
        }
        if showWeather, let w = weather {
            return w.tempString(useFahrenheit: useFahrenheit)
        }
        return nil
    }
    
    private func currentPrayerCacheKey() -> String {
        "\(todayDateKey())|\(city.lowercased())|\(country.lowercased())|\(calculationMethodRaw)|v2"
    }
    
    public func refreshIfNeeded() {
        let todayKey = currentPrayerCacheKey()
        if showPrayerTimes && (lastPrayerCacheKey != todayKey || imsakCacheKey != todayKey || prayers.isEmpty) {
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
        let todayKey = currentPrayerCacheKey()
        if showPrayerTimes {
            fetchPrayerTimes(cacheKey: todayKey)
        }
        if showWeather {
            fetchWeather()
        }
    }
    
    /// Does nothing unless automatic location is on
    public func detectLocation() {
        guard autoLocation, showPrayerTimes else { return }
        lastLocationCheck = Date()
        locationStatus = "Mencari lokasi…"
        locator.detect { [weak self] result in
            guard let self = self, self.autoLocation else { return }
            switch result {
            case .denied:
                self.locationStatus = "Izin lokasi ditolak. Aktifkan di Pengaturan Sistem > Privasi & Keamanan > Layanan Lokasi."
            case .unavailable:
                self.locationStatus = "Lokasi belum bisa dibaca. Memakai \(self.city)."
            case .found(let names):
                self.useDetected(names)
            }
        }
    }
    
    private func useDetected(_ names: [String]) {
        withRegionList { [weak self] list in
            guard let self = self, self.autoLocation else { return }
            guard let region = names.lazy.compactMap({ PrayerRegions.match($0, in: list) }).first else {
                self.locationStatus = "Wilayah tidak dikenali. Memakai \(self.city)."
                return
            }
            let name = PrayerRegions.displayName(region)
            self.locationStatus = "Terdeteksi: \(name)"
            self.country = "Indonesia"
            guard self.city != name else { return }
            self.city = name
            IslandState.shared.triggerHUD(
                HUDPayload(type: .custom, title: "Jadwal sholat", subtitle: name,
                           iconName: "location.fill", isSuccess: true),
                duration: 3.0, passive: true
            )
        }
    }
    
    public func testPrayerAlertHUD() {
        let name = nextPrayerName ?? "Ashar"
        let time = nextPrayerTime ?? "15:15"
        firePrayerAlert(name: name, time: time, isTest: true)
    }
    
    // MARK: - One-Shot Prayer Alert Timer (Zero Polling CPU)
    
    private func cancelPrayerAlertTimer() {
        alertTimer?.invalidate()
        alertTimer = nil
    }
    
    private func scheduleNextPrayerAlert() {
        cancelPrayerAlertTimer()
        guard showPrayerTimes && prayerReminderEnabled, !prayers.isEmpty else { return }
        
        guard let (item, targetDate) = findNextPrayerDate() else { return }
        let leadSeconds = TimeInterval(max(0, prayerReminderMinutesBefore) * 60)
        let fireDate = targetDate.addingTimeInterval(-leadSeconds)
        let delay = fireDate.timeIntervalSinceNow
        
        guard delay > 1 else { return }
        
        alertTimer = Timer.scheduledTimer(withTimeInterval: delay, repeats: false) { [weak self] _ in
            guard let self = self else { return }
            let key = "\(self.todayDateKey())|\(item.id)|\(self.prayerReminderMinutesBefore)"
            if self.lastAlertFiredKey != key {
                self.lastAlertFiredKey = key
                self.firePrayerAlert(name: item.name, time: item.timeString, isTest: false)
            }
            // Schedule next prayer after a short delay
            DispatchQueue.main.asyncAfter(deadline: .now() + 65) {
                self.recomputeNextPrayer()
                self.scheduleNextPrayerAlert()
            }
        }
    }
    
    private func firePrayerAlert(name: String, time: String, isTest: Bool) {
        if prayerReminderSound {
            NSSound.beep()
        }
        let subtitle: String
        if prayerReminderMinutesBefore > 0 {
            subtitle = "\(prayerReminderMinutesBefore) menit lagi (\(time) · \(city))"
        } else {
            subtitle = "Waktunya sholat \(name) (\(time) · \(city))"
        }
        IslandState.shared.triggerHUD(
            HUDPayload(
                type: .custom,
                title: isTest ? "Test Pengingat \(name)" : "Waktu \(name)",
                subtitle: subtitle,
                iconName: "moon.stars.fill",
                isSuccess: true
            ),
            duration: 4.0,
            passive: !isTest
        )
    }
    
    // MARK: - Jadwal Sholat (Aladhan API)
    
    /// Indonesia with the Kemenag method uses the official schedule (through myQuran), which includes the
    /// safety minutes Aladhan leaves out. Everything else, and any failure, falls back to Aladhan.
    private func fetchPrayerTimes(cacheKey: String) {
        isRefreshing = true
        guard country.caseInsensitiveCompare("Indonesia") == .orderedSame,
              calculationMethodRaw == PrayerCalculationMethod.kemenagRI.rawValue else {
            fetchAladhan(cacheKey: cacheKey, retryLater: false)
            return
        }
        let query = city
        withRegionList { [weak self] list in
            guard let self = self else { return }
            guard let region = PrayerRegions.match(query, in: list),
                  let url = URL(string: "https://api.myquran.com/v2/sholat/jadwal/\(region.id)/\(self.todayDateKey())") else {
                // An empty list means myQuran was unreachable, so try it again next time
                self.fetchAladhan(cacheKey: cacheKey, retryLater: list.isEmpty)
                return
            }
            self.session.dataTask(with: url) { [weak self] data, _, _ in
                DispatchQueue.main.async {
                    guard let self = self else { return }
                    if let timings = data.flatMap(PrayerRegions.timings(fromSchedule:)) {
                        self.apply(timings, cacheKey: cacheKey,
                                   source: "Kemenag · \(PrayerRegions.displayName(region))", retryLater: false)
                    } else {
                        self.fetchAladhan(cacheKey: cacheKey, retryLater: true)
                    }
                }
            }.resume()
        }
    }
    
    /// Regions are downloaded once per run; calls back on the main queue, with an empty list on failure
    private func withRegionList(_ done: @escaping ([PrayerRegion]) -> Void) {
        if !regionList.isEmpty { done(regionList); return }
        guard let url = URL(string: "https://api.myquran.com/v2/sholat/kota/semua") else { done([]); return }
        session.dataTask(with: url) { [weak self] data, _, _ in
            let list = data.map(PrayerRegions.parseList) ?? []
            DispatchQueue.main.async {
                self?.regionList = list
                done(list)
            }
        }.resume()
    }
    
    private func fetchAladhan(cacheKey: String, retryLater: Bool) {
        let encodedCity = city.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? "Jakarta"
        let encodedCountry = country.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? "Indonesia"
        guard let url = URL(string: "https://api.aladhan.com/v1/timingsByCity?city=\(encodedCity)&country=\(encodedCountry)&method=\(calculationMethodRaw)") else {
            isRefreshing = false
            return
        }
        session.dataTask(with: url) { [weak self] data, _, _ in
            let json = data.flatMap { try? JSONSerialization.jsonObject(with: $0) as? [String: Any] }
            let timings = (json?["data"] as? [String: Any])?["timings"] as? [String: Any]
            DispatchQueue.main.async {
                guard let self = self else { return }
                guard let timings = timings else { self.isRefreshing = false; return }
                self.apply(timings, cacheKey: cacheKey, source: "Aladhan (cadangan)", retryLater: retryLater)
            }
        }.resume()
    }
    
    private func apply(_ timings: [String: Any], cacheKey: String, source: String, retryLater: Bool) {
        isRefreshing = false
        // The city or the day may have changed while the request was out
        guard cacheKey == currentPrayerCacheKey() else { return }
        
        let mapping: [(key: String, label: String)] = [
            ("Fajr", "Subuh"),
            ("Dhuhr", "Dzuhur"),
            ("Asr", "Ashar"),
            ("Maghrib", "Maghrib"),
            ("Isha", "Isya")
        ]
        let parsed: [PrayerTimeItem] = mapping.compactMap { entry in
            (timings[entry.key] as? String).map {
                PrayerTimeItem(id: entry.key, name: entry.label, timeString: String($0.prefix(5)))
            }
        }
        guard !parsed.isEmpty else { return }
        
        storeImsak(Self.parseImsak(timings), key: cacheKey)   // before `prayers`, so observers see both
        prayers = parsed
        prayerSource = source
        // Leaving the key empty makes the next expand try the official schedule again
        lastPrayerCacheKey = retryLater ? "" : cacheKey
        savePrayerCache(parsed, key: cacheKey)   // kept even for the fallback, for an offline launch
        UserDefaults.standard.set(retryLater, forKey: "keynotch_prayer_retry")
        UserDefaults.standard.set(source, forKey: "keynotch_prayer_source")
        recomputeNextPrayer()
        scheduleNextPrayerAlert()
    }
    
    static func parseImsak(_ timings: [String: Any]) -> String? {
        guard let raw = timings["Imsak"] as? String else { return nil }
        let clean = String(raw.prefix(5))
        let parts = clean.split(separator: ":").compactMap { Int($0) }
        guard parts.count == 2, (0...23).contains(parts[0]), (0...59).contains(parts[1]) else { return nil }
        return clean
    }
    
    private func storeImsak(_ time: String?, key: String) {
        imsakTime = time
        imsakCacheKey = key
        UserDefaults.standard.set(["key": key, "time": time ?? ""], forKey: "keynotch_imsak_cache_v1")
    }
    
    private func findNextPrayerDate() -> (PrayerTimeItem, Date)? {
        guard !prayers.isEmpty else { return nil }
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
                return (item, prayerDate)
            }
        }
        
        if let first = prayers.first,
           let tomorrow = cal.date(byAdding: .day, value: 1, to: now) {
            let parts = first.timeString.split(separator: ":").compactMap { Int($0) }
            if parts.count == 2 {
                var tc = cal.dateComponents([.year, .month, .day], from: tomorrow)
                tc.hour = parts[0]
                tc.minute = parts[1]
                tc.second = 0
                if let target = cal.date(from: tc) {
                    return (first, target)
                }
            }
        }
        return nil
    }
    
    public func recomputeNextPrayer() {
        guard let (item, targetDate) = findNextPrayerDate() else {
            nextPrayerName = nil
            nextPrayerTime = nil
            nextPrayerCountdown = nil
            return
        }
        nextPrayerName = item.name
        nextPrayerTime = item.timeString
        nextPrayerCountdown = formatCountdown(targetDate.timeIntervalSinceNow)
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
        
        let encoded = PrayerRegions.placeName(targetCity).addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? "Jakarta"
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
        guard let url = URL(string: "https://api.open-meteo.com/v1/forecast?latitude=\(lat)&longitude=\(lon)&current=temperature_2m,weather_code&daily=temperature_2m_max,temperature_2m_min&timezone=auto") else { return }
        
        session.dataTask(with: url) { [weak self] data, _, _ in
            guard let self = self,
                  let data = data,
                  let snap = WeatherSnapshot.forecast(data, fetchedAt: Date()) else { return }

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
           key == currentPrayerCacheKey() {
            self.prayers = saved
            // A saved fallback is shown, but the official schedule is still tried again
            self.lastPrayerCacheKey = ud.bool(forKey: "keynotch_prayer_retry") ? "" : key
            self.prayerSource = ud.string(forKey: "keynotch_prayer_source")
        }
        
        if let saved = ud.dictionary(forKey: "keynotch_imsak_cache_v1") as? [String: String],
           saved["key"] == currentPrayerCacheKey() {
            self.imsakCacheKey = currentPrayerCacheKey()
            self.imsakTime = saved["time"].flatMap { $0.isEmpty ? nil : $0 }
        }
        
        if let wData = ud.data(forKey: "keynotch_weather_cache_v1"),
           let savedWeather = try? JSONDecoder().decode(WeatherSnapshot.self, from: wData) {
            self.weather = savedWeather
        }
    }
}
