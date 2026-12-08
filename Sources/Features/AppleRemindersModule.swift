import Cocoa
import Combine
import EventKit

final class AppleRemindersModule: FeatureModule, ObservableObject {
    static let id = "apple-reminders"

    @Published private(set) var items: [AppleReminderItem] = []
    @Published private(set) var taskDay: TaskDay?
    @Published private(set) var lists: [EKCalendar] = []
    @Published private(set) var hasAccess = false
    @Published private(set) var requestingAccess = false
    @Published private(set) var loading = false
    @Published private(set) var readFailed = false

    private var store: EKEventStore?
    private var observation: AnyCancellable?
    private var fetchRequests: [Any] = []
    private var fetchID: UUID?
    enum Page: Hashable { case notes, tasks }
    private var pages: Set<Page> = []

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
        pages.removeAll()
        updateObservation()
        store = nil
        hasAccess = false
        requestingAccess = false
    }

    func setVisible(_ visible: Bool, page: Page = .notes) {
        let previous = pages
        if visible && store != nil { pages.insert(page) } else { pages.remove(page) }
        guard previous != pages else { return }
        if !pages.isEmpty && !requestingAccess { hasAccess = Self.hasSystemAccess }
        if !pages.contains(.tasks) { taskDay = nil }
        updateObservation()
    }

    private static var hasSystemAccess: Bool {
        let status = EKEventStore.authorizationStatus(for: .reminder)
        if #available(macOS 14.0, *) { return status == .fullAccess || status == .authorized }
        return status == .authorized
    }

    private func updateObservation() {
        guard !pages.isEmpty, let store = store, hasAccess else {
            observation = nil
            cancelFetch()
            items = []
            taskDay = nil
            lists = []
            loading = false
            readFailed = false
            return
        }
        if observation != nil { refresh(); return }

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
        fetchRequests.forEach { store?.cancelFetchRequest($0) }
        fetchRequests.removeAll()
    }

    func refresh() {
        guard !pages.isEmpty, let store = store else { return }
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
        loading = items.isEmpty && taskDay == nil
        readFailed = false
        let id = UUID()
        fetchID = id
        let includesCompleted = pages.contains(.tasks)
        var pending: [AppleReminderItem]?
        var completed: [AppleReminderItem]? = includesCompleted ? nil : []
        var failed = false

        func fetch(_ predicate: NSPredicate, completion: Bool) {
            let request = store.fetchReminders(matching: predicate) { [weak self] reminders in
                DispatchQueue.main.async {
                    guard let self = self, self.fetchID == id else { return }
                    failed = failed || reminders == nil
                    let rows = (reminders ?? []).compactMap { reminder -> AppleReminderItem? in
                        guard let list = reminder.calendar else { return nil }
                        let due = reminder.dueDateComponents.flatMap { calendar.date(from: $0) }
                        guard !completion || reminder.completionDate != nil else { return nil }
                        return AppleReminderItem(id: reminder.calendarItemIdentifier,
                                                 title: reminder.title ?? "Tanpa judul",
                                                 list: list.title, due: due,
                                                 completedAt: completion ? reminder.completionDate : nil,
                                                 writable: list.allowsContentModifications)
                    }
                    if completion { completed = rows } else { pending = rows }

                    guard let pending = pending, let completed = completed else { return }
                    self.fetchRequests.removeAll()
                    self.fetchID = nil
                    self.loading = false
                    self.readFailed = failed
                    let snapshot = TaskDay(pending + completed, day: day)
                    self.items = snapshot.pending
                    self.taskDay = includesCompleted && !failed ? snapshot : nil
                }
            }
            fetchRequests.append(request)
        }

        fetch(store.predicateForIncompleteReminders(withDueDateStarting: nil, ending: day.end, calendars: nil),
              completion: false)
        if includesCompleted {
            fetch(store.predicateForCompletedReminders(withCompletionDateStarting: day.start, ending: day.end, calendars: nil),
                  completion: true)
        }
    }

    func complete(_ item: AppleReminderItem) throws {
        try setCompleted(true, item: item)
    }

    func setCompleted(_ completed: Bool, item: AppleReminderItem) throws {
        let (store, reminder) = try writableReminder(item)
        guard reminder.isCompleted != completed else { refresh(); return }
        let previousDate = reminder.completionDate
        reminder.isCompleted = completed
        do {
            try store.save(reminder, commit: true)
        } catch {
            reminder.isCompleted = !completed
            reminder.completionDate = previousDate
            throw error
        }
        if completed { items.removeAll { $0.id == item.id } }
        refresh()
    }

    func edit(_ item: AppleReminderItem, title: String, due: Date?) throws {
        let title = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty else { throw WriteError.emptyTitle }
        let (store, reminder) = try writableReminder(item)
        let previousTitle = reminder.title
        let previousDue = reminder.dueDateComponents
        reminder.title = title
        if let due = due {
            if item.due.map({ !Calendar.current.isDate($0, inSameDayAs: due) }) ?? true {
                var date = Self.dateComponents(for: due)
                date.hour = reminder.dueDateComponents?.hour
                date.minute = reminder.dueDateComponents?.minute
                date.second = reminder.dueDateComponents?.second
                date.timeZone = reminder.dueDateComponents?.timeZone
                reminder.dueDateComponents = date
            }
        } else if item.due != nil {
            reminder.dueDateComponents = nil
        }
        do {
            try store.save(reminder, commit: true)
        } catch {
            reminder.title = previousTitle
            reminder.dueDateComponents = previousDue
            throw error
        }
        refresh()
    }

    private func writableReminder(_ item: AppleReminderItem) throws -> (EKEventStore, EKReminder) {
        guard !pages.isEmpty, Self.hasSystemAccess, let store = store,
              let reminder = store.calendarItem(withIdentifier: item.id) as? EKReminder,
              reminder.calendar?.allowsContentModifications == true else { throw WriteError.unavailable }
        return (store, reminder)
    }

    private static func dateComponents(for date: Date) -> DateComponents {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .current
        return calendar.dateComponents([.year, .month, .day], from: date)
    }

    func add(title: String, due: Date, listID: String) throws {
        let title = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty else { throw WriteError.emptyTitle }
        guard !pages.isEmpty, Self.hasSystemAccess, let store = store, let list = store.calendar(withIdentifier: listID),
              list.allowsContentModifications, list.allowedEntityTypes.contains(.reminder) else {
            throw WriteError.unavailable
        }
        let reminder = EKReminder(eventStore: store)
        reminder.calendar = list
        reminder.title = title
        reminder.dueDateComponents = Self.dateComponents(for: due)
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
