import Cocoa
import IOBluetooth
import Combine

public struct BluetoothPeripheral: Identifiable, Equatable {
    public let id: String // Bluetooth MAC address string
    public let name: String
    public let isConnected: Bool
    public let batteryPercent: Int?
    public let iconName: String
    
    public init(id: String, name: String, isConnected: Bool, batteryPercent: Int?, iconName: String) {
        self.id = id
        self.name = name
        self.isConnected = isConnected
        self.batteryPercent = batteryPercent
        self.iconName = iconName
    }
}

public final class BluetoothService: NSObject, ObservableObject {
    public static let shared = BluetoothService()
    
    @Published public var connectedDevices: [String] = []
    @Published public var peripherals: [BluetoothPeripheral] = []
    @Published public var busyDeviceID: String? = nil
    @Published public var showConnectHUD: Bool {
        didSet {
            UserDefaults.standard.set(showConnectHUD, forKey: "keynotch_bt_connect_hud")
        }
    }
    
    private var connectNotification: IOBluetoothUserNotification?
    private var disconnectNotifications: [IOBluetoothUserNotification] = []
    private let workQueue = DispatchQueue(label: "com.keynotch.bluetooth", qos: .utility)
    
    private override init() {
        self.showConnectHUD = UserDefaults.standard.object(forKey: "keynotch_bt_connect_hud") as? Bool ?? true
        super.init()
    }
    
    public func startMonitoring() {
        // Register for Bluetooth device connect events
        connectNotification = IOBluetoothDevice.register(
            forConnectNotifications: self,
            selector: #selector(deviceConnected(_:device:))
        )
        
        // Register disconnect for already paired & connected devices
        if let paired = IOBluetoothDevice.pairedDevices() as? [IOBluetoothDevice] {
            for dev in paired where dev.isConnected() {
                if let note = dev.register(forDisconnectNotification: self, selector: #selector(deviceDisconnected(_:device:))) {
                    disconnectNotifications.append(note)
                }
            }
        }
        
        refreshPeripherals()
    }
    
    public func refreshPeripherals() {
        workQueue.async { [weak self] in
            guard let self = self else { return }
            let batteryMap = self.readRealBatteryMapFromIOReg()
            
            let paired = (IOBluetoothDevice.pairedDevices() as? [IOBluetoothDevice]) ?? []
            var list: [BluetoothPeripheral] = []
            var connectedNames: [String] = []
            
            for dev in paired {
                guard let name = dev.nameOrAddress, !name.isEmpty else { continue }
                let addr = dev.addressString ?? name
                let connected = dev.isConnected()
                let normalizedAddr = addr.lowercased().replacingOccurrences(of: ":", with: "-")
                
                var battery: Int? = nil
                if connected {
                    connectedNames.append(name)
                    battery = batteryMap[normalizedAddr] ?? batteryMap[name.lowercased()]
                }
                
                let item = BluetoothPeripheral(
                    id: addr,
                    name: name,
                    isConnected: connected,
                    batteryPercent: battery,
                    iconName: Self.deduceDeviceIcon(name)
                )
                list.append(item)
            }
            
            // Sort: connected first, then alphabetically
            list.sort { lhs, rhs in
                if lhs.isConnected != rhs.isConnected {
                    return lhs.isConnected && !rhs.isConnected
                }
                return lhs.name.localizedCaseInsensitiveCompare(rhs.name) == .orderedAscending
            }
            
            DispatchQueue.main.async {
                self.peripherals = list
                self.connectedDevices = connectedNames
            }
        }
    }
    
    public func toggleConnection(for peripheral: BluetoothPeripheral) {
        guard busyDeviceID == nil else { return }
        busyDeviceID = peripheral.id
        
        workQueue.async { [weak self] in
            guard let self = self else { return }
            let paired = (IOBluetoothDevice.pairedDevices() as? [IOBluetoothDevice]) ?? []
            guard let target = paired.first(where: { ($0.addressString ?? $0.nameOrAddress) == peripheral.id }) else {
                DispatchQueue.main.async { self.busyDeviceID = nil }
                return
            }
            
            let wasConnected = target.isConnected()
            if wasConnected {
                target.closeConnection()
            } else {
                target.openConnection()
            }
            
            // Wait briefly for IOBluetooth state transition
            Thread.sleep(forTimeInterval: 0.45)
            
            DispatchQueue.main.async {
                self.busyDeviceID = nil
                self.refreshPeripherals()
                
                let nowConnected = target.isConnected()
                IslandState.shared.triggerHUD(
                    HUDPayload(
                        type: .custom,
                        title: peripheral.name,
                        subtitle: nowConnected ? "Connected" : (wasConnected ? "Disconnected" : "Could not connect"),
                        iconName: peripheral.iconName,
                        isSuccess: nowConnected || wasConnected
                    ),
                    duration: 1.8
                )
            }
        }
    }
    
    @objc private func deviceConnected(_ notification: IOBluetoothUserNotification, device: IOBluetoothDevice) {
        guard let name = device.nameOrAddress, !name.isEmpty else { return }
        
        if let note = device.register(forDisconnectNotification: self, selector: #selector(self.deviceDisconnected(_:device:))) {
            self.disconnectNotifications.append(note)
        }
        
        workQueue.async { [weak self] in
            guard let self = self else { return }
            let batteryMap = self.readRealBatteryMapFromIOReg()
            let addr = (device.addressString ?? "").lowercased().replacingOccurrences(of: ":", with: "-")
            let realBattery = batteryMap[addr] ?? batteryMap[name.lowercased()]
            let badgeIcon = Self.deduceDeviceIcon(name)
            
            DispatchQueue.main.async {
                self.refreshPeripherals()
                guard self.showConnectHUD else { return }
                
                let subtitle = realBattery.map { "Connected · \($0)%" } ?? "Connected"
                let value = realBattery.map { Float($0) / 100.0 }
                
                IslandState.shared.triggerHUD(
                    HUDPayload(
                        type: .bluetooth,
                        title: name,
                        subtitle: subtitle,
                        iconName: "bluetooth",
                        value: value,
                        rightDetail: nil,
                        customBadgeIcon: badgeIcon,
                        isSuccess: true
                    ),
                    duration: 3.5
                )
            }
        }
    }
    
    @objc private func deviceDisconnected(_ notification: IOBluetoothUserNotification, device: IOBluetoothDevice) {
        DispatchQueue.main.async { [weak self] in
            self?.refreshPeripherals()
        }
    }
    
    // MARK: - Real Battery Lookup via ioreg (Zero-Dependency Native macOS)
    
    private func readRealBatteryMapFromIOReg() -> [String: Int] {
        var result: [String: Int] = [:]
        
        let task = Process()
        task.executableURL = URL(fileURLWithPath: "/usr/sbin/ioreg")
        task.arguments = ["-r", "-k", "BatteryPercent", "-l"]
        let pipe = Pipe()
        task.standardOutput = pipe
        task.standardError = Pipe()
        
        do {
            try task.run()
            task.waitUntilExit()
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            guard let output = String(data: data, encoding: .utf8) else { return result }
            
            // Split into per-device registry blocks
            let blocks = output.components(separatedBy: "+-o ")
            for block in blocks {
                guard let percent = extractIntValue(key: "BatteryPercent", from: block),
                      percent >= 0 && percent <= 100 else { continue }
                
                if let addr = extractStringValue(key: "DeviceAddress", from: block) {
                    let normalized = addr.lowercased().replacingOccurrences(of: ":", with: "-")
                    result[normalized] = percent
                }
                if let product = extractStringValue(key: "Product", from: block) {
                    result[product.lowercased()] = percent
                }
            }
        } catch {
            // Silently ignore if ioreg unavailable
        }
        
        return result
    }
    
    private func extractIntValue(key: String, from block: String) -> Int? {
        let pattern = "\"\(key)\"\\s*=\\s*([0-9]+)"
        guard let regex = try? NSRegularExpression(pattern: pattern),
              let match = regex.firstMatch(in: block, range: NSRange(block.startIndex..., in: block)),
              let range = Range(match.range(at: 1), in: block) else { return nil }
        return Int(block[range])
    }
    
    private func extractStringValue(key: String, from block: String) -> String? {
        let pattern = "\"\(key)\"\\s*=\\s*\"([^\"]+)\""
        guard let regex = try? NSRegularExpression(pattern: pattern),
              let match = regex.firstMatch(in: block, range: NSRange(block.startIndex..., in: block)),
              let range = Range(match.range(at: 1), in: block) else { return nil }
        return String(block[range])
    }
    
    public static func deduceDeviceIcon(_ name: String) -> String {
        let lower = name.lowercased()
        if lower.contains("airpod") {
            return "airpodspro"
        } else if lower.contains("bud") || lower.contains("headphone") || lower.contains("beat") || lower.contains("wh-") || lower.contains("wf-") || lower.contains("bose") || lower.contains("sony") || lower.contains("audio") {
            return "headphones"
        } else if lower.contains("keyboard") || lower.contains("keychron") {
            return "keyboard"
        } else if lower.contains("mouse") || lower.contains("trackpad") || lower.contains("magic mouse") {
            return "magicmouse"
        }
        return "wave.3.forward"
    }
    
    public func triggerTestBluetoothHUD(name: String = "AirBuds Pro", battery: Int = 70) {
        IslandState.shared.triggerHUD(
            HUDPayload(
                type: .bluetooth,
                title: name,
                subtitle: "Connected · \(battery)%",
                iconName: "bluetooth",
                value: Float(battery) / 100.0,
                rightDetail: nil,
                customBadgeIcon: "headphones",
                isSuccess: true
            ),
            duration: 3.5
        )
    }
}
