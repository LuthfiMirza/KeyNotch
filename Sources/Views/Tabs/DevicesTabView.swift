import SwiftUI
import IOBluetooth

public struct DevicesTabView: View {
    @ObservedObject var battery = BatteryService.shared
    @ObservedObject var bluetooth = BluetoothService.shared
    @ObservedObject var audio = AudioDeviceService.shared
    @State private var audioMode: Int = 0 // 0 = Output, 1 = Input
    
    public init() {}
    
    public var body: some View {
        VStack(spacing: 9) {
            // MARK: - Row 1: Compact Mac Power & Battery Card
            macBatteryBar
            
            // MARK: - Row 2: 1-Click Audio Output / Input Switcher
            audioSwitcherSection
            
            // MARK: - Row 3: Real Bluetooth Peripherals (Zero Dummy Data)
            peripheralsSection
        }
        .padding(.horizontal, 14)
        .padding(.top, 2)
        .padding(.bottom, 6)
        .onAppear {
            audio.refreshDevices()
            bluetooth.refreshPeripherals()
        }
    }
    
    // MARK: - Row 1: Compact Mac Battery Bar
    
    private var macBatteryBar: some View {
        HStack(spacing: 10) {
            ZStack {
                Circle()
                    .stroke(Color.white.opacity(0.12), lineWidth: 3)
                
                Circle()
                    .trim(from: 0, to: CGFloat(battery.batteryPercentage) / 100.0)
                    .stroke(
                        battery.isCharging ? Color.green : (battery.batteryPercentage <= 20 ? Color.red : Color.blue),
                        style: StrokeStyle(lineWidth: 3, lineCap: .round)
                    )
                    .rotationEffect(.degrees(-90))
                
                Image(systemName: battery.isCharging || battery.isConnectedToAC ? "bolt.fill" : "laptopcomputer")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundColor(battery.isCharging ? .green : .white)
            }
            .frame(width: 26, height: 26)
            
            HStack(spacing: 6) {
                Text("MacBook")
                    .font(.system(size: 11.5, weight: .bold))
                    .foregroundColor(.white)
                
                if battery.isCharging {
                    Text("MENGISI")
                        .font(.system(size: 8, weight: .heavy, design: .rounded))
                        .foregroundColor(.black)
                        .padding(.horizontal, 5)
                        .padding(.vertical, 1)
                        .background(Color.green)
                        .clipShape(Capsule())
                } else {
                    Text(battery.powerSourceState)
                        .font(.system(size: 10))
                        .foregroundColor(.white.opacity(0.5))
                }
            }
            
            Spacer()
            
            Text("\(battery.batteryPercentage)%")
                .font(.system(size: 14, weight: .bold, design: .rounded))
                .foregroundColor(.white)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(Color.white.opacity(0.07))
        .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
    }
    
    // MARK: - Row 2: 1-Click Audio Output & Input Switcher
    
    private var audioSwitcherSection: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 6) {
                HStack(spacing: 2) {
                    modeChip(title: "Keluaran", icon: "speaker.wave.2.fill", selected: audioMode == 0) {
                        audioMode = 0
                    }
                    modeChip(title: "Mik", icon: "mic.fill", selected: audioMode == 1) {
                        audioMode = 1
                    }
                }
                .padding(2)
                .background(Color.white.opacity(0.06))
                .clipShape(Capsule())
                
                Spacer()
                
                let activeName = audioMode == 0
                    ? audio.outputDevices.first(where: { $0.id == audio.defaultOutputID })?.name
                    : audio.inputDevices.first(where: { $0.id == audio.defaultInputID })?.name
                if let activeName = activeName {
                    Text(activeName)
                        .font(.system(size: 9.5, weight: .medium))
                        .foregroundColor(.cyan.opacity(0.9))
                        .lineLimit(1)
                }
            }
            
            let devices = audioMode == 0 ? audio.outputDevices : audio.inputDevices
            let activeID = audioMode == 0 ? audio.defaultOutputID : audio.defaultInputID
            
            if devices.isEmpty {
                Text("Tidak ada perangkat audio")
                    .font(.system(size: 10))
                    .foregroundColor(.white.opacity(0.4))
                    .padding(.vertical, 4)
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(devices) { device in
                            let isSelected = device.id == activeID
                            Button(action: {
                                if audioMode == 0 {
                                    audio.setDefaultOutput(device)
                                } else {
                                    audio.setDefaultInput(device)
                                }
                            }) {
                                HStack(spacing: 5) {
                                    Image(systemName: device.iconName)
                                        .font(.system(size: 10, weight: .semibold))
                                        .foregroundColor(isSelected ? .black : .white.opacity(0.75))
                                    
                                    Text(device.name)
                                        .font(.system(size: 10.5, weight: isSelected ? .bold : .medium))
                                        .foregroundColor(isSelected ? .black : .white.opacity(0.88))
                                        .lineLimit(1)
                                }
                                .padding(.horizontal, 9)
                                .padding(.vertical, 6)
                                .background(isSelected ? Color.cyan : Color.white.opacity(0.08))
                                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                            }
                            .buttonStyle(PlainButtonStyle())
                        }
                    }
                }
            }
        }
    }
    
    private func modeChip(title: String, icon: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 4) {
                Image(systemName: icon)
                    .font(.system(size: 8.5, weight: .semibold))
                Text(title)
                    .font(.system(size: 9.5, weight: .semibold))
            }
            .foregroundColor(selected ? .white : .white.opacity(0.5))
            .padding(.horizontal, 7)
            .padding(.vertical, 3)
            .background(selected ? Color.white.opacity(0.16) : Color.clear)
            .clipShape(Capsule())
        }
        .buttonStyle(PlainButtonStyle())
    }
    
    // MARK: - Row 3: Real Bluetooth Peripherals
    
    private var peripheralsSection: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack {
                Text("Perangkat Bluetooth")
                    .font(.system(size: 10.5, weight: .bold))
                    .foregroundColor(.white.opacity(0.6))
                
                Spacer()
                
                Text("\(bluetooth.connectedDevices.count) terhubung")
                    .font(.system(size: 9.5, weight: .semibold))
                    .foregroundColor(bluetooth.connectedDevices.isEmpty ? .white.opacity(0.35) : .green.opacity(0.85))
                
                Button(action: {
                    bluetooth.refreshPeripherals()
                }) {
                    Image(systemName: "arrow.clockwise")
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundColor(.white.opacity(0.5))
                }
                .buttonStyle(PlainButtonStyle())
                .help("Muat ulang perangkat Bluetooth")
            }
            .padding(.horizontal, 2)
            
            if bluetooth.peripherals.isEmpty {
                HStack(spacing: 8) {
                    Image(systemName: "wave.3.forward.circle")
                        .font(.system(size: 13))
                        .foregroundColor(.white.opacity(0.3))
                    Text("Belum ada perangkat Bluetooth terpasang")
                        .font(.system(size: 10.5))
                        .foregroundColor(.white.opacity(0.45))
                    Spacer()
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 10)
                .background(Color.white.opacity(0.05))
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(bluetooth.peripherals) { device in
                            peripheralPill(device)
                        }
                    }
                }
            }
        }
    }
    
    private func peripheralPill(_ device: BluetoothPeripheral) -> some View {
        let isBusy = bluetooth.busyDeviceID == device.id
        return Button(action: {
            bluetooth.toggleConnection(for: device)
        }) {
            HStack(spacing: 8) {
                ZStack {
                    Circle()
                        .fill(device.isConnected ? Color.blue.opacity(0.24) : Color.white.opacity(0.08))
                        .frame(width: 28, height: 28)
                    Image(systemName: device.iconName)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(device.isConnected ? .blue : .white.opacity(0.5))
                }
                
                VStack(alignment: .leading, spacing: 1) {
                    Text(device.name)
                        .font(.system(size: 11, weight: .bold))
                        .foregroundColor(device.isConnected ? .white : .white.opacity(0.75))
                        .lineLimit(1)
                    
                    if isBusy {
                        Text(device.isConnected ? "Memutuskan…" : "Menghubungkan…")
                            .font(.system(size: 9.5, weight: .medium))
                            .foregroundColor(.yellow)
                    } else if device.isConnected {
                        if let pct = device.batteryPercent {
                            Text("Terhubung · \(pct)%")
                                .font(.system(size: 9.5, weight: .medium))
                                .foregroundColor(pct <= 20 ? .orange : .green)
                        } else {
                            Text("Terhubung")
                                .font(.system(size: 9.5, weight: .medium))
                                .foregroundColor(.green)
                        }
                    } else {
                        Text("Hubungkan")
                            .font(.system(size: 9.5))
                            .foregroundColor(.white.opacity(0.42))
                    }
                }
                
                Circle()
                    .fill(device.isConnected ? Color.green : Color.white.opacity(0.18))
                    .frame(width: 6, height: 6)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .background(device.isConnected ? Color.white.opacity(0.10) : Color.white.opacity(0.05))
            .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .stroke(device.isConnected ? Color.blue.opacity(0.3) : Color.clear, lineWidth: 1)
            )
        }
        .buttonStyle(PlainButtonStyle())
        .disabled(isBusy)
    }
}
