import SwiftUI
import CoreWLAN

public struct ControlsMediaTabView: View {
    @ObservedObject var telemetry = SystemTelemetryService.shared
    @ObservedObject var battery = BatteryService.shared
    @ObservedObject var caffeinate = CaffeinateService.shared
    @ObservedObject var hud = HUDInterceptorService.shared
    @ObservedObject var pomodoro = PomodoroService.shared
    @ObservedObject var bluetooth = BluetoothService.shared
    @ObservedObject var brightness = BrightnessService.shared
    @ObservedObject var privacy = PrivacyGuardService.shared
    @ObservedObject var network = NetworkMonitorService.shared
    @ObservedObject var camera = CameraPreviewService.shared
    @ObservedObject var state = IslandState.shared
    
    @State private var wifiName: String = "Wi-Fi"
    @State private var isWifiOn: Bool = true
    @State private var isBluetoothOn: Bool = true
    @State private var isMirrorActive: Bool = false
    @State private var activeSliderMode: SliderMode = .volume
    
    private var pingColor: Color {
        switch network.pingQuality {
        case .excellent, .good: return .green
        case .fair: return .yellow
        case .poor: return .red
        case .unknown: return .gray
        }
    }
    
    public enum SliderMode {
        case volume
        case brightness
    }
    
    public init() {}
    
    public var body: some View {
        Group {
            if isMirrorActive {
                quickMirrorView
            } else {
                VStack(spacing: 10) {
                    // MARK: - Privacy Spy Guard Alert Banner (if Camera or Mic active)
                    if privacy.isCameraInUse || privacy.isMicInUse {
                        privacyAlertBanner
                    }
                    
                    // MARK: - Row 1: Wi-Fi & Bluetooth (2 Large Cards)
                    networkRow
                    
                    // MARK: - Row 2: Mirror, OCR, Awake, Timer (4 Quick Action Cards)
                    togglesRow
                    
                    // MARK: - Row 3: CPU & RAM Telemetry Bar
                    telemetryRow
                    
                    // MARK: - Row 4: Full-Width Capsule Slider (Volume / Brightness)
                    sliderRow
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, (privacy.isCameraInUse || privacy.isMicInUse) && !isMirrorActive ? 2 : 6)
        .padding(.bottom, 8)
        .onAppear {
            refreshWiFi()
            brightness.readCurrentBrightness()
            hud.readCurrentVolume()
            network.sampleNetwork()
        }
        .onDisappear {
            stopMirrorIfNeeded()
        }
        .onChange(of: state.isExpanded) { expanded in
            if !expanded {
                stopMirrorIfNeeded()
            }
        }
    }
    
    private func stopMirrorIfNeeded() {
        if isMirrorActive {
            isMirrorActive = false
            camera.stop()
        }
    }
    
    private var quickMirrorView: some View {
        ZStack(alignment: .topTrailing) {
            ZStack {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(Color.black)
                
                if camera.isAuthorized {
                    CameraPreviewView()
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                } else {
                    VStack(spacing: 6) {
                        Image(systemName: "video.slash.fill")
                            .font(.system(size: 20))
                            .foregroundColor(.white.opacity(0.45))
                        Text("Izin kamera diperlukan")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundColor(.white.opacity(0.65))
                        Button("Buka Pengaturan Kamera") {
                            LaunchAtLoginService.shared.openSystemSettings(.camera)
                        }
                        .font(.system(size: 10.5, weight: .semibold))
                        .buttonStyle(PlainButtonStyle())
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(Color.white.opacity(0.14))
                        .clipShape(Capsule())
                    }
                }
            }
            .frame(maxWidth: .infinity)
            .frame(height: 196)
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(Color.white.opacity(0.14), lineWidth: 1)
            )
            
            HStack(spacing: 6) {
                HStack(spacing: 4) {
                    Circle()
                        .fill(Color.green)
                        .frame(width: 6, height: 6)
                    Text("Cek cermin")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundColor(.white)
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(Color.black.opacity(0.6))
                .clipShape(Capsule())
                
                Button(action: {
                    withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) {
                        stopMirrorIfNeeded()
                    }
                }) {
                    HStack(spacing: 3) {
                        Image(systemName: "xmark")
                            .font(.system(size: 9, weight: .bold))
                        Text("Selesai")
                            .font(.system(size: 10, weight: .bold))
                    }
                    .foregroundColor(.black)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 4)
                    .background(Color.white)
                    .clipShape(Capsule())
                }
                .buttonStyle(PlainButtonStyle())
            }
            .padding(10)
        }
    }
    
    // MARK: - Row 1: Wi-Fi & Bluetooth (2 Large Squircle Cards)
    
    private var networkRow: some View {
        HStack(spacing: 12) {
            // Wi-Fi Card
            Button(action: {
                refreshWiFi()
                network.sampleNetwork()
            }) {
                HStack(spacing: 10) {
                    ZStack {
                        Circle()
                            .fill(isWifiOn ? Color.blue : Color.white.opacity(0.15))
                            .frame(width: 36, height: 36)
                        Image(systemName: "wifi")
                            .font(.system(size: 16, weight: .bold))
                            .foregroundColor(.white)
                    }
                    
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Wi-Fi")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundColor(.white)
                        Text(wifiName)
                            .font(.system(size: 11, weight: .regular))
                            .foregroundColor(.white.opacity(0.65))
                            .lineLimit(1)
                    }
                    
                    Spacer(minLength: 4)
                    
                    // Live Network Speed & Ping Quality Badge
                    VStack(alignment: .trailing, spacing: 2) {
                        HStack(spacing: 3) {
                            Circle()
                                .fill(pingColor)
                                .frame(width: 5, height: 5)
                            Text(network.pingString)
                                .font(.system(size: 10, weight: .bold, design: .monospaced))
                                .foregroundColor(.white.opacity(0.9))
                        }
                        HStack(spacing: 2) {
                            Image(systemName: "arrow.down")
                                .font(.system(size: 8, weight: .bold))
                                .foregroundColor(.green)
                            Text(network.downloadSpeedString)
                                .font(.system(size: 9.5, weight: .semibold, design: .monospaced))
                                .foregroundColor(.white.opacity(0.75))
                        }
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .frame(maxWidth: .infinity)
                .background(Color.white.opacity(0.08))
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            }
            .buttonStyle(PlainButtonStyle())
            
            // Bluetooth Card
            Button(action: {
                isBluetoothOn.toggle()
            }) {
                HStack(spacing: 12) {
                    ZStack {
                        Circle()
                            .fill(isBluetoothOn ? Color.blue : Color.white.opacity(0.15))
                            .frame(width: 36, height: 36)
                        Image(systemName: "wave.3.forward")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundColor(.white)
                    }
                    
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Bluetooth")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundColor(.white)
                        Text(bluetoothSubtitle)
                            .font(.system(size: 11, weight: .regular))
                            .foregroundColor(.white.opacity(0.65))
                            .lineLimit(1)
                    }
                    Spacer()
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .frame(maxWidth: .infinity)
                .background(Color.white.opacity(0.08))
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            }
            .buttonStyle(PlainButtonStyle())
        }
    }
    
    private var bluetoothSubtitle: String {
        if !isBluetoothOn { return "Mati" }
        if let first = bluetooth.connectedDevices.first {
            return first
        }
        return "Aktif"
    }
    
    // MARK: - Row 2: Focus, Awake, Timer (3 Medium Squircle Cards)
    
    private var togglesRow: some View {
        HStack(spacing: 8) {
            // Quick Mirror Check Card
            Button(action: {
                withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) {
                    isMirrorActive = true
                }
                camera.start()
            }) {
                HStack(spacing: 7) {
                    ZStack {
                        Circle()
                            .fill(Color.purple.opacity(0.85))
                            .frame(width: 28, height: 28)
                        Image(systemName: "camera.viewfinder")
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundColor(.white)
                    }
                    
                    VStack(alignment: .leading, spacing: 1) {
                        Text("Cermin")
                            .font(.system(size: 11.5, weight: .bold))
                            .foregroundColor(.white)
                        Text("Cek")
                            .font(.system(size: 9.5, weight: .medium))
                            .foregroundColor(.white.opacity(0.55))
                    }
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 9)
                .padding(.vertical, 8)
                .frame(maxWidth: .infinity)
                .background(Color.white.opacity(0.08))
                .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
            }
            .buttonStyle(PlainButtonStyle())
            .help("Cek tampilan kamera sebelum meeting")
            
            // 1-Click Screen OCR Card
            Button(action: {
                FileConverterService.shared.captureScreenAndOCR()
            }) {
                HStack(spacing: 7) {
                    ZStack {
                        Circle()
                            .fill(Color.cyan.opacity(0.85))
                            .frame(width: 28, height: 28)
                        Image(systemName: "text.viewfinder")
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundColor(.black)
                    }
                    
                    VStack(alignment: .leading, spacing: 1) {
                        Text("OCR")
                            .font(.system(size: 11.5, weight: .bold))
                            .foregroundColor(.white)
                        Text("⌥⇧O")
                            .font(.system(size: 9.5, weight: .medium))
                            .foregroundColor(.white.opacity(0.55))
                    }
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 9)
                .padding(.vertical, 8)
                .frame(maxWidth: .infinity)
                .background(Color.white.opacity(0.08))
                .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
            }
            .buttonStyle(PlainButtonStyle())
            .help("Pilih area layar lalu salin teksnya (Option+Shift+O)")
            
            // Awake Card (Caffeinate)
            Button(action: {
                caffeinate.toggle()
            }) {
                HStack(spacing: 7) {
                    ZStack {
                        Circle()
                            .fill(caffeinate.isCaffeinated ? Color.orange : Color.white.opacity(0.12))
                            .frame(width: 28, height: 28)
                        Image(systemName: "cup.and.saucer.fill")
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundColor(.white)
                    }
                    
                    VStack(alignment: .leading, spacing: 1) {
                        Text("Siaga")
                            .font(.system(size: 11.5, weight: .bold))
                            .foregroundColor(.white)
                        Text(caffeinate.isCaffeinated ? "Aktif" : "Mati")
                            .font(.system(size: 9.5, weight: .medium))
                            .foregroundColor(.white.opacity(0.55))
                    }
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 9)
                .padding(.vertical, 8)
                .frame(maxWidth: .infinity)
                .background(Color.white.opacity(0.08))
                .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
            }
            .buttonStyle(PlainButtonStyle())
            
            // Timer Card (Pomodoro / Quick Timer)
            Button(action: {
                pomodoro.toggle()
            }) {
                HStack(spacing: 7) {
                    ZStack {
                        Circle()
                            .fill(pomodoro.isRunning ? Color.green : Color.white.opacity(0.12))
                            .frame(width: 28, height: 28)
                        Image(systemName: "timer")
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundColor(.white)
                    }
                    
                    VStack(alignment: .leading, spacing: 1) {
                        Text("Timer")
                            .font(.system(size: 11.5, weight: .bold))
                            .foregroundColor(.white)
                        Text(pomodoro.isRunning ? pomodoro.formattedTime : "Mulai")
                            .font(.system(size: 9.5, weight: .medium))
                            .foregroundColor(.white.opacity(0.55))
                    }
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 9)
                .padding(.vertical, 8)
                .frame(maxWidth: .infinity)
                .background(Color.white.opacity(0.08))
                .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
            }
            .buttonStyle(PlainButtonStyle())
        }
    }
    
    // MARK: - Row 3: CPU, Network Speedometer, Ping Radar, Spy Guard & RAM Telemetry Bar
    
    private var telemetryRow: some View {
        HStack(spacing: 8) {
            // CPU Metric
            HStack(spacing: 6) {
                Image(systemName: "cpu")
                    .font(.system(size: 12.5, weight: .bold))
                    .foregroundColor(.green)
                Text("CPU")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(.white)
                Text(String(format: "%.0f%%", telemetry.cpuUsagePercent))
                    .font(.system(size: 12, weight: .bold, design: .rounded))
                    .foregroundColor(.white)
            }
            
            Spacer(minLength: 4)
            
            // Center Cluster: Live Network Speedometer + Ping Latency Radar + Spy Guard
            HStack(spacing: 5) {
                // Network Speedometer Pill (Download & Upload) - Click to toggle compact notch view
                Button(action: {
                    network.toggleShowInCompactNotch()
                }) {
                    HStack(spacing: 5) {
                        HStack(spacing: 2) {
                            Image(systemName: "arrow.down")
                                .font(.system(size: 8, weight: .bold))
                                .foregroundColor(.green)
                            Text(network.downloadSpeedString)
                                .font(.system(size: 9.5, weight: .semibold, design: .monospaced))
                                .foregroundColor(.white.opacity(0.9))
                        }
                        
                        HStack(spacing: 2) {
                            Image(systemName: "arrow.up")
                                .font(.system(size: 8, weight: .bold))
                                .foregroundColor(.cyan)
                            Text(network.uploadSpeedString)
                                .font(.system(size: 9.5, weight: .semibold, design: .monospaced))
                                .foregroundColor(.white.opacity(0.9))
                        }
                    }
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3.5)
                    .background(network.showInCompactNotch ? Color.cyan.opacity(0.18) : Color.white.opacity(0.06))
                    .overlay(
                        Capsule()
                            .stroke(network.showInCompactNotch ? Color.cyan.opacity(0.4) : Color.clear, lineWidth: 1)
                    )
                    .clipShape(Capsule())
                }
                .buttonStyle(PlainButtonStyle())
                .help(network.showInCompactNotch ? "Disematkan di notch ringkas (klik untuk melepas)" : "Klik untuk menyematkan kecepatan jaringan di notch ringkas")
                
                // Ping Radar Pill - Click to ping immediate refresh
                Button(action: {
                    network.sampleNetwork()
                }) {
                    HStack(spacing: 3.5) {
                        Circle()
                            .fill(pingColor)
                            .frame(width: 5, height: 5)
                        Text(network.pingString)
                            .font(.system(size: 9.5, weight: .semibold, design: .monospaced))
                            .foregroundColor(.white.opacity(0.9))
                    }
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3.5)
                    .background(Color.white.opacity(0.06))
                    .clipShape(Capsule())
                }
                .buttonStyle(PlainButtonStyle())
                .help("Klik untuk mengukur ulang latensi (TCP 1.1.1.1 / 8.8.8.8)")
                
                // Center Spy Guard Status / Test Pill
                Button(action: {
                    privacy.toggleSimulateSpyGuard()
                }) {
                    HStack(spacing: 3) {
                        Image(systemName: (privacy.isCameraInUse || privacy.isMicInUse) ? "shield.fill" : "shield")
                            .font(.system(size: 8.5, weight: .bold))
                        Text((privacy.isCameraInUse || privacy.isMicInUse) ? "Menjaga" : "Privasi")
                            .font(.system(size: 9.5, weight: .semibold))
                    }
                    .foregroundColor((privacy.isCameraInUse || privacy.isMicInUse) ? Color.green : Color.white.opacity(0.45))
                    .padding(.horizontal, 6)
                    .padding(.vertical, 3.5)
                    .background(Color.white.opacity(0.06))
                    .clipShape(Capsule())
                }
                .buttonStyle(PlainButtonStyle())
                .help("Klik untuk menguji penjaga privasi")
            }
            
            Spacer(minLength: 4)
            
            // RAM Metric
            HStack(spacing: 6) {
                Image(systemName: "memorychip")
                    .font(.system(size: 12.5, weight: .bold))
                    .foregroundColor(.blue)
                Text("RAM")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(.white)
                Text(String(format: "%.1f/%.0fGB", telemetry.usedRAMGB, telemetry.totalRAMGB))
                    .font(.system(size: 12, weight: .bold, design: .rounded))
                    .foregroundColor(.white)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 2)
    }
    
    // MARK: - Privacy Spy Guard Alert Banner
    private var privacyAlertBanner: some View {
        HStack(spacing: 9) {
            // Pulsing Dot Indicators
            HStack(spacing: 4) {
                if privacy.isCameraInUse {
                    Circle()
                        .fill(Color.green)
                        .frame(width: 8, height: 8)
                        .shadow(color: Color.green.opacity(0.8), radius: 3)
                }
                if privacy.isMicInUse {
                    Circle()
                        .fill(privacy.isMicMuted ? Color.red : Color.orange)
                        .frame(width: 8, height: 8)
                        .shadow(color: (privacy.isMicMuted ? Color.red : Color.orange).opacity(0.8), radius: 3)
                }
            }
            
            VStack(alignment: .leading, spacing: 2) {
                Text(privacy.activeAppName)
                    .font(.system(size: 11, weight: .bold))
                    .foregroundColor(.white)
                    .lineLimit(1)
                
                Text(privacyStatusText)
                    .font(.system(size: 9.5))
                    .foregroundColor(.white.opacity(0.65))
            }
            
            Spacer()
            
            // 1-Click Mute Mic
            if privacy.isMicInUse {
                Button(action: {
                    privacy.toggleMute()
                }) {
                    HStack(spacing: 4) {
                        Image(systemName: privacy.isMicMuted ? "mic.slash.fill" : "mic.fill")
                            .font(.system(size: 9, weight: .bold))
                        Text(privacy.isMicMuted ? "Aktifkan mik" : "Bisukan mik")
                            .font(.system(size: 10, weight: .bold))
                    }
                    .foregroundColor(.white)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 4)
                    .background(privacy.isMicMuted ? Color.red : Color.orange)
                    .clipShape(Capsule())
                    .shadow(color: (privacy.isMicMuted ? Color.red : Color.orange).opacity(0.4), radius: 3)
                }
                .buttonStyle(PlainButtonStyle())
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(Color.white.opacity(0.08))
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .stroke((privacy.isCameraInUse ? Color.green : Color.orange).opacity(0.35), lineWidth: 1)
                )
        )
    }
    
    private var privacyStatusText: String {
        if privacy.isCameraInUse && privacy.isMicInUse {
            return privacy.isMicMuted ? "Kamera aktif • Mik dibisukan" : "Kamera dan mikrofon aktif"
        } else if privacy.isCameraInUse {
            return "Kamera sedang merekam"
        } else {
            return privacy.isMicMuted ? "Masukan mikrofon dibisukan" : "Mikrofon sedang merekam suara"
        }
    }
    
    // MARK: - Row 4: Full-Width Capsule Slider
    
    private var sliderRow: some View {
        CapsuleSliderView(
            value: Binding(
                get: {
                    activeSliderMode == .volume ? hud.currentVolume : brightness.currentBrightness
                },
                set: { val in
                    if activeSliderMode == .volume {
                        hud.setSystemVolume(val)
                    } else {
                        brightness.setBrightness(val)
                    }
                }
            ),
            iconName: activeSliderMode == .volume ? "speaker.wave.2.fill" : "sun.max.fill"
        ) { newVal in
            if activeSliderMode == .volume {
                hud.setSystemVolume(newVal)
            } else {
                brightness.setBrightness(newVal)
            }
        }
        .frame(height: 38)
    }
    
    // MARK: - Helper Methods
    
    private func refreshWiFi() {
        if let interface = CWWiFiClient.shared().interface() {
            if let ssid = interface.ssid(), !ssid.isEmpty {
                self.wifiName = ssid
                self.isWifiOn = true
            } else {
                let p = interface.powerOn()
                self.isWifiOn = p
                self.wifiName = p ? "Wi-Fi aktif" : "Wi-Fi mati"
            }
        } else {
            self.wifiName = "Wi-Fi"
        }
    }
}
