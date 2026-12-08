import Foundation

public enum MeetingPlatform: String, Equatable {
    case googleMeet = "Google Meet"
    case zoom = "Zoom"
    case teams = "Microsoft Teams"
    case webex = "Webex"
    case other = "Video Call"

    public var iconName: String {
        switch self {
        case .googleMeet: return "video.fill"
        case .zoom: return "video.bubble.left.fill"
        case .teams: return "person.2.fill"
        case .webex: return "phone.bubble.left.fill"
        case .other: return "video"
        }
    }

    public var shortName: String {
        switch self {
        case .googleMeet: return "Meet"
        case .zoom: return "Zoom"
        case .teams: return "Teams"
        case .webex: return "Webex"
        case .other: return "Call"
        }
    }
}

public struct MeetingItem: Identifiable, Equatable {
    public let id: String
    public let title: String
    public let startDate: Date
    public let endDate: Date
    public let meetingURL: URL?
    public let platform: MeetingPlatform
    public let isAllDay: Bool

    public init(
        id: String = UUID().uuidString,
        title: String,
        startDate: Date,
        endDate: Date,
        meetingURL: URL?,
        platform: MeetingPlatform,
        isAllDay: Bool = false
    ) {
        self.id = id
        self.title = title
        self.startDate = startDate
        self.endDate = endDate
        self.meetingURL = meetingURL
        self.platform = platform
        self.isAllDay = isAllDay
    }

    public var isImminent: Bool {
        let now = Date()
        let timeUntil = startDate.timeIntervalSince(now)
        // Imminent: starts in <= 10 minutes (600s) or currently ongoing
        return (timeUntil <= 600 && timeUntil >= -60) || (now >= startDate && now < endDate)
    }

    public var isOngoing: Bool {
        let now = Date()
        return now >= startDate && now < endDate
    }

    /// Fixed clock times only: the text changes at the start and the end, never every minute.
    public func compactLabel(at now: Date = Date()) -> String {
        now >= startDate && now < endDate ? "s.d. \(AgendaDay.time(endDate))" : AgendaDay.time(startDate)
    }

    public func statusLabel(at now: Date = Date()) -> String {
        now >= startDate && now < endDate ? "Berlangsung" : "Berikutnya"
    }

    public var formattedTimeRange: String {
        "\(AgendaDay.time(startDate))–\(AgendaDay.time(endDate))"
    }
}
