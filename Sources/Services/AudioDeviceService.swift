import Cocoa
import CoreAudio
import AudioToolbox
import Combine

public struct AudioDeviceItem: Identifiable, Equatable {
    public let id: AudioDeviceID
    public let name: String
    public let iconName: String
    public let isOutput: Bool
    public let isInput: Bool
    
    public init(id: AudioDeviceID, name: String, iconName: String, isOutput: Bool, isInput: Bool) {
        self.id = id
        self.name = name
        self.iconName = iconName
        self.isOutput = isOutput
        self.isInput = isInput
    }
}

public final class AudioDeviceService: ObservableObject {
    public static let shared = AudioDeviceService()
    
    @Published public private(set) var outputDevices: [AudioDeviceItem] = []
    @Published public private(set) var inputDevices: [AudioDeviceItem] = []
    @Published public private(set) var defaultOutputID: AudioDeviceID = 0
    @Published public private(set) var defaultInputID: AudioDeviceID = 0
    
    private var devicesAddress = AudioObjectPropertyAddress(
        mSelector: kAudioHardwarePropertyDevices,
        mScope: kAudioObjectPropertyScopeGlobal,
        mElement: kAudioObjectPropertyElementMain
    )
    private var defaultOutputAddress = AudioObjectPropertyAddress(
        mSelector: kAudioHardwarePropertyDefaultOutputDevice,
        mScope: kAudioObjectPropertyScopeGlobal,
        mElement: kAudioObjectPropertyElementMain
    )
    private var defaultInputAddress = AudioObjectPropertyAddress(
        mSelector: kAudioHardwarePropertyDefaultInputDevice,
        mScope: kAudioObjectPropertyScopeGlobal,
        mElement: kAudioObjectPropertyElementMain
    )
    
    private var isObserving = false
    
    private init() {
        refreshDevices()
        startObserving()
    }
    
    public func startObserving() {
        guard !isObserving else { return }
        isObserving = true
        
        let systemID = AudioObjectID(kAudioObjectSystemObject)
        AudioObjectAddPropertyListenerBlock(systemID, &devicesAddress, DispatchQueue.main) { [weak self] _, _ in
            self?.refreshDevices()
        }
        AudioObjectAddPropertyListenerBlock(systemID, &defaultOutputAddress, DispatchQueue.main) { [weak self] _, _ in
            self?.refreshDefaultIDs()
        }
        AudioObjectAddPropertyListenerBlock(systemID, &defaultInputAddress, DispatchQueue.main) { [weak self] _, _ in
            self?.refreshDefaultIDs()
        }
    }
    
    public func refreshDevices() {
        let systemID = AudioObjectID(kAudioObjectSystemObject)
        var propertySize: UInt32 = 0
        var addr = devicesAddress
        guard AudioObjectGetPropertyDataSize(systemID, &addr, 0, nil, &propertySize) == noErr,
              propertySize > 0 else { return }
        
        let count = Int(propertySize) / MemoryLayout<AudioDeviceID>.size
        var ids = [AudioDeviceID](repeating: 0, count: count)
        guard AudioObjectGetPropertyData(systemID, &addr, 0, nil, &propertySize, &ids) == noErr else { return }
        
        var outputs: [AudioDeviceItem] = []
        var inputs: [AudioDeviceItem] = []
        
        for id in ids {
            guard let name = deviceName(id), !name.isEmpty else { continue }
            let hasOut = hasStreams(id, scope: kAudioDevicePropertyScopeOutput)
            let hasIn = hasStreams(id, scope: kAudioDevicePropertyScopeInput)
            guard hasOut || hasIn else { continue }
            
            let transport = transportType(id)
            if hasOut {
                let icon = iconForDevice(name: name, transport: transport, isInput: false)
                outputs.append(AudioDeviceItem(id: id, name: name, iconName: icon, isOutput: true, isInput: hasIn))
            }
            if hasIn {
                let icon = iconForDevice(name: name, transport: transport, isInput: true)
                inputs.append(AudioDeviceItem(id: id, name: name, iconName: icon, isOutput: hasOut, isInput: true))
            }
        }
        
        self.outputDevices = outputs
        self.inputDevices = inputs
        refreshDefaultIDs()
    }
    
    private func refreshDefaultIDs() {
        let systemID = AudioObjectID(kAudioObjectSystemObject)
        
        var outID = AudioDeviceID(0)
        var size = UInt32(MemoryLayout<AudioDeviceID>.size)
        var outAddr = defaultOutputAddress
        if AudioObjectGetPropertyData(systemID, &outAddr, 0, nil, &size, &outID) == noErr {
            self.defaultOutputID = outID
        }
        
        var inID = AudioDeviceID(0)
        size = UInt32(MemoryLayout<AudioDeviceID>.size)
        var inAddr = defaultInputAddress
        if AudioObjectGetPropertyData(systemID, &inAddr, 0, nil, &size, &inID) == noErr {
            self.defaultInputID = inID
        }
    }
    
    public func setDefaultOutput(_ device: AudioDeviceItem) {
        var devID = device.id
        let size = UInt32(MemoryLayout<AudioDeviceID>.size)
        var addr = defaultOutputAddress
        let status = AudioObjectSetPropertyData(
            AudioObjectID(kAudioObjectSystemObject),
            &addr,
            0,
            nil,
            size,
            &devID
        )
        
        // Also update system alerts output if possible
        var sysAddr = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDefaultSystemOutputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        _ = AudioObjectSetPropertyData(
            AudioObjectID(kAudioObjectSystemObject),
            &sysAddr,
            0,
            nil,
            size,
            &devID
        )
        
        if status == noErr {
            self.defaultOutputID = devID
            IslandState.shared.triggerHUD(
                HUDPayload(
                    type: .custom,
                    title: "Audio Output",
                    subtitle: device.name,
                    iconName: device.iconName,
                    isSuccess: true
                ),
                duration: 1.6
            )
        }
    }
    
    public func setDefaultInput(_ device: AudioDeviceItem) {
        var devID = device.id
        let size = UInt32(MemoryLayout<AudioDeviceID>.size)
        var addr = defaultInputAddress
        let status = AudioObjectSetPropertyData(
            AudioObjectID(kAudioObjectSystemObject),
            &addr,
            0,
            nil,
            size,
            &devID
        )
        
        if status == noErr {
            self.defaultInputID = devID
            IslandState.shared.triggerHUD(
                HUDPayload(
                    type: .custom,
                    title: "Microphone Input",
                    subtitle: device.name,
                    iconName: "mic.fill",
                    isSuccess: true
                ),
                duration: 1.6
            )
        }
    }
    
    // MARK: - CoreAudio Property Helpers
    
    private func deviceName(_ id: AudioDeviceID) -> String? {
        var addr = AudioObjectPropertyAddress(
            mSelector: kAudioObjectPropertyName,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        var cfName: Unmanaged<CFString>?
        var size = UInt32(MemoryLayout<Unmanaged<CFString>?>.size)
        guard AudioObjectGetPropertyData(id, &addr, 0, nil, &size, &cfName) == noErr,
              let name = cfName?.takeUnretainedValue() as String? else {
            return nil
        }
        return name
    }
    
    private func hasStreams(_ id: AudioDeviceID, scope: AudioObjectPropertyScope) -> Bool {
        var addr = AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyStreams,
            mScope: scope,
            mElement: kAudioObjectPropertyElementMain
        )
        var size: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(id, &addr, 0, nil, &size) == noErr else { return false }
        return size > 0
    }
    
    private func transportType(_ id: AudioDeviceID) -> UInt32 {
        var addr = AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyTransportType,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        var transport: UInt32 = 0
        var size = UInt32(MemoryLayout<UInt32>.size)
        guard AudioObjectGetPropertyData(id, &addr, 0, nil, &size, &transport) == noErr else { return 0 }
        return transport
    }
    
    private func iconForDevice(name: String, transport: UInt32, isInput: Bool) -> String {
        let lower = name.lowercased()
        if lower.contains("airpod") { return "airpodspro" }
        if lower.contains("headphone") || lower.contains("bud") || lower.contains("sony") || lower.contains("wh-") || lower.contains("bose") || lower.contains("beats") {
            return "headphones"
        }
        if isInput {
            return lower.contains("iphone") ? "iphone" : "mic.fill"
        }
        if transport == kAudioDeviceTransportTypeBluetooth || transport == kAudioDeviceTransportTypeBluetoothLE {
            return "headphones"
        }
        if transport == kAudioDeviceTransportTypeHDMI || transport == kAudioDeviceTransportTypeDisplayPort || lower.contains("display") || lower.contains("monitor") || lower.contains("hdmi") {
            return "display"
        }
        if transport == kAudioDeviceTransportTypeAirPlay {
            return "airplayaudio"
        }
        if lower.contains("speaker") || transport == kAudioDeviceTransportTypeBuiltIn {
            return "speaker.wave.2.fill"
        }
        return "hifispeaker.fill"
    }
}
