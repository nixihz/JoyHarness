import CoreAudio
import Foundation

enum UnifiedMicrophoneAggregate {
    static let deviceName = "Joy Harness 统一麦克风"
    static let deviceUID = "tech.keli.joyharness.aggregate.microphone"

    static var installed: Bool { deviceID() != nil }

    static var isDefaultInput: Bool {
        guard let aggregate = deviceID(), let current = defaultInputDevice() else { return false }
        return aggregate == current
    }

    static var currentDefaultInputName: String? {
        guard let current = defaultInputDevice() else { return nil }
        return stringProperty(current, kAudioObjectPropertyName)
    }

    static var availableSourceNames: [String] {
        sourceUIDs.compactMap { uid in
            guard let device = DualSenseAudioInstallation.deviceID(uid: uid) else { return nil }
            return stringProperty(device, kAudioObjectPropertyName)
        }
    }

    static func ensureCreated() throws -> AudioDeviceID {
        let sources = sourceUIDs.compactMap { uid -> (String, AudioDeviceID)? in
            guard let id = DualSenseAudioInstallation.deviceID(uid: uid) else { return nil }
            return (uid, id)
        }
        let availableUIDs = Set(sources.map { $0.0 })
        if let existing = deviceID() {
            guard !sources.isEmpty else { return existing }
            let configuredUIDs = Set(UserDefaults.standard.stringArray(forKey: sourceKey) ?? [])
            let needsSourceRefresh = configuredUIDs.isEmpty
                ? sources.count > 1
                : configuredUIDs != availableUIDs
            guard needsSourceRefresh else { return existing }
            let status = AudioHardwareDestroyAggregateDevice(existing)
            guard status == noErr else {
                throw failure("统一麦克风需要更新音源，但旧设备无法重建（\(status)）。")
            }
            UserDefaults.standard.removeObject(forKey: sourceKey)
        }
        guard !sources.isEmpty else {
            throw failure("请先连接 DualSense 或安装 Joy Harness 遥控器麦克风组件。")
        }

        let description = configuration(sourceUIDs: sources.map { $0.0 })
        var aggregate = AudioDeviceID(0)
        let status = AudioHardwareCreateAggregateDevice(description as CFDictionary, &aggregate)
        guard status == noErr, aggregate != 0 else {
            throw failure("无法创建 Joy Harness 统一麦克风（\(status)）。")
        }
        guard deviceID() == aggregate || deviceID() != nil else {
            _ = AudioHardwareDestroyAggregateDevice(aggregate)
            throw failure("统一麦克风创建后未能被系统识别。")
        }
        UserDefaults.standard.set(Array(availableUIDs).sorted(), forKey: sourceKey)
        return aggregate
    }

    static func selectAsDefaultInput() throws {
        let aggregate = try ensureCreated()
        var selected = aggregate
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDefaultInputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        let status = AudioObjectSetPropertyData(
            AudioObjectID(kAudioObjectSystemObject), &address, 0, nil,
            UInt32(MemoryLayout<AudioDeviceID>.size), &selected
        )
        guard status == noErr, isDefaultInput else {
            throw failure("统一麦克风已创建，但未能设为系统默认输入。")
        }
    }

    static func deviceID() -> AudioDeviceID? {
        DualSenseAudioInstallation.deviceID(uid: deviceUID)
    }

    static func configuration(sourceUIDs: [String]) -> [String: Any] {
        let subdevices: [[String: Any]] = sourceUIDs.map { uid in
            [
                kAudioSubDeviceUIDKey as String: uid,
                kAudioSubDeviceDriftCompensationKey as String: true,
            ]
        }
        return [
            kAudioAggregateDeviceNameKey as String: deviceName,
            kAudioAggregateDeviceUIDKey as String: deviceUID,
            kAudioAggregateDeviceSubDeviceListKey as String: subdevices,
            kAudioAggregateDeviceMasterSubDeviceKey as String: sourceUIDs[0],
            kAudioAggregateDeviceIsPrivateKey as String: false,
        ]
    }

    private static let sourceKey = "joyHarness.unifiedMicrophone.sources.v1"
    private static let sourceUIDs = [
        DualSenseAudioInstallation.uid,
        RemoteMicrophoneOutput.deviceUID,
    ]

    private static func stringProperty(_ device: AudioDeviceID, _ selector: AudioObjectPropertySelector) -> String? {
        var address = AudioObjectPropertyAddress(
            mSelector: selector,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        var value: Unmanaged<CFString>?
        var size = UInt32(MemoryLayout<Unmanaged<CFString>?>.size)
        guard AudioObjectGetPropertyData(device, &address, 0, nil, &size, &value) == noErr,
              let value else { return nil }
        return value.takeRetainedValue() as String
    }

    private static func defaultInputDevice() -> AudioDeviceID? {
        var device = AudioDeviceID(0)
        var size = UInt32(MemoryLayout<AudioDeviceID>.size)
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDefaultInputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        guard AudioObjectGetPropertyData(
            AudioObjectID(kAudioObjectSystemObject), &address, 0, nil, &size, &device
        ) == noErr else { return nil }
        return device
    }

    private static func failure(_ message: String) -> NSError {
        NSError(domain: "UnifiedMicrophoneAggregate", code: 1,
                userInfo: [NSLocalizedDescriptionKey: message])
    }
}
