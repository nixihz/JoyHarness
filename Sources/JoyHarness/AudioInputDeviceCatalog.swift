import CoreAudio
import Foundation

struct AudioInputDevice: Identifiable, Equatable {
    let deviceID: AudioDeviceID
    let uid: String
    let name: String
    let transport: UInt32
    let isDefault: Bool

    var id: String { uid }
}

enum AudioInputDeviceCatalog {
    private static let system = AudioObjectID(kAudioObjectSystemObject)

    static var defaultInputAddress: AudioObjectPropertyAddress {
        globalAddress(kAudioHardwarePropertyDefaultInputDevice)
    }

    static func devices() -> [AudioInputDevice] {
        var address = globalAddress(kAudioHardwarePropertyDevices)
        var size: UInt32 = 0
        let idSize = MemoryLayout<AudioDeviceID>.size
        guard AudioObjectGetPropertyDataSize(system, &address, 0, nil, &size) == noErr,
              size >= idSize else { return [] }
        var ids = [AudioDeviceID](repeating: 0, count: Int(size) / idSize)
        guard AudioObjectGetPropertyData(system, &address, 0, nil, &size, &ids) == noErr else { return [] }
        let defaultDevice = defaultDeviceID()
        return ids.prefix(Int(size) / idSize).compactMap { device in
            guard hasInputStreams(device),
                  let uid = stringProperty(device, kAudioDevicePropertyDeviceUID), !uid.isEmpty,
                  let name = name(for: device),
                  let transport = numericProperty(device, kAudioDevicePropertyTransportType) else { return nil }
            return AudioInputDevice(deviceID: device, uid: uid, name: name, transport: transport, isDefault: device == defaultDevice)
        }
    }

    static func defaultDeviceID() -> AudioDeviceID? {
        guard let device = numericProperty(system, kAudioHardwarePropertyDefaultInputDevice),
              device != 0 else { return nil }
        return device
    }

    static func name(for device: AudioDeviceID) -> String? {
        stringProperty(device, kAudioObjectPropertyName)
    }

    static func isAlive(_ device: AudioDeviceID) -> Bool {
        numericProperty(device, kAudioDevicePropertyDeviceIsAlive) == 1
    }

    private static func hasInputStreams(_ device: AudioDeviceID) -> Bool {
        var address = AudioObjectPropertyAddress(mSelector: kAudioDevicePropertyStreams,
                                                 mScope: kAudioObjectPropertyScopeInput,
                                                 mElement: kAudioObjectPropertyElementMain)
        var size: UInt32 = 0
        return AudioObjectGetPropertyDataSize(device, &address, 0, nil, &size) == noErr && size > 0
    }

    private static func stringProperty(_ device: AudioDeviceID, _ selector: AudioObjectPropertySelector) -> String? {
        var value: Unmanaged<CFString>?
        var size = UInt32(MemoryLayout<Unmanaged<CFString>?>.size)
        var address = globalAddress(selector)
        guard AudioObjectGetPropertyData(device, &address, 0, nil, &size, &value) == noErr else { return nil }
        return value?.takeRetainedValue() as String?
    }

    private static func numericProperty(_ device: AudioDeviceID, _ selector: AudioObjectPropertySelector) -> UInt32? {
        var value: UInt32 = 0
        var size = UInt32(MemoryLayout<UInt32>.size)
        var address = globalAddress(selector)
        guard AudioObjectGetPropertyData(device, &address, 0, nil, &size, &value) == noErr else { return nil }
        return value
    }

    private static func globalAddress(_ selector: AudioObjectPropertySelector) -> AudioObjectPropertyAddress {
        AudioObjectPropertyAddress(mSelector: selector,
                                   mScope: kAudioObjectPropertyScopeGlobal,
                                   mElement: kAudioObjectPropertyElementMain)
    }
}
