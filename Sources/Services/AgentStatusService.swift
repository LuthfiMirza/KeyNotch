import Foundation
import AppKit
import Combine

/// Watches ~/.keynotch for changes. Event driven: no polling, only a one-shot
/// timer for the moment the current state expires.
public final class AgentStatusService: ObservableObject {
    public static let shared = AgentStatusService()
    
    @Published public private(set) var claude: AgentActivity = .sleeping
    /// Number of sessions waiting for the user, and since when the oldest one has been waiting
    @Published public private(set) var waitingCount = 0
    @Published public private(set) var oldestWaiting: Date?
    
    private let root = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".keynotch")
    private var agentsFolder: URL { root.appendingPathComponent("agents") }
    private var watchers: [DispatchSourceFileSystemObject] = []
    private var expiry: Timer?
    private var lastTurnLength: TimeInterval = 0
    
    private init() {
        try? FileManager.default.createDirectory(at: agentsFolder, withIntermediateDirectories: true,
                                                 attributes: [.posixPermissions: 0o700])
        watch(agentsFolder) { [weak self] in self?.reload(announce: true) }
        watch(root) { AIUsageService.shared.loadClaude() }
        reload(announce: false)
    }
    
    private func watch(_ folder: URL, handler: @escaping () -> Void) {
        let descriptor = open(folder.path, O_EVTONLY)
        guard descriptor >= 0 else { return }
        let source = DispatchSource.makeFileSystemObjectSource(fileDescriptor: descriptor, eventMask: .write, queue: .main)
        source.setEventHandler(handler: handler)
        source.setCancelHandler { close(descriptor) }
        source.resume()
        watchers.append(source)
    }
    
    private func readSessions() -> [AgentSnapshot] {
        let files = (try? FileManager.default.contentsOfDirectory(at: agentsFolder, includingPropertiesForKeys: nil)) ?? []
        let now = Date().timeIntervalSince1970
        return files.filter { $0.pathExtension == "json" }.compactMap { url in
            guard let data = try? Data(contentsOf: url),
                  let json = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any],
                  let state = json["state"] as? String,
                  let at = (json["at"] as? NSNumber)?.doubleValue else { return nil }
            if now - at > 86_400 {
                try? FileManager.default.removeItem(at: url)
                return nil
            }
            return AgentSnapshot(state: state, at: at, started: (json["started"] as? NSNumber)?.doubleValue ?? at)
        }
    }
    
    private func reload(announce: Bool) {
        let sessions = readSessions()
        let now = Date().timeIntervalSince1970
        let (next, until) = AgentAggregator.evaluate(sessions, now: now)
        let queue = AgentAggregator.waiting(sessions, now: now)
        if waitingCount != queue.count { waitingCount = queue.count }
        let oldest = queue.first.map { Date(timeIntervalSince1970: $0.at) }
        if oldestWaiting != oldest { oldestWaiting = oldest }
        
        expiry?.invalidate()
        expiry = nil
        if let until = until {
            expiry = Timer.scheduledTimer(withTimeInterval: max(0.5, until - now + 0.2), repeats: false) { [weak self] _ in
                self?.reload(announce: false)
            }
        }
        if let finished = sessions.filter({ $0.state == "done" }).max(by: { $0.at < $1.at }) {
            lastTurnLength = finished.at - finished.started
        }
        guard next != claude else { return }
        claude = next
        guard announce else { return }
        if next == .done { AIUsageService.shared.loadClaudeLive() }
        if next == .permission {
            notify("Claude butuh izin", "Cek sesi Claude Code kamu", "exclamationmark.bubble.fill")
        } else if next == .done && lastTurnLength > 60 {
            notify("Claude selesai", "Tugasnya sudah beres", "checkmark.circle.fill")
        }
    }
    
    /// Opens the Claude desktop app if it is installed. Never approves or answers anything.
    public func openClaude() {
        if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.anthropic.claudefordesktop") {
            NSWorkspace.shared.open(url)
        }
    }
    
    private func notify(_ title: String, _ subtitle: String, _ icon: String) {
        IslandState.shared.triggerHUD(
            HUDPayload(type: .custom, title: title, subtitle: subtitle, iconName: icon, isSuccess: true),
            duration: 3.0,
            passive: true
        )
    }
}
