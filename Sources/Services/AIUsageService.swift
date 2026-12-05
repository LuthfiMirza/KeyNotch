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
    
    private var lastSeen: [String: Double] = [:]
    
    /// A big jump upwards means the window just reset
    private func celebrateIfReset(_ key: String, _ remaining: Double?, _ flag: ReferenceWritableKeyPath<AIUsageService, Bool>) {
        guard let now = remaining else { return }
        if let before = lastSeen[key], now - before > 30 {
            self[keyPath: flag] = true
            DispatchQueue.main.asyncAfter(deadline: .now() + 6) { [weak self] in self?[keyPath: flag] = false }
        }
        lastSeen[key] = now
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
    
    public func refresh(force: Bool = false) {
        loadClaude()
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
            celebrateIfReset("codex", codexFiveHour, \.codexCelebrating)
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
    
    // MARK: - Claude Code limits (snapshot written by the status line script)
    
    public func loadClaude() {
        let url = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent(".keynotch/claude-usage.json")
        let next = (try? Data(contentsOf: url)).flatMap { ClaudeUsage.parse($0) }
        if next != claude { claude = next }
        celebrateIfReset("claude", claudeFiveHour, \.claudeCelebrating)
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
