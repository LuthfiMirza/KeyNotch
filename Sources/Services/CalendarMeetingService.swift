import Foundation
import EventKit
import Combine
import Cocoa

public final class CalendarMeetingService: ObservableObject {
    public static let shared = CalendarMeetingService()
    
    @Published public var upcomingMeetings: [MeetingItem] = []
    @Published public var nextMeeting: MeetingItem? = nil
    @Published public var hasCalendarAccess: Bool = false
    
    @Published private(set) var agendaEvents: [AgendaEvent] = []
    @Published private(set) var calendars: [AgendaCalendar] = []
    @Published private(set) var agendaDate = Date()
    @Published private(set) var hiddenCalendars = Set(UserDefaults.standard.stringArray(forKey: "keynotch_agenda_hidden_calendars") ?? [])
    @Published var showsNextEvent = UserDefaults.standard.bool(forKey: "keynotch_agenda_compact") {
        didSet {
            UserDefaults.standard.set(showsNextEvent, forKey: "keynotch_agenda_compact")
            fetchEvents()
        }
    }

    var nextAgendaEvent: AgendaEvent? {
        guard showsNextEvent else { return nil }
        return AgendaDay.visible(agendaEvents, on: agendaDate, hidden: hiddenCalendars, calendar: .current)
            .first { !$0.allDay && $0.start > agendaDate }
    }

    let agendaChanges = PassthroughSubject<Void, Never>()

    func eventsForWidgets(in interval: DateInterval) -> [AgendaEvent] {
        guard hasCalendarAccess else { return [] }
        let sources = eventStore.calendars(for: .event).filter { !hiddenCalendars.contains($0.calendarIdentifier) }
        guard !sources.isEmpty else { return [] }
        let predicate = eventStore.predicateForEvents(withStart: interval.start, end: interval.end, calendars: sources)
        return eventStore.events(matching: predicate).compactMap { event in
            guard let start = event.startDate, let end = event.endDate, let source = event.calendar else { return nil }
            let id = event.eventIdentifier ?? event.calendarItemIdentifier
            let title = event.title ?? ""
            return AgendaEvent(id: "\(id)-\(start.timeIntervalSinceReferenceDate)", title: title.isEmpty ? "Tanpa judul" : title,
                               start: start, end: end, allDay: event.isAllDay, calendar: Self.describe(source), meeting: nil)
        }
    }

    private var dismissedMeetingIDs: Set<String> = []
    private let eventStore = EKEventStore()
    private var boundaryTimer: Timer?
    private var agendaVisible = false
    private var settingsVisible = false
    private var storeObservation: AnyCancellable?
    private var timeObservations = Set<AnyCancellable>()

    private init() {
        checkAndRequestAccess()
    }

    public func checkAndRequestAccess() {
        let status = EKEventStore.authorizationStatus(for: .event)
        if status == .notDetermined {
            let completed: (Bool, Error?) -> Void = { [weak self] granted, _ in
                DispatchQueue.main.async { self?.updateAccess(granted) }
            }
            if #available(macOS 14.0, *) {
                eventStore.requestFullAccessToEvents(completion: completed)
            } else {
                eventStore.requestAccess(to: .event, completion: completed)
            }
        } else if #available(macOS 14.0, *) {
            updateAccess(status == .fullAccess || status == .authorized)
        } else {
            updateAccess(status == .authorized)
        }
    }

    private func updateAccess(_ granted: Bool) {
        hasCalendarAccess = granted
        if granted && storeObservation == nil {
            let center = NotificationCenter.default
            storeObservation = center.publisher(for: .EKEventStoreChanged, object: eventStore)
                .receive(on: DispatchQueue.main)
                .sink { [weak self] _ in
                    self?.fetchEvents()
                    self?.agendaChanges.send()
                }
            Publishers.Merge3(
                center.publisher(for: .NSSystemTimeZoneDidChange),
                center.publisher(for: .NSSystemClockDidChange),
                NSWorkspace.shared.notificationCenter.publisher(for: NSWorkspace.didWakeNotification)
            )
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.fetchEvents() }
            .store(in: &timeObservations)
        }
        if !granted {
            storeObservation = nil
            timeObservations.removeAll()
        }
        fetchEvents()
        agendaChanges.send()
    }

    func setAgendaVisible(_ visible: Bool) {
        guard agendaVisible != visible else { return }
        agendaVisible = visible
        fetchEvents()
    }

    func setSettingsVisible(_ visible: Bool) {
        settingsVisible = visible
        refreshCalendars()
    }

    func setCalendar(_ id: String, visible: Bool) {
        if visible { hiddenCalendars.remove(id) } else { hiddenCalendars.insert(id) }
        UserDefaults.standard.set(hiddenCalendars.sorted(), forKey: "keynotch_agenda_hidden_calendars")
        agendaChanges.send()
    }

    func addEvent(title: String, start: Date, duration: Int, calendarID: String) throws {
        let title = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty, (1...1440).contains(duration) else { throw WriteError.invalid }
        guard hasCalendarAccess, let target = eventStore.calendar(withIdentifier: calendarID),
              target.allowsContentModifications, target.allowedEntityTypes.contains(.event) else {
            throw WriteError.unavailable
        }
        let event = EKEvent(eventStore: eventStore)
        event.title = title
        event.startDate = Calendar.current.dateInterval(of: .minute, for: start)?.start ?? start
        event.endDate = event.startDate.addingTimeInterval(Double(duration) * 60)
        event.calendar = target
        try eventStore.save(event, span: .thisEvent, commit: true)
        fetchEvents()
    }

    private enum WriteError: LocalizedError {
        case invalid, unavailable

        var errorDescription: String? {
            switch self {
            case .invalid: return "Isi judul dan pilih durasi yang valid."
            case .unavailable: return "Kalender tujuan tidak tersedia atau tidak bisa ditulis."
            }
        }
    }

    private func refreshCalendars() {
        calendars = hasCalendarAccess && (agendaVisible || settingsVisible)
            ? eventStore.calendars(for: .event).map(Self.describe).sorted {
                $0.title.localizedStandardCompare($1.title) == .orderedAscending
            } : []
    }

    private static func describe(_ calendar: EKCalendar) -> AgendaCalendar {
        AgendaCalendar(id: calendar.calendarIdentifier, title: calendar.title,
                       color: calendar.cgColor ?? NSColor.controlAccentColor.cgColor,
                       writable: calendar.allowsContentModifications)
    }

    public func fetchEvents() {
        boundaryTimer?.invalidate()
        boundaryTimer = nil
        let now = Date()
        let calendar = Calendar.current
        refreshCalendars()
        guard hasCalendarAccess, let day = calendar.dateInterval(of: .day, for: now) else {
            clearMeetings()
            agendaEvents = []
            return
        }

        let needsAgenda = agendaVisible || showsNextEvent
        let meetingStart = now.addingTimeInterval(-1800)
        let meetingEnd = calendar.date(byAdding: .hour, value: 24, to: now) ?? now.addingTimeInterval(86400)
        let predicate = eventStore.predicateForEvents(withStart: needsAgenda ? min(day.start, meetingStart) : meetingStart,
                                                       end: meetingEnd, calendars: nil)
        var meetings: [MeetingItem] = []
        var agenda: [AgendaEvent] = []
        for event in eventStore.events(matching: predicate) {
            guard let start = event.startDate, let end = event.endDate else { continue }
            let inMeetingRange = !event.isAllDay && start < meetingEnd && end > meetingStart
            let inAgenda = needsAgenda && start < day.end && end > day.start
            guard inMeetingRange || inAgenda else { continue }
            let title = event.title ?? ""
            let id = event.eventIdentifier ?? "\(event.calendarItemIdentifier)-\(start.timeIntervalSinceReferenceDate)"
            let (url, platform) = extractMeetingURL(from: event)
            let meeting = url.map {
                MeetingItem(id: id, title: title.isEmpty ? "Tanpa judul" : title, startDate: start,
                            endDate: end, meetingURL: $0, platform: platform, isAllDay: event.isAllDay)
            }
            if inMeetingRange, !title.isEmpty, !dismissedMeetingIDs.contains(id), let meeting = meeting {
                meetings.append(meeting)
            }
            if inAgenda, let source = event.calendar {
                agenda.append(AgendaEvent(id: "\(id)-\(start.timeIntervalSinceReferenceDate)",
                                          title: title.isEmpty ? "Tanpa judul" : title, start: start, end: end,
                                          allDay: event.isAllDay, calendar: Self.describe(source), meeting: meeting))
            }
        }
        upcomingMeetings = meetings.sorted { $0.startDate < $1.startDate }
        agendaEvents = agenda
        updateBoundaries(midnight: day.end)
    }

    private func updateBoundaries(midnight: Date) {
        let now = Date()
        agendaDate = now
        nextMeeting = upcomingMeetings.first { $0.endDate > now }
        var boundaries = agendaEvents.flatMap { [$0.start, $0.end] }
        if let meeting = nextMeeting {
            boundaries += [meeting.startDate.addingTimeInterval(-600), meeting.startDate, meeting.endDate]
        }
        let next = boundaries.filter { $0 > now }.min().map { min($0, midnight) } ?? midnight
        let timer = Timer(fire: next, interval: 0, repeats: false) { [weak self] _ in
            if Date() >= midnight { self?.fetchEvents() }
            else { self?.updateBoundaries(midnight: midnight) }
        }
        boundaryTimer?.invalidate()
        boundaryTimer = timer
        RunLoop.main.add(timer, forMode: .common)
    }

    private func extractMeetingURL(from event: EKEvent) -> (URL?, MeetingPlatform) {
        // 1. Direct URL property
        if let directURL = event.url, let platform = detectPlatform(from: directURL.absoluteString) {
            return (directURL, platform)
        }
        
        // 2. Scan notes / description
        let textSources = [event.notes ?? "", event.location ?? ""]
        for text in textSources {
            if let (url, platform) = findMeetingLinkInText(text) {
                return (url, platform)
            }
        }
        
        return (nil, .other)
    }
    
    private func findMeetingLinkInText(_ text: String) -> (URL?, MeetingPlatform)? {
        let patterns: [(regex: String, platform: MeetingPlatform)] = [
            ("https://meet\\.google\\.com/[a-z]{3}-[a-z]{4}-[a-z]{3}", .googleMeet),
            ("https://[a-zA-Z0-9-.]*zoom\\.us/j/[0-9]+[^\\s\"'<>]*", .zoom),
            ("https://teams\\.microsoft\\.com/l/meetup-join/[^\\s\"'<>]*", .teams),
            ("https://[a-zA-Z0-9-.]*webex\\.com/[^\\s\"'<>]*", .webex)
        ]
        
        for (pattern, platform) in patterns {
            if let regex = try? NSRegularExpression(pattern: pattern, options: .caseInsensitive),
               let match = regex.firstMatch(in: text, options: [], range: NSRange(text.startIndex..., in: text)),
               let range = Range(match.range, in: text) {
                let urlString = String(text[range])
                if let url = URL(string: urlString) {
                    return (url, platform)
                }
            }
        }
        return nil
    }
    
    private func detectPlatform(from urlString: String) -> MeetingPlatform? {
        let lower = urlString.lowercased()
        if lower.contains("meet.google.com") { return .googleMeet }
        if lower.contains("zoom.us") { return .zoom }
        if lower.contains("teams.microsoft.com") { return .teams }
        if lower.contains("webex.com") { return .webex }
        return nil
    }
    
    public func clearMeetings() {
        self.upcomingMeetings = []
        self.nextMeeting = nil
    }
    
    public func dismissMeeting(_ meeting: MeetingItem) {
        dismissedMeetingIDs.insert(meeting.id)
        upcomingMeetings.removeAll { $0.id == meeting.id }
        if let midnight = Calendar.current.dateInterval(of: .day, for: Date())?.end {
            updateBoundaries(midnight: midnight)
        }
    }
    
    public func joinMeeting(_ meeting: MeetingItem) {
        if let url = meeting.meetingURL {
            NSWorkspace.shared.open(url)
            
            IslandState.shared.triggerHUD(
                HUDPayload(
                    type: .custom,
                    title: "Opening \(meeting.platform.rawValue)",
                    subtitle: meeting.title,
                    iconName: meeting.platform.iconName,
                    isSuccess: true
                ),
                duration: 2.0
            )
        }
    }
    
    deinit {
        boundaryTimer?.invalidate()
    }
}
