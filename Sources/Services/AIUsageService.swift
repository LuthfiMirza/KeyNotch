import Cocoa
import WebKit

/// AI quotas for the AI tab. Nothing polls: data is fetched when the tab
/// opens or on manual refresh. Requests only ever go to the local 9router.
public final class AIUsageService: NSObject, ObservableObject {
    public static let shared = AIUsageService()
    
    public enum QuotaState: Equatable {
        case idle
        case loading
        case needsLogin
        case unavailable(String)
        case ready([AIQuota])
    }
    
    @Published public private(set) var quotaState: QuotaState = .idle
    @Published public private(set) var quotaUpdatedAt: Date? = nil
    @Published public private(set) var claude: ClaudeUsage? = nil
    @Published public fileprivate(set) var claudeCelebrating = false
    @Published public fileprivate(set) var codexCelebrating = false
    
    /// Remaining 5 hour quota, only while the data can still be trusted
    public var claudeFiveHour: Double? {
        guard let quota = claude?.quotas.first(where: { $0.id == "claude_five_hour" }),
              quota.resetAt.map({ $0 > Date() }) ?? true else { return nil }
        return quota.remainingPercent
    }
    
    public var codexFiveHour: Double? {
        guard case .ready(let quotas) = quotaState,
              let at = quotaUpdatedAt, Date().timeIntervalSince(at) < 1800,
              let quota = quotas.first(where: { $0.id == "session" }),
              quota.resetAt.map({ $0 > Date() }) ?? true else { return nil }
        return quota.remainingPercent
    }
    
    // MARK: - Alerts (thresholds once per window, resets only when actually observed)
    
    static let prefWarn80 = "keynotch_quota_warn80"
    static let prefWarn95 = "keynotch_quota_warn95"
    static let prefReset = "keynotch_quota_notify_reset"
    private static let memoryKey = "keynotch_quota_alert_memory_v1"
    
    private func alertPrefs() -> QuotaAlertPrefs {
        let d = UserDefaults.standard
        func flag(_ k: String) -> Bool { (d.object(forKey: k) as? Bool) ?? true }
        return QuotaAlertPrefs(warnAt80: flag(Self.prefWarn80), warnAt95: flag(Self.prefWarn95), notifyReset: flag(Self.prefReset))
    }
    
    private func processAlerts(_ quotas: [AIQuota], source: String, title: String, observedAt: Date) {
        let defaults = UserDefaults.standard
        var all = (defaults.data(forKey: Self.memoryKey)).flatMap { try? JSONDecoder().decode([String: QuotaMemory].self, from: $0) } ?? [:]
        let prefs = alertPrefs()
        let now = Date()
        for quota in quotas {
            let key = "\(source)_\(quota.id)"
            let obs = QuotaObservation(key: key, name: "\(title) · \(quota.label)", remaining: quota.remainingPercent,
                                       resetAt: quota.resetAt, observedAt: observedAt)
            let result = QuotaAlertEngine.evaluate(obs, memory: all[key], now: now, prefs: prefs)
            all[key] = result.memory
            for event in result.events { deliver(event, source: source, windowID: quota.id) }
        }
        if let data = try? JSONEncoder().encode(all) { defaults.set(data, forKey: Self.memoryKey) }
    }
    
    private func deliver(_ event: QuotaEvent, source: String, windowID: String) {
        switch event {
        case .threshold(let name, let used, let remaining, _):
            IslandState.shared.triggerHUD(
                HUDPayload(type: .custom, title: "\(name) \(used)% terpakai", subtitle: "Sisa \(Int(remaining.rounded()))%",
                           iconName: "exclamationmark.triangle.fill", isSuccess: false),
                duration: 3.5, passive: true)
        case .reset(let name):
            IslandState.shared.triggerHUD(
                HUDPayload(type: .custom, title: "\(name) sudah reset", subtitle: "Kuota segar lagi",
                           iconName: "arrow.clockwise.circle.fill", isSuccess: true),
                duration: 3.0, passive: true)
            guard windowID == "five_hour" || windowID == "claude_five_hour" || windowID == "session" else { return }
            let flag: ReferenceWritableKeyPath<AIUsageService, Bool> = source == "claude" ? \.claudeCelebrating : \.codexCelebrating
            self[keyPath: flag] = true
            DispatchQueue.main.asyncAfter(deadline: .now() + 6) { [weak self] in self?[keyPath: flag] = false }
        }
    }
    
    static let host = "127.0.0.1"
    static let port = 20128
    private static let base = "http://127.0.0.1:20128"
    
    private let session: URLSession
    private var isFetching = false
    private var lastAttempt = Date.distantPast
    private lazy var login = NineRouterLoginWindow()
    
    private override init() {
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 15
        config.httpShouldSetCookies = false
        session = URLSession(configuration: config, delegate: RedirectBlocker(), delegateQueue: nil)
        super.init()
    }
    
    func refresh(force: Bool = false, reason: ClaudeLiveUsage.Reason = .background) {
        loadClaude()
        loadClaudeLive(force: force, reason: reason)
        loadQuota(force: force)
    }
    
    public func openLogin() {
        IslandState.shared.collapse()
        login.show { [weak self] in self?.loadQuota(force: true) }
    }
    
    public func openDashboard() {
        if let url = URL(string: "http://localhost:\(Self.port)/dashboard/quota") {
            NSWorkspace.shared.open(url)
        }
    }
    
    // MARK: - Quota (uses the session created by the owner's own login)
    
    private func loadQuota(force: Bool) {
        guard !isFetching, force || Date().timeIntervalSince(lastAttempt) > 60 else { return }
        isFetching = true
        lastAttempt = Date()
        if case .ready = quotaState {} else { quotaState = .loading }
        
        sessionCookies { [weak self] cookies in
            guard let self = self else { return }
            guard !cookies.isEmpty else { return self.finish(.needsLogin) }
            let header = HTTPCookie.requestHeaderFields(with: cookies)
            self.get("/api/providers/client?page=1&pageSize=20&accountStatus=active&provider=codex", header) { data in
                guard let id = NineRouterParser.codexConnectionID(from: data) else {
                    return self.finish(.unavailable("Tidak ada akun Codex aktif di 9router"))
                }
                self.get("/api/usage/\(id)", header) { data in
                    let quotas = NineRouterParser.quotas(from: data)
                    self.finish(quotas.isEmpty ? .unavailable("Kuota tidak tersedia") : .ready(quotas))
                }
            }
        }
    }
    
    private func get(_ path: String, _ headers: [String: String], success: @escaping (Data) -> Void) {
        guard let url = URL(string: Self.base + path) else { return finish(.unavailable("Alamat tidak valid")) }
        var request = URLRequest(url: url)
        headers.forEach { request.setValue($0.value, forHTTPHeaderField: $0.key) }
        session.dataTask(with: request) { [weak self] data, response, _ in
            DispatchQueue.main.async {
                guard let self = self else { return }
                guard let http = response as? HTTPURLResponse else {
                    return self.finish(.unavailable("9router tidak merespons"))
                }
                if [301, 302, 303, 307, 308, 401, 403].contains(http.statusCode) {
                    return self.finish(.needsLogin)
                }
                guard http.statusCode == 200, let data = data else {
                    return self.finish(.unavailable("9router membalas \(http.statusCode)"))
                }
                success(data)
            }
        }.resume()
    }
    
    private func finish(_ state: QuotaState) {
        isFetching = false
        quotaState = state
        if case .ready = state {
            quotaUpdatedAt = Date()
            if case .ready(let quotas) = state { processAlerts(quotas, source: "codex", title: "Codex", observedAt: Date()) }
            login.close()
        }
    }
    
    private func sessionCookies(_ completion: @escaping ([HTTPCookie]) -> Void) {
        let store = WKWebsiteDataStore.default()
        // Loading the records first makes sure persisted cookies are available after a relaunch
        store.fetchDataRecords(ofTypes: [WKWebsiteDataTypeCookies]) { _ in
            store.httpCookieStore.getAllCookies { all in
                completion(all.filter { $0.domain == Self.host })
            }
        }
    }
    
    // MARK: - Claude live limits (Keychain token, opt-in in Settings)
    
    /// When a live reading last succeeded (shown in the health check; never the token)
    @Published public private(set) var claudeLiveSuccessAt: Date? = nil
    /// macOS would have to ask before the token can be read; the AI tab points at the refresh button
    @Published public private(set) var claudeNeedsPermission = false
    private var liveAt = Date.distantPast
    private var liveFetching = false
    
    /// Called on launch, when the tab opens, on manual refresh and when a Claude turn finishes
    func loadClaudeLive(force: Bool = false, reason: ClaudeLiveUsage.Reason = .background) {
        if !ClaudeLiveUsage.isEnabled && claudeNeedsPermission { claudeNeedsPermission = false }
        guard ClaudeLiveUsage.isEnabled, !liveFetching, force || Date().timeIntervalSince(liveAt) > 60 else { return }
        liveFetching = true
        liveAt = Date()
        ClaudeLiveUsage.fetch(using: session, reason: reason) { [weak self] usage, needsPermission in
            guard let self = self else { return }
            self.liveFetching = false
            self.claudeNeedsPermission = needsPermission
            guard let usage = usage else { self.liveAt = .distantPast; return }
            self.claude = usage
            self.claudeLiveSuccessAt = Date()
            self.processAlerts(usage.quotas, source: "claude", title: "Claude", observedAt: usage.updatedAt)
        }
    }
    
    // MARK: - Claude Code limits (snapshot written by the status line script)
    
    public func loadClaude() {
        let url = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent(".keynotch/claude-usage.json")
        var next = (try? Data(contentsOf: url)).flatMap { ClaudeUsage.parse($0) }
        // A live reading stays authoritative until the snapshot file is newer than it
        if let live = claude, liveAt > Date.distantPast, live.updatedAt >= (next?.updatedAt ?? .distantPast),
           Date().timeIntervalSince(live.updatedAt) < 1800 { next = live }
        if next != claude { claude = next }
        if let usage = next { processAlerts(usage.quotas, source: "claude", title: "Claude", observedAt: usage.updatedAt) }
    }
}

private final class RedirectBlocker: NSObject, URLSessionTaskDelegate {
    // The session cookie must never follow a redirect elsewhere
    func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
                    newRequest request: URLRequest, completionHandler: @escaping (URLRequest?) -> Void) {
        completionHandler(nil)
    }
}

/// Small window showing 9router's own login page. KeyNotch never sees or stores the password.
private final class NineRouterLoginWindow: NSObject, NSWindowDelegate, WKNavigationDelegate, WKHTTPCookieStoreObserver {
    private var window: NSWindow?
    private var onChange: (() -> Void)?
    private var pending: DispatchWorkItem?
    
    func show(onChange: @escaping () -> Void) {
        self.onChange = onChange
        if window == nil {
            let config = WKWebViewConfiguration()
            config.websiteDataStore = .default()
            let web = WKWebView(frame: NSRect(x: 0, y: 0, width: 480, height: 620), configuration: config)
            web.navigationDelegate = self
            config.websiteDataStore.httpCookieStore.add(self)
            
            let win = NSWindow(contentRect: web.frame, styleMask: [.titled, .closable, .resizable],
                               backing: .buffered, defer: false)
            win.title = "Hubungkan 9router (127.0.0.1:\(AIUsageService.port))"
            win.contentView = web
            win.isReleasedWhenClosed = false
            win.delegate = self
            win.center()
            window = win
            if let url = URL(string: "http://\(AIUsageService.host):\(AIUsageService.port)/login") {
                web.load(URLRequest(url: url))
            }
        }
        installEditMenuIfNeeded()
        NSApp.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(nil)
    }
    
    func close() {
        window?.close()
    }
    
    func windowWillClose(_ notification: Notification) {
        pending?.cancel()
        WKWebsiteDataStore.default().httpCookieStore.remove(self)
        window = nil
    }
    
    func cookiesDidChange(in cookieStore: WKHTTPCookieStore) {
        pending?.cancel()
        let work = DispatchWorkItem { [weak self] in self?.onChange?() }
        pending = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.8, execute: work)
    }
    
    // Keep this window on the local router only
    func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction,
                 decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        let url = navigationAction.request.url
        let local = url?.host == AIUsageService.host && url?.port == AIUsageService.port
        decisionHandler(local ? .allow : .cancel)
    }
    
    // Menu bar apps have no main menu, so Cmd+V would not work in the password field
    private func installEditMenuIfNeeded() {
        guard NSApp.mainMenu == nil else { return }
        let main = NSMenu()
        let item = NSMenuItem()
        let edit = NSMenu(title: "Edit")
        edit.addItem(withTitle: "Cut", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        edit.addItem(withTitle: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        edit.addItem(withTitle: "Paste", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        edit.addItem(withTitle: "Select All", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        item.submenu = edit
        main.addItem(item)
        NSApp.mainMenu = main
    }
}
