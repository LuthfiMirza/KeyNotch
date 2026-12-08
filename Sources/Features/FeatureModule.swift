/// A plug-and-play feature. `start` and `stop` must be idempotent. A stopped module holds no timer,
/// observer, task, hotkey or UI, and a late result that arrives after `stop` must be ignored.
public protocol FeatureModule: AnyObject {
    func start()
    func stop()
}
