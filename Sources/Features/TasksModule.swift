final class TasksModule: FeatureModule {
    static let id = "tasks"

    private var running = false
    private weak var reminders: AppleRemindersModule?

    static func isAvailable(_ registry: ModuleRegistry) -> Bool {
        registry.isEnabled(id) && registry.isEnabled(AppleRemindersModule.id)
    }

    func start() { running = true }

    func stop() {
        hide()
        running = false
    }

    func show(using reminders: AppleRemindersModule) {
        guard running else { return }
        self.reminders = reminders
        reminders.setVisible(true, page: .tasks)
    }

    func hide() {
        reminders?.setVisible(false, page: .tasks)
        reminders = nil
    }
}
