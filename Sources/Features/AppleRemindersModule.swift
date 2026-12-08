import Cocoa
import Combine
import EventKit

struct AppleReminderItem: Identifiable {
    let id: String
    let title: String
    let list: String
    let due: Date
    let overdue: Bool
    let writable: Bool
}

final class AppleRemindersModule: FeatureModule, ObservableObject {
    static let id = "apple-reminders"

    @Published private(set) var items: [AppleReminderItem] = []
    @Published private(set) var lists: [EKCalendar] = []
    @Published private(set) var hasAccess = false
    @Published private(set) var requestingAccess = false
    @Published private(set) var loading = false
    @Published private(set) var readFailed = false

    private var store: EKEventStore?
    private var observation: AnyCancellable?
    private var fetchRequest: Any?
    private var fetchID: UUID?
    private var visible = false

    func start() {
        guard store == nil else { return }
        let store = EKEventStore()
        self.store = store
        guard EKEventStore.authorizationStatus(for: .reminder) == .notDetermined else {
            hasAccess = Self.hasSystemAccess
            return
        }
        requestingAccess = true
        let completed: (Bool, Error?) -> Void = { [weak self, weak store] granted, _ in
            DispatchQueue.main.async {
                guard let self = self, let store = store, self.store === store else { return }
                self.requestingAccess = false
                self.hasAccess = granted
                self.updateObservation()
            }
        }
        if #available(macOS 14.0, *) {
            store.requestFullAccessToReminders(completion: completed)
        } else {
            store.requestAccess(to: .reminder, completion: completed)
        }
    }

    func stop() {
        setVisible(false)
        store = nil
        hasAccess = false
        requestingAccess = false
    }

    func setVisible(_ visible: Bool) {
        self.visible = visible && store != nil
        if self.visible && !requestingAccess { hasAccess = Self.hasSystemAccess }
        updateObservation()
    }

    private static var hasSystemAccess: Bool {
        let status = EKEventStore.authorizationStatus(for: .reminder)
        if #available(macOS 14.0, *) { return status == .fullAccess || status == .authorized }
        return status == .authorized
    }

    private func updateObservation() {
        guard visible, let store = store, hasAccess else {
            observation = nil
            cancelFetch()
            items = []
            lists = []
            loading = false
            readFailed = false
            return
        }
        guard observation == nil else { return }

        let center = NotificationCenter.default
        observation = Publishers.Merge4(
            center.publisher(for: .EKEventStoreChanged, object: store),
            center.publisher(for: .NSCalendarDayChanged),
            center.publisher(for: .NSSystemTimeZoneDidChange),
            NSWorkspace.shared.notificationCenter.publisher(for: NSWorkspace.didWakeNotification)
        )
        .receive(on: DispatchQueue.main)
        .sink { [weak self] _ in self?.refresh() }
        refresh()
    }

    private func cancelFetch() {
        fetchID = nil
        if let fetchRequest = fetchRequest { store?.cancelFetchRequest(fetchRequest) }
        fetchRequest = nil
    }

    func refresh() {
        guard visible, let store = store else { return }
        guard Self.hasSystemAccess else {
            hasAccess = false
            updateObservation()
            return
        }
        let calendar = Calendar.current
        guard let day = calendar.dateInterval(of: .day, for: Date()) else { return }
        lists = store.calendars(for: .reminder).filter(\.allowsContentModifications).sorted {
            $0.title.localizedStandardCompare($1.title) == .orderedAscending
        }
        cancelFetch()
        if items.isEmpty { loading = true }
        readFailed = false
        let id = UUID()
        fetchID = id
        let predicate = store.predicateForIncompleteReminders(withDueDateStarting: nil, ending: day.end, calendars: nil)
        fetchRequest = store.fetchReminders(matching: predicate) { [weak self, weak store] reminders in
            DispatchQueue.main.async {
                guard let self = self, let store = store, self.store === store, self.fetchID == id else { return }
                self.fetchRequest = nil
                self.fetchID = nil
                self.loading = false
                self.readFailed = reminders == nil
                self.items = (reminders ?? []).compactMap { reminder -> AppleReminderItem? in
                    guard let components = reminder.dueDateComponents,
                          let due = calendar.date(from: components), due < day.end else { return nil }
                    return AppleReminderItem(id: reminder.calendarItemIdentifier,
                                             title: reminder.title ?? "Tanpa judul",
                                             list: reminder.calendar.title, due: due, overdue: due < day.start,
                                             writable: reminder.calendar.allowsContentModifications)
                }.sorted { ($0.due, $0.id) < ($1.due, $1.id) }
            }
        }
    }

    func complete(_ item: AppleReminderItem) throws {
        guard visible, Self.hasSystemAccess, let store = store,
              let reminder = store.calendarItem(withIdentifier: item.id) as? EKReminder,
              reminder.calendar.allowsContentModifications else {
            throw WriteError.unavailable
        }
        reminder.isCompleted = true
        try store.save(reminder, commit: true)
        items.removeAll { $0.id == item.id }
        refresh()
    }

    func add(title: String, due: Date, listID: String) throws {
        let title = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty else { throw WriteError.emptyTitle }
        guard visible, Self.hasSystemAccess, let store = store, let list = store.calendar(withIdentifier: listID),
              list.allowsContentModifications, list.allowedEntityTypes.contains(.reminder) else {
            throw WriteError.unavailable
        }
        let reminder = EKReminder(eventStore: store)
        reminder.calendar = list
        reminder.title = title
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .current
        reminder.dueDateComponents = calendar.dateComponents([.year, .month, .day], from: due)
        try store.save(reminder, commit: true)
        refresh()
    }

    private enum WriteError: LocalizedError {
        case emptyTitle, unavailable

        var errorDescription: String? {
            switch self {
            case .emptyTitle: return "Isi judul pengingat."
            case .unavailable: return "Pengingat atau daftar tujuan tidak tersedia untuk ditulis."
            }
        }
    }
}
