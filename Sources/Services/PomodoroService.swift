import Cocoa
import Combine

public final class PomodoroService: ObservableObject {
    public static let shared = PomodoroService()
    
    @Published public var totalDuration: Int = 25 * 60
    @Published public var remainingSeconds: Int = 25 * 60
    @Published public var isRunning: Bool = false
    @Published public private(set) var lastFinishedAt: Date?
    @Published public var currentPresetName: String = "Pomodoro"
    
    @Published public var defaultPomodoroMinutes: Int {
        didSet {
            UserDefaults.standard.set(defaultPomodoroMinutes, forKey: "keynotch_pomodoro_default_mins")
            if !isRunning && currentPresetName == "Pomodoro" {
                totalDuration = defaultPomodoroMinutes * 60
                remainingSeconds = totalDuration
            }
        }
    }
    
    @Published public var playSoundOnFinish: Bool {
        didSet {
            UserDefaults.standard.set(playSoundOnFinish, forKey: "keynotch_pomodoro_sound")
        }
    }
    
    private var timer: Timer?
    
    private init() {
        let savedMins = UserDefaults.standard.integer(forKey: "keynotch_pomodoro_default_mins")
        let mins = [15, 20, 25, 30, 45, 50].contains(savedMins) ? savedMins : 25
        self.defaultPomodoroMinutes = mins
        self.playSoundOnFinish = UserDefaults.standard.object(forKey: "keynotch_pomodoro_sound") as? Bool ?? true
        self.totalDuration = mins * 60
        self.remainingSeconds = mins * 60
    }
    
    /// Stored preset names stay in English (the timer logic compares them); this is what people see
    static func displayName(_ preset: String) -> String {
        switch preset {
        case "Pomodoro": return "Fokus"
        case "Short Break": return "Istirahat"
        case "Long Break": return "Istirahat panjang"
        case "Quick Timer": return "Timer cepat"
        default: return preset
        }
    }
    
    public var formattedTime: String {
        let minutes = remainingSeconds / 60
        let seconds = remainingSeconds % 60
        return String(format: "%02d:%02d", minutes, seconds)
    }
    
    public var progress: Double {
        guard totalDuration > 0 else { return 0 }
        return Double(totalDuration - remainingSeconds) / Double(totalDuration)
    }
    
    public func toggle() {
        if isRunning {
            pause()
        } else {
            start()
        }
    }
    
    public func start() {
        guard !isRunning else { return }
        isRunning = true
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            guard let self = self else { return }
            if self.remainingSeconds > 0 {
                self.remainingSeconds -= 1
            } else {
                self.handleCompleted()
            }
        }
    }
    
    public func pause() {
        isRunning = false
        timer?.invalidate()
        timer = nil
    }
    
    public func reset() {
        pause()
        remainingSeconds = totalDuration
    }
    
    public func setPreset(name: String, minutes: Int) {
        pause()
        currentPresetName = name
        totalDuration = minutes * 60
        remainingSeconds = totalDuration
    }
    
    public func addMinutes(_ minutes: Int) {
        let delta = minutes * 60
        if !isRunning && remainingSeconds == totalDuration && currentPresetName != "Quick Timer" {
            // Start fresh quick timer when adding from an idle preset
            currentPresetName = "Quick Timer"
            totalDuration = delta
            remainingSeconds = delta
            start()
        } else {
            totalDuration += delta
            remainingSeconds += delta
            if currentPresetName != "Quick Timer" {
                currentPresetName = "Quick Timer"
            }
            if !isRunning {
                start()
            }
        }
    }
    
    public func startQuickTimer(minutes: Int) {
        pause()
        currentPresetName = "Quick Timer"
        totalDuration = minutes * 60
        remainingSeconds = totalDuration
        start()
    }
    
    private func handleCompleted() {
        pause()
        remainingSeconds = 0
        lastFinishedAt = Date()
        if playSoundOnFinish {
            NSSound.beep()
        }
        IslandState.shared.triggerHUD(
            HUDPayload(
                type: .custom,
                title: "\(Self.displayName(currentPresetName)) selesai",
                subtitle: "Waktunya istirahat sebentar",
                iconName: "bell.badge.fill",
                isSuccess: true
            )
        )
    }
}
