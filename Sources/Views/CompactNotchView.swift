import SwiftUI
import Combine

public struct CompactNotchView: View {
    @ObservedObject var state = IslandState.shared
    @ObservedObject var media = MediaRemoteService.shared
    @ObservedObject var battery = BatteryService.shared
    @ObservedObject var pomodoro = PomodoroService.shared
    @ObservedObject var mic = MicrophoneService.shared
    @ObservedObject var network = NetworkMonitorService.shared
    @ObservedObject var market = MarketTickerService.shared
    @ObservedObject var calendar = CalendarMeetingService.shared
    @ObservedObject var transfer = DownloadTransferService.shared
    @ObservedObject var privacy = PrivacyGuardService.shared
    @ObservedObject var ai = AIUsageService.shared
    @ObservedObject var agents = AgentStatusService.shared
    @ObservedObject var profile = ProfileService.shared
    @ObservedObject var daily = DailyInfoService.shared
    @ObservedObject var lyrics = LyricsService.shared
    
    @State private var currentTime: String = ""
    @State private var clockTimer: AnyCancellable?
    @State private var callDurationSeconds: Int = 0
    @State private var callTimer: AnyCancellable?
    
    private var callDurationString: String {
        let minutes = callDurationSeconds / 60
        let seconds = callDurationSeconds % 60
        return String(format: "%d:%02d", minutes, seconds)
    }
    
    // Cached static DateFormatter to eliminate heap allocation on ticks
    private static let timeFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm"
        return formatter
    }()
    
    // Vibrant Activity Ring Green & Cyan Download Blue
    private let ringColor = Color(red: 0.18, green: 0.86, blue: 0.44)
    private let downloadColor = Color(red: 0.18, green: 0.65, blue: 1.0)
    
    private var pingColor: Color {
        switch network.pingQuality {
        case .excellent, .good: return .green
        case .fair: return .yellow
        case .poor: return .red
        case .unknown: return .gray
        }
    }
    
    public init() {}
    
    private var progressValue: Double {
        if pomodoro.isRunning {
            return pomodoro.progress
        } else {
            return max(0.06, min(1.0, Double(battery.batteryPercentage) / 100.0))
        }
    }
    
    public var body: some View {
        Group {
            if state.activeCall != nil {
                activeCallCompactView
            } else {
                normalCompactView
            }
        }
        .frame(height: state.notchHeight)
        .contentShape(Rectangle())
        .onTapGesture {
            if state.activeCall != nil {
                WhatsAppNotificationService.shared.openWhatsApp()
            } else {
                state.toggleExpand()
            }
        }
        .onAppear {
            startMinuteSynchronizedClock()
            setupCallTimer(for: state.activeCall)
        }
        .onDisappear {
            clockTimer?.cancel()
            clockTimer = nil
            callTimer?.cancel()
            callTimer = nil
        }
        .onChange(of: state.activeCall) { newCall in
            setupCallTimer(for: newCall)
        }
    }
    
    // MARK: - Active Ongoing Call Compact Notch (Screenshot 2: Mini Avatar + 0:08 + Waveform)
    
    private var activeCallCompactView: some View {
        HStack(spacing: 0) {
            // Left of Camera Notch: Mini Avatar + Call Duration (Screenshot 2: [Foto] 0:08)
            HStack(spacing: 6) {
                ContactAvatarView(
                    name: state.activeCall?.callerName ?? "Call",
                    imagePath: state.activeCall?.avatarImagePath,
                    size: 20,
                    appBadge: nil
                )
                
                Text(callDurationString)
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                    .foregroundColor(.white)
                    .monospacedDigit()
            }
            .padding(.leading, 12)
            
            Spacer(minLength: 16)
            
            // Right of Camera Notch: Green Audio Equalizer Waveform bars (Screenshot 2: ||||||||)
            HStack(spacing: 7) {
                WaveformView(
                    isPlaying: true,
                    color: Color(red: 0.18, green: 0.86, blue: 0.44), // Vibrant Apple Dynamic Island Call Green
                    barCount: 5,
                    maxHeight: 14
                )
                
                Button(action: {
                    WhatsAppNotificationService.shared.declineCall()
                }) {
                    ZStack {
                        Circle()
                            .fill(Color(red: 0.95, green: 0.26, blue: 0.24))
                            .frame(width: 20, height: 20)
                            .shadow(color: Color(red: 0.95, green: 0.26, blue: 0.24).opacity(0.4), radius: 2)
                        
                        Image(systemName: "phone.down.fill")
                            .font(.system(size: 9, weight: .bold))
                            .foregroundColor(.white)
                    }
                }
                .buttonStyle(PlainButtonStyle())
                .help("Akhiri Panggilan")
            }
            .padding(.trailing, 12)
        }
    }
    
    private func petPercent(_ remaining: Double) -> some View {
        Text("\(Int(remaining.rounded()))%")
            .font(.system(size: 9, weight: .bold, design: .rounded))
            .foregroundColor(remaining < 20 ? .red : (remaining < 50 ? .orange : .green))
            .fixedSize()
    }
    
    // MARK: - Normal Idle Compact View
    
    private var normalCompactView: some View {
        let content = CompactNotchContent()
        let characters = content.characters
        let layout = content.layout
        let balanced = !state.hasPhysicalNotch
        let gap = balanced ? CompactLayout.minimumGap : 0
        return HStack(spacing: 0) {
            // MARK: - Left: Privacy Spy Guard (Camera/Mic) OR Download Ring OR Battery/Pomodoro Ring
            HStack {
                if privacy.isCameraInUse && privacy.isMicInUse {
                    // Dual Spy Guard Dot: Green Camera + Orange/Red Mic
                    Button(action: {
                        privacy.toggleMute()
                    }) {
                        HStack(spacing: 3.5) {
                            Circle()
                                .fill(Color.green)
                                .frame(width: 6, height: 6)
                                .shadow(color: Color.green.opacity(0.8), radius: 2)
                            Circle()
                                .fill(privacy.isMicMuted ? Color.red : Color.orange)
                                .frame(width: 6, height: 6)
                                .shadow(color: (privacy.isMicMuted ? Color.red : Color.orange).opacity(0.8), radius: 2)
                        }
                        .padding(.horizontal, 6)
                        .padding(.vertical, 3.5)
                        .background(Color.white.opacity(0.12))
                        .clipShape(Capsule())
                    }
                    .buttonStyle(PlainButtonStyle())
                } else if privacy.isCameraInUse {
                    // Camera Spy Indicator: Green Dot
                    ZStack {
                        Circle()
                            .fill(Color.green)
                            .frame(width: 17, height: 17)
                            .shadow(color: Color.green.opacity(0.6), radius: 3)
                        Image(systemName: "video.fill")
                            .font(.system(size: 8, weight: .bold))
                            .foregroundColor(.black)
                    }
                } else if privacy.isMicInUse {
                    // Microphone Spy Indicator: Orange/Red Dot
                    Button(action: {
                        privacy.toggleMute()
                    }) {
                        ZStack {
                            Circle()
                                .fill(privacy.isMicMuted ? Color.red : Color.orange)
                                .frame(width: 17, height: 17)
                                .shadow(color: (privacy.isMicMuted ? Color.red : Color.orange).opacity(0.6), radius: 3)
                            Image(systemName: privacy.isMicMuted ? "mic.slash.fill" : "mic.fill")
                                .font(.system(size: 8.5, weight: .bold))
                                .foregroundColor(.white)
                        }
                    }
                    .buttonStyle(PlainButtonStyle())
                } else if let dl = transfer.primaryTransfer {
                    // Live Download / AirDrop Progress Ring
                    ZStack {
                        Circle()
                            .stroke(downloadColor.opacity(0.25), lineWidth: 3.5)
                        
                        Circle()
                            .trim(from: 0, to: CGFloat(dl.progress))
                            .stroke(
                                downloadColor,
                                style: StrokeStyle(lineWidth: 3.5, lineCap: .round)
                            )
                            .rotationEffect(.degrees(-90))
                            .animation(.linear(duration: 0.4), value: dl.progress)
                        
                        Image(systemName: dl.isAirDrop ? "airdrop" : "arrow.down")
                            .font(.system(size: 7.5, weight: .bold))
                            .foregroundColor(downloadColor)
                    }
                    .frame(width: 17, height: 17)
                } else if content.showsWaiting {
                    // Priority among the shared slots: waiting for you > timer > pet.
                    // Only this pill reacts to a click (opens Claude); the rest of the notch keeps expanding.
                    Button(action: { agents.openClaude() }) {
                        HStack(spacing: 3) {
                            Image(systemName: "exclamationmark.bubble.fill")
                                .font(.system(size: 9.5, weight: .bold))
                            Text("\(agents.waitingCount)")
                                .font(.system(size: 9.5, weight: .bold, design: .rounded))
                                .monospacedDigit()
                        }
                        .foregroundColor(.orange)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 3)
                        .background(Capsule().fill(Color.orange.opacity(0.22)))
                    }
                    .buttonStyle(PlainButtonStyle())
                    .help("Buka Claude")
                    .accessibilityLabel("\(agents.waitingCount) sesi Claude butuh kamu. Buka Claude")
                } else if content.showsTimer {
                    HStack(spacing: 4) {
                        ZStack {
                            Circle()
                                .stroke(ringColor.opacity(0.22), lineWidth: 3)
                            Circle()
                                .trim(from: 0, to: CGFloat(progressValue))
                                .stroke(
                                    ringColor,
                                    style: StrokeStyle(lineWidth: 3, lineCap: .round)
                                )
                                .rotationEffect(.degrees(-90))
                        }
                        .frame(width: 14, height: 14)
                        
                        Text(pomodoro.formattedTime)
                            .font(.system(size: 9.5, weight: .bold, design: .rounded))
                            .foregroundColor(ringColor)
                            .monospacedDigit()
                            .fixedSize()
                    }
                } else if content.showsClaude {
                    HStack(spacing: 3) {
                        if !characters.isEmpty {
                            PetView(kind: .couple, mood: PetMoods.claude(), lively: false, profiles: characters)
                                .frame(width: characters.count == 2 ? 29 : 14, height: 22)
                        } else {
                            PetView(kind: .claude, mood: PetMoods.claude(), lively: false)
                                .frame(width: 20, height: 15)
                        }
                        if let left = ai.claudeFiveHour { petPercent(left) }
                    }
                } else {
                    ZStack {
                        // Track
                        Circle()
                            .stroke(ringColor.opacity(0.22), lineWidth: 3.5)
                        
                        // Progress Stroke
                        Circle()
                            .trim(from: 0, to: CGFloat(progressValue))
                            .stroke(
                                ringColor,
                                style: StrokeStyle(lineWidth: 3.5, lineCap: .round)
                            )
                            .rotationEffect(.degrees(-90))
                            .animation(.linear(duration: 0.5), value: progressValue)
                    }
                    .frame(width: 17, height: 17)
                }
            }
            .frame(width: layout.left, alignment: .leading)
            .padding(.leading, CompactLayout.edgePadding)
            .padding(.trailing, balanced ? max(0, layout.right - layout.left) : 0)
            
            Spacer(minLength: gap)
            
            // MARK: - Center: Dead-Center Balanced Clock
            if let line = content.lyricLine {
                Text(line)
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .foregroundColor(.white)
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .frame(maxWidth: .infinity)
                    .id(line)
                    .transition(.opacity)
                    .animation(.easeInOut(duration: 0.2), value: line)
                    .accessibilityLabel("Lirik: \(line)")
            } else {
                Text(currentTime.isEmpty ? Self.timeFormatter.string(from: Date()) : currentTime)
                    .font(.system(size: 15, weight: .bold, design: .rounded))
                    .foregroundColor(.white)
                    .monospacedDigit()
                    .fixedSize(horizontal: balanced || content.agendaEvent != nil, vertical: false)
            }
            
            Spacer(minLength: gap)
            
            // MARK: - Right: Imminent Meeting OR Live Download OR Active Privacy App OR Waveform
            HStack {
                if let meeting = calendar.nextMeeting, meeting.isImminent {
                    HStack(spacing: 4) {
                        Circle()
                            .fill(meeting.isOngoing ? Color.orange : Color.green)
                            .frame(width: 5, height: 5)
                        Text("\(meeting.platform.shortName) \(meeting.compactLabel())")
                            .font(.system(size: 9, weight: .bold, design: .rounded))
                            .foregroundColor(.white)
                            .lineLimit(1)
                    }
                } else if let dl = transfer.primaryTransfer {
                    HStack(spacing: 3) {
                        Image(systemName: dl.isAirDrop ? "airdrop" : "arrow.down.circle.fill")
                            .font(.system(size: 8.5, weight: .bold))
                            .foregroundColor(downloadColor)
                        Text("\(dl.percentageString) · \(dl.speedString)")
                            .font(.system(size: 9, weight: .bold, design: .rounded))
                            .foregroundColor(.white)
                            .lineLimit(1)
                    }
                } else if privacy.isCameraInUse || privacy.isMicInUse {
                    HStack(spacing: 3.5) {
                        Circle()
                            .fill(privacy.isCameraInUse ? Color.green : (privacy.isMicMuted ? Color.red : Color.orange))
                            .frame(width: 5, height: 5)
                        Text(privacy.activeAppName)
                            .font(.system(size: 9, weight: .bold, design: .rounded))
                            .foregroundColor(.white.opacity(0.95))
                            .lineLimit(1)
                    }
                } else if media.isPlaying {
                    WaveformView(
                        isPlaying: true,
                        color: .white,
                        barCount: 4,
                        maxHeight: 15
                    )
                } else if let event = content.agendaEvent {
                    HStack(spacing: 3) {
                        Text(event.title).lineLimit(1)
                        Text(AgendaDay.time(event.start)).monospacedDigit().lineLimit(1).layoutPriority(1)
                    }
                    .font(.system(size: 9, weight: .bold, design: .rounded))
                    .foregroundColor(.white)
                    .accessibilityLabel("\(event.title), pukul \(AgendaDay.time(event.start))")
                } else if market.showTickerInCompactNotch, let item = market.pinnedItem {
                    HStack(spacing: 3) {
                        Circle()
                            .fill(item.isPositive ? Color.green : Color.red)
                            .frame(width: 5, height: 5)
                        Text(item.priceString)
                            .font(.system(size: 9, weight: .bold, design: .monospaced))
                            .foregroundColor(.white.opacity(0.9))
                            .lineLimit(1)
                    }
                } else if network.showInCompactNotch {
                    HStack(spacing: 3) {
                        Circle()
                            .fill(pingColor)
                            .frame(width: 5, height: 5)
                        Text(network.downloadSpeedString)
                            .font(.system(size: 9, weight: .bold, design: .monospaced))
                            .foregroundColor(.white.opacity(0.85))
                            .lineLimit(1)
                    }
                } else if let dailyBadge = daily.compactBadgeText {
                    HStack(spacing: 3) {
                        Image(systemName: daily.showPrayerTimes ? "moon.stars.fill" : (daily.weather?.iconName ?? "sun.max.fill"))
                            .font(.system(size: 8.5, weight: .semibold))
                            .foregroundColor(daily.showPrayerTimes ? .mint : .yellow)
                        Text(dailyBadge)
                            .font(.system(size: 9, weight: .bold, design: .rounded))
                            .foregroundColor(.white.opacity(0.9))
                            .lineLimit(1)
                    }
                } else if (state.showAIPetsInCompactNotch && !profile.hidesCompactAI), let left = ai.codexFiveHour {
                    HStack(spacing: 3) {
                        petPercent(left)
                        PetView(kind: .codex, mood: PetMoods.codex(), lively: false)
                            .frame(width: 20, height: 15)
                    }
                } else {
                    WaveformView(
                        isPlaying: false,
                        color: .white,
                        barCount: 4,
                        maxHeight: 15
                    )
                }
            }
            .frame(width: layout.right, alignment: .trailing)
            .padding(.trailing, CompactLayout.edgePadding)
            .padding(.leading, balanced ? max(0, layout.left - layout.right) : 0)
        }
    }
    
    private func setupCallTimer(for call: ActiveCallState?) {
        callTimer?.cancel()
        guard let call = call else {
            callDurationSeconds = 0
            return
        }
        let elapsed = Int(Date().timeIntervalSince(call.startDate))
        callDurationSeconds = max(0, elapsed)
        callTimer = Timer.publish(every: 1.0, on: .main, in: .common)
            .autoconnect()
            .sink { _ in
                let current = Int(Date().timeIntervalSince(call.startDate))
                self.callDurationSeconds = max(0, current)
            }
    }
    
    /// Synchronizes clock ticks to minute boundaries, reducing wakeups from 60x/min to 1x/min
    private func startMinuteSynchronizedClock() {
        currentTime = Self.timeFormatter.string(from: Date())
        
        let now = Date()
        let calendar = Calendar.current
        let seconds = calendar.component(.second, from: now)
        let nanoseconds = calendar.component(.nanosecond, from: now)
        let delay = Double(60 - seconds) - (Double(nanoseconds) / 1_000_000_000.0) + 0.1
        
        clockTimer?.cancel()
        clockTimer = Just(())
            .delay(for: .seconds(max(0.5, delay)), scheduler: RunLoop.main)
            .sink { [self] _ in
                self.currentTime = Self.timeFormatter.string(from: Date())
                // Repeat exactly once per minute with power-saving tolerance
                self.clockTimer = Timer.publish(every: 60.0, tolerance: 0.5, on: .main, in: .common)
                    .autoconnect()
                    .sink { _ in
                        self.currentTime = Self.timeFormatter.string(from: Date())
                    }
            }
    }
}
