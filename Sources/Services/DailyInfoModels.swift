import Foundation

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
    public let highC: Double?
    public let lowC: Double?

    static func forecast(_ data: Data, fetchedAt: Date) -> WeatherSnapshot? {
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let current = json["current"] as? [String: Any],
              let temperature = current["temperature_2m"] as? Double, (-150...150).contains(temperature) else { return nil }
        let daily = json["daily"] as? [String: Any]
        let today = (current["time"] as? String)?.prefix(10)
        let index = (daily?["time"] as? [String])?.firstIndex { $0[...] == today }
        func value(_ key: String) -> Double? {
            guard let index = index, let values = daily?[key] as? [Any], values.indices.contains(index),
                  let value = values[index] as? Double, (-150...150).contains(value) else { return nil }
            return value
        }
        return WeatherSnapshot(temperatureC: temperature, weatherCode: current["weather_code"] as? Int ?? 0,
                               fetchedAt: fetchedAt, highC: value("temperature_2m_max"), lowC: value("temperature_2m_min"))
    }

    static func degrees(_ celsius: Double, useFahrenheit: Bool) -> String {
        let value = useFahrenheit ? celsius * 9 / 5 + 32 : celsius
        return value.formatted(.number.precision(.fractionLength(0))) + "°"
    }

    public func tempString(useFahrenheit: Bool) -> String {
        if useFahrenheit {
            let f = temperatureC * 9.0 / 5.0 + 32.0
            return "\(Int(round(f)))°F"
        }
        return "\(Int(round(temperatureC)))°C"
    }

    public func compactTempString(useFahrenheit: Bool) -> String {
        if useFahrenheit {
            let f = temperatureC * 9.0 / 5.0 + 32.0
            return "\(Int(round(f)))°"
        }
        return "\(Int(round(temperatureC)))°"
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
