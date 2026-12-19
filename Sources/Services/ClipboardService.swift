import Cocoa
import SwiftUI
import Combine

public struct ClipboardItem: Identifiable, Codable, Equatable {
    public var id: UUID
    public let content: String
    public let timestamp: Date
    public let isHexColor: Bool
    public let colorHex: String?
    
    public init(id: UUID = UUID(), content: String, timestamp: Date = Date()) {
        self.id = id
        self.content = content
        self.timestamp = timestamp
        
        let trimmed = content.trimmingCharacters(in: .whitespacesAndNewlines)
        if ClipboardItem.isValidHex(trimmed) {
            self.isHexColor = true
            self.colorHex = trimmed
        } else {
            self.isHexColor = false
            self.colorHex = nil
        }
    }
    
    private static func isValidHex(_ str: String) -> Bool {
        let pattern = "^#?([0-9A-Fa-f]{6}|[0-9A-Fa-f]{3}|[0-9A-Fa-f]{8})$"
        return str.range(of: pattern, options: .regularExpression) != nil
    }
    
    public static func == (lhs: ClipboardItem, rhs: ClipboardItem) -> Bool {
        lhs.id == rhs.id
    }
}

public final class ClipboardService: ObservableObject {
    public static let shared = ClipboardService()
    
    @Published public var history: [ClipboardItem] = []
    @Published public var pasteQueue: [ClipboardItem] = []
    @Published public var recentlyCopiedId: UUID? = nil
    
    @Published public var autoCleanPlainText: Bool {
        didSet {
            UserDefaults.standard.set(autoCleanPlainText, forKey: "autoCleanPlainText")
        }
    }
    
    @Published public var autoQueueMode: Bool {
        didSet {
            UserDefaults.standard.set(autoQueueMode, forKey: "autoQueueMode")
        }
    }
    
    private var lastChangeCount: Int = 0
    private var pollTimer: Timer?
    private var keyMonitor: Any?
    private var cancellables = Set<AnyCancellable>()
    
    private let historyKey = "keynotch_clipboard_history_v1"
    private let queueKey = "keynotch_clipboard_queue_v1"
    
    private init() {
        if UserDefaults.standard.object(forKey: "autoCleanPlainText") == nil {
            self.autoCleanPlainText = true // Default ON for pure clean text experience
        } else {
            self.autoCleanPlainText = UserDefaults.standard.bool(forKey: "autoCleanPlainText")
        }
        
        self.autoQueueMode = UserDefaults.standard.bool(forKey: "autoQueueMode")
        
        // Load persisted history & queue
        loadHistory()
        loadQueue()
        
        self.lastChangeCount = NSPasteboard.general.changeCount
        
        // Start proactive pasteboard monitoring
        startPasteboardMonitoring()
        observeScreenSleep()
        setupEventDrivenCopyMonitor()
        
        // Check on Island expansion
        IslandState.shared.$isExpanded
            .sink { [weak self] expanded in
                if expanded {
                    self?.checkPasteboard()
                }
            }
            .store(in: &cancellables)
    }
    
    // MARK: - Reliable Proactive Pasteboard Monitor (0.0% CPU)
    
    private func startPasteboardMonitoring() {
        pollTimer?.invalidate()
        // NSPasteboard has no change notification. Reading the integer changeCount is cheap, so the cost
        // is wake-ups: 1s with wide tolerance lets the system coalesce them. Cmd+C and opening the
        // island still trigger an immediate check, and the timer pauses while the screen is off.
        let timer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            self?.checkPasteboard()
        }
        timer.tolerance = 0.5
        RunLoop.main.add(timer, forMode: .common)
        self.pollTimer = timer
    }
    
    /// Registered once: stops the timer while the screen is off and restarts it on wake
    private func observeScreenSleep() {
        let workspace = NSWorkspace.shared.notificationCenter
        workspace.addObserver(forName: NSWorkspace.screensDidSleepNotification, object: nil, queue: .main) { [weak self] _ in
            self?.pollTimer?.invalidate()
            self?.pollTimer = nil
        }
        workspace.addObserver(forName: NSWorkspace.screensDidWakeNotification, object: nil, queue: .main) { [weak self] _ in
            guard let self = self else { return }
            self.checkPasteboard()
            if self.pollTimer == nil { self.startPasteboardMonitoring() }
        }
    }
    
    /// Secondary accelerator: captures Cmd+C/Cmd+X if Accessibility permission is enabled
    private func setupEventDrivenCopyMonitor() {
        keyMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.keyDown]) { [weak self] event in
            guard event.modifierFlags.contains(.command) else { return }
            guard let char = event.charactersIgnoringModifiers?.lowercased() else { return }
            
            if char == "c" || char == "x" {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                    self?.checkPasteboard()
                }
            }
        }
    }
    
    public func toggleAutoCleanPlainText() {
        withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
            autoCleanPlainText.toggle()
        }
        
        IslandState.shared.triggerHUD(
            HUDPayload(
                type: .custom,
                title: autoCleanPlainText ? "Teks polos: aktif" : "Teks polos: mati",
                subtitle: autoCleanPlainText ? "Format dibuang otomatis" : "Format dan gaya teks dipertahankan",
                iconName: autoCleanPlainText ? "text.badge.checkmark" : "text.alignleft",
                isSuccess: autoCleanPlainText
            ),
            duration: 1.2
        )
    }
    
    public func toggleAutoQueueMode() {
        withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
            autoQueueMode.toggle()
        }
        
        IslandState.shared.triggerHUD(
            HUDPayload(
                type: .custom,
                title: autoQueueMode ? "Antrean otomatis: aktif" : "Antrean otomatis: mati",
                subtitle: autoQueueMode ? "Salinan berikutnya masuk antrean" : "Antrean manual",
                iconName: "square.stack.3d.down.right.fill",
                isSuccess: autoQueueMode
            ),
            duration: 1.2
        )
    }
    
    public func checkPasteboard() {
        let pasteboard = NSPasteboard.general
        let currentCount = pasteboard.changeCount
        guard currentCount != lastChangeCount else { return }
        lastChangeCount = currentCount
        
        // Secrets marked by password managers are never read, kept or rewritten
        guard !ClipboardPrivacy.shouldSkip(pasteboard) else { return }
        
        guard let text = pasteboard.string(forType: .string), !text.isEmpty else {
            return
        }
        
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        
        // Auto-sanitize rich text formatting if enabled
        if autoCleanPlainText {
            sanitizePasteboardToPlainText(trimmed)
        }
        
        // Avoid duplicate of top history item
        if let first = history.first, first.content == trimmed {
            return
        }
        
        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }
            let item = ClipboardItem(content: trimmed)
            
            self.history.removeAll { $0.content == trimmed }
            self.history.insert(item, at: 0)
            if self.history.count > 30 {
                self.history = Array(self.history.prefix(30))
            }
            self.saveHistory()
            
            // If Auto-Queue mode is active, also add directly to Sequential Paste Queue
            if self.autoQueueMode {
                self.pasteQueue.append(item)
                self.saveQueue()
                IslandState.shared.triggerHUD(
                    HUDPayload(
                        type: .custom,
                        title: "Masuk antrean tempel",
                        subtitle: trimmed,
                        iconName: "square.stack.3d.down.right.fill",
                        value: Float(self.pasteQueue.count),
                        rightDetail: "#\(self.pasteQueue.count) di antrean"
                    ),
                    duration: 1.2
                )
            }
        }
    }
    
    private func sanitizePasteboardToPlainText(_ cleanText: String) {
        let pasteboard = NSPasteboard.general
        let types = pasteboard.types ?? []
        let hasRichTypes = types.contains(where: {
            $0.rawValue.contains("rtf") || $0.rawValue.contains("html") || $0.rawValue.contains("rtfd")
        })
        
        if hasRichTypes {
            pasteboard.clearContents()
            pasteboard.setString(cleanText, forType: .string)
            self.lastChangeCount = pasteboard.changeCount
        }
    }
    
    public func copyToPasteboard(_ item: ClipboardItem) {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(item.content, forType: .string)
        self.lastChangeCount = pasteboard.changeCount
        
        withAnimation(.spring(response: 0.25, dampingFraction: 0.75)) {
            self.recentlyCopiedId = item.id
        }
        
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.4) { [weak self] in
            withAnimation(.easeOut(duration: 0.2)) {
                if self?.recentlyCopiedId == item.id {
                    self?.recentlyCopiedId = nil
                }
            }
        }
    }
    
    // MARK: - Sequential Paste Queue (Stack)
    
    public func addToQueue(_ item: ClipboardItem) {
        withAnimation(.spring(response: 0.3, dampingFraction: 0.78)) {
            pasteQueue.append(item)
        }
        saveQueue()
        
        IslandState.shared.triggerHUD(
            HUDPayload(
                type: .custom,
                title: "Ditambahkan ke antrean tempel",
                subtitle: item.content,
                iconName: "square.stack.3d.down.right.fill",
                value: Float(pasteQueue.count),
                rightDetail: "#\(pasteQueue.count) di antrean"
            ),
            duration: 1.0
        )
    }
    
    public func removeFromQueue(at index: Int) {
        guard index < pasteQueue.count else { return }
        withAnimation(.spring(response: 0.3, dampingFraction: 0.78)) {
            _ = pasteQueue.remove(at: index)
        }
        saveQueue()
    }
    
    public func clearQueue() {
        withAnimation(.spring(response: 0.3, dampingFraction: 0.78)) {
            pasteQueue.removeAll()
        }
        saveQueue()
    }
    
    /// Pops the next item in the sequential queue and primes the system pasteboard for Cmd+V
    public func popNextInQueue() {
        guard !pasteQueue.isEmpty else {
            IslandState.shared.triggerHUD(
                HUDPayload(
                    type: .custom,
                    title: "Antrean tempel kosong",
                    subtitle: "Tambahkan dari Shelf > Papan klip",
                    iconName: "tray",
                    isSuccess: false
                ),
                duration: 1.2
            )
            return
        }
        
        let nextItem = pasteQueue[0]
        withAnimation(.spring(response: 0.3, dampingFraction: 0.78)) {
            _ = pasteQueue.removeFirst()
        }
        saveQueue()
        
        // Prime system pasteboard
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(nextItem.content, forType: .string)
        self.lastChangeCount = pasteboard.changeCount
        
        let remaining = pasteQueue.count
        IslandState.shared.triggerHUD(
            HUDPayload(
                type: .custom,
                title: "Siap ditempel (Cmd+V)",
                subtitle: nextItem.content,
                iconName: "doc.on.clipboard.fill",
                value: remaining > 0 ? Float(remaining) : 1.0,
                rightDetail: remaining > 0 ? "\(remaining) left" : "Done!",
                isSuccess: true
            ),
            duration: 1.4
        )
    }
    
    public func clearHistory() {
        withAnimation {
            history.removeAll()
        }
        saveHistory()
    }
    
    // MARK: - Persistence
    
    private func saveHistory() {
        if let data = try? JSONEncoder().encode(history) {
            UserDefaults.standard.set(data, forKey: historyKey)
        }
    }
    
    private func loadHistory() {
        if let data = UserDefaults.standard.data(forKey: historyKey),
           let saved = try? JSONDecoder().decode([ClipboardItem].self, from: data) {
            self.history = saved
        }
    }
    
    private func saveQueue() {
        if let data = try? JSONEncoder().encode(pasteQueue) {
            UserDefaults.standard.set(data, forKey: queueKey)
        }
    }
    
    private func loadQueue() {
        if let data = UserDefaults.standard.data(forKey: queueKey),
           let saved = try? JSONDecoder().decode([ClipboardItem].self, from: data) {
            self.pasteQueue = saved
        }
    }
    
    deinit {
        pollTimer?.invalidate()
        if let km = keyMonitor {
            NSEvent.removeMonitor(km)
        }
    }
}
