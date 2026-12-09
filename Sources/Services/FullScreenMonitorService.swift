import Cocoa
import Combine
import SwiftUI

public final class FullScreenMonitorService: NSObject, ObservableObject {
    public static let shared = FullScreenMonitorService()
    
    @Published public var isFullScreen: Bool = false
    
    private var cancellables = Set<AnyCancellable>()
    
    // Dynamic SkyLight C Function Signatures (for 0% CPU native Space detection)
    private typealias CGSMainConnFunc = @convention(c) () -> Int32
    private typealias CGSCopySpacesFunc = @convention(c) (Int32) -> Unmanaged<CFArray>?
    
    private var getConn: CGSMainConnFunc?
    private var getSpaces: CGSCopySpacesFunc?
    private var skyLightHandle: UnsafeMutableRawPointer?
    
    private override init() {
        super.init()
        loadSkyLight()
    }
    
    private func loadSkyLight() {
        guard let handle = dlopen("/System/Library/PrivateFrameworks/SkyLight.framework/SkyLight", RTLD_NOW) else {
            return
        }
        self.skyLightHandle = handle
        
        if let connSym = dlsym(handle, "CGSMainConnectionID") {
            getConn = unsafeBitCast(connSym, to: CGSMainConnFunc.self)
        }
        if let spacesSym = dlsym(handle, "CGSCopyManagedDisplaySpaces") {
            getSpaces = unsafeBitCast(spacesSym, to: CGSCopySpacesFunc.self)
        }
    }
    
    public func startMonitoring() {
        // 1. Observe active space changes (virtual desktop swipe or full-screen enter/exit)
        NSWorkspace.shared.notificationCenter.publisher(for: NSWorkspace.activeSpaceDidChangeNotification)
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                self?.evaluateFullScreenState()
                // Also evaluate after transition animation finishes (~200ms - 400ms)
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
                    self?.evaluateFullScreenState()
                }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) {
                    self?.evaluateFullScreenState()
                }
            }
            .store(in: &cancellables)
            
        // 2. Observe frontmost application activation
        NSWorkspace.shared.notificationCenter.publisher(for: NSWorkspace.didActivateApplicationNotification)
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                self?.evaluateFullScreenState()
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                    self?.evaluateFullScreenState()
                }
            }
            .store(in: &cancellables)
            
        // 3. Observe display geometry / screen parameter changes
        NotificationCenter.default.publisher(for: NSApplication.didChangeScreenParametersNotification)
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                self?.evaluateFullScreenState()
            }
            .store(in: &cancellables)
            
        // Initial evaluation
        evaluateFullScreenState()
    }
    
    public func evaluateFullScreenState() {
        guard let screen = NotchScreen.shared.current else { return }
        
        // Signal 1: the notch display's current Space is a native full-screen Space (SkyLight type 4)
        if isCurrentSpaceFullScreen(on: screen) {
            setFullScreenState(true)
            return
        }
        
        // Signal 2: the frontmost app's windows cover the notch display.
        // Handles multi-subwindow architectures like Google Chrome, which splits full-screen UI
        // into tab strip (top), toolbar, and web content instead of a single tall window.
        if isFrontAppCoveringScreen(screen: screen) {
            setFullScreenState(true)
            return
        }
        
        setFullScreenState(false)
    }
    
    private func isCurrentSpaceFullScreen(on screen: NSScreen) -> Bool {
        guard let getConn = getConn, let getSpaces = getSpaces else { return false }
        let cid = getConn()
        guard let displays = getSpaces(cid)?.takeRetainedValue() as? [[String: Any]] else { return false }
        // With "Displays have separate Spaces" each display is listed by UUID; otherwise one entry, "Main".
        let id = NotchScreen.id(of: screen)
        let display = displays.first { ($0["Display Identifier"] as? String)?.caseInsensitiveCompare(id) == .orderedSame }
            ?? (displays.count == 1 ? displays.first : nil)
        guard let current = display?["Current Space"] as? [String: Any] else { return false }
        return current["type"] as? Int == 4
    }
    
    private func isFrontAppCoveringScreen(screen: NSScreen) -> Bool {
        guard let frontApp = NSWorkspace.shared.frontmostApplication else { return false }
        if frontApp.bundleIdentifier == Bundle.main.bundleIdentifier || frontApp.bundleIdentifier == "com.apple.finder" {
            return false
        }
        
        let pid = frontApp.processIdentifier
        guard let windowList = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] else {
            return false
        }
        // Window bounds use top-left global coordinates measured from the menu-bar display
        let primaryHeight = NSScreen.screens.first?.frame.height ?? screen.frame.height
        let target = CGRect(x: screen.frame.minX, y: primaryHeight - screen.frame.maxY,
                            width: screen.frame.width, height: screen.frame.height)
        let rects = windowList.compactMap { win -> CGRect? in
            guard win[kCGWindowOwnerPID as String] as? pid_t == pid,
                  let bounds = win[kCGWindowBounds as String] as? [String: Any],
                  let rect = CGRect(dictionaryRepresentation: bounds as CFDictionary) else { return nil }
            return rect
        }
        return Self.covers(rects, screen: target)
    }
    
    /// Windows spanning the whole width of `screen` that together reach from its top edge to its bottom.
    static func covers(_ windows: [CGRect], screen: CGRect) -> Bool {
        let wide = windows.filter {
            $0.width >= screen.width - 10 && abs($0.minX - screen.minX) <= 10 && $0.intersects(screen)
        }
        guard let top = wide.map(\.minY).min(), let bottom = wide.map(\.maxY).max() else { return false }
        return top <= screen.minY + 4 && bottom - top >= screen.height - 20
    }
    
    private func setFullScreenState(_ active: Bool) {
        // Every caller runs on the main thread. Comparing and setting in the same step means a quick
        // true-then-false pair can no longer leave the notch stuck hidden.
        guard Thread.isMainThread else {
            DispatchQueue.main.async { [weak self] in self?.setFullScreenState(active) }
            return
        }
        guard isFullScreen != active else { return }
        isFullScreen = active
        withAnimation(.spring(response: 0.35, dampingFraction: 0.78)) {
            IslandState.shared.isFullScreenAppActive = active
        }
    }
    
    deinit {
        if let handle = skyLightHandle {
            dlclose(handle)
        }
    }
}
