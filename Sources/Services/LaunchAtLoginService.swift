import Cocoa
import ServiceManagement
import EventKit
import AVFoundation

public enum SystemSettingsPane {
    case loginItems
    case calendar
    case camera
    case microphone
    case accessibility
    case fullDiskAccess
    
    public var urlString: String {
        switch self {
        case .loginItems:
            return "x-apple.systempreferences:com.apple.LoginItems-Settings.extension"
        case .calendar:
            return "x-apple.systempreferences:com.apple.preference.security?Privacy_Calendars"
        case .camera:
            return "x-apple.systempreferences:com.apple.preference.security?Privacy_Camera"
        case .microphone:
            return "x-apple.systempreferences:com.apple.preference.security?Privacy_Microphone"
        case .accessibility:
            return "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility"
        case .fullDiskAccess:
            return "x-apple.systempreferences:com.apple.preference.security?Privacy_AllFiles"
        }
    }
}

public final class LaunchAtLoginService: ObservableObject {
    public static let shared = LaunchAtLoginService()
    
    @Published public var isEnabled: Bool = false
    @Published public var calendarGranted: Bool = false
    @Published public var cameraGranted: Bool = false
    @Published public var microphoneGranted: Bool = false
    @Published public var accessibilityGranted: Bool = false
    @Published public var fullDiskAccessGranted: Bool = false
    
    private init() {
        refreshAllStatuses()
    }
    
    public func refreshAllStatuses() {
        refreshLoginItemStatus()
        refreshPermissions()
    }
    
    public func refreshLoginItemStatus() {
        var enabled = false
        if #available(macOS 13.0, *) {
            if SMAppService.mainApp.status == .enabled {
                enabled = true
            }
        }
        
        if !enabled {
            // Also check classic Login Items (System Events) in case user added /Applications/KeyNotch.app manually
            DispatchQueue.global(qos: .userInitiated).async { [weak self] in
                let classicEnabled = self?.checkClassicLoginItem() ?? false
                DispatchQueue.main.async {
                    self?.isEnabled = classicEnabled
                }
            }
        } else {
            self.isEnabled = true
        }
    }
    
    public func setEnabled(_ enable: Bool) {
        if #available(macOS 13.0, *) {
            do {
                if enable {
                    try SMAppService.mainApp.register()
                } else {
                    try SMAppService.mainApp.unregister()
                }
            } catch {
                NSLog("[KeyNotch LaunchAtLogin] SMAppService error: %@", error.localizedDescription)
            }
        }
        
        // Keep classic System Events Login Item in sync too so removing/adding works reliably
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            self?.setClassicLoginItem(enable)
            DispatchQueue.main.async {
                self?.isEnabled = enable
            }
        }
    }
    
    private func checkClassicLoginItem() -> Bool {
        let task = Process()
        task.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
        task.arguments = ["-e", "tell application \"System Events\" to get the name of every login item"]
        let pipe = Pipe()
        task.standardOutput = pipe
        task.standardError = Pipe()
        do {
            try task.run()
            task.waitUntilExit()
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            let output = String(data: data, encoding: .utf8) ?? ""
            return output.localizedCaseInsensitiveContains("KeyNotch")
        } catch {
            return false
        }
    }
    
    private func setClassicLoginItem(_ enable: Bool) {
        let appPath = FileManager.default.fileExists(atPath: "/Applications/KeyNotch.app")
            ? "/Applications/KeyNotch.app"
            : Bundle.main.bundlePath
        let script: String
        if enable {
            script = """
            tell application "System Events"
                if not (exists login item "KeyNotch") then
                    make login item at end with properties {path:"\(appPath)", hidden:false}
                end if
            end tell
            """
        } else {
            script = """
            tell application "System Events"
                if exists login item "KeyNotch" then
                    delete login item "KeyNotch"
                end if
            end tell
            """
        }
        let task = Process()
        task.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
        task.arguments = ["-e", script]
        task.standardOutput = Pipe()
        task.standardError = Pipe()
        try? task.run()
        task.waitUntilExit()
    }
    
    public func refreshPermissions() {
        let calStatus = EKEventStore.authorizationStatus(for: .event)
        if #available(macOS 14.0, *) {
            calendarGranted = (calStatus == .fullAccess || calStatus == .authorized)
        } else {
            calendarGranted = (calStatus == .authorized)
        }
        
        cameraGranted = AVCaptureDevice.authorizationStatus(for: .video) == .authorized
        microphoneGranted = AVCaptureDevice.authorizationStatus(for: .audio) == .authorized
        accessibilityGranted = AXIsProcessTrusted()
        
        let waDB = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Group Containers/group.net.whatsapp.WhatsApp.shared/ChatStorage.sqlite")
        fullDiskAccessGranted = FileManager.default.isReadableFile(atPath: waDB.path)
    }
    
    public func openSystemSettings(_ pane: SystemSettingsPane) {
        if let url = URL(string: pane.urlString) {
            NSWorkspace.shared.open(url)
        }
    }
}
