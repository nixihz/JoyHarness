import CoreAudio
import Testing
@testable import JoyHarness

struct UnifiedMicrophoneAggregateTests {
    @Test func configurationUsesOneStableInputAndDriftCompensatedSources() throws {
        let configuration = UnifiedMicrophoneAggregate.configuration(sourceUIDs: ["source.one", "source.two"])
        #expect(configuration[kAudioAggregateDeviceNameKey as String] as? String == UnifiedMicrophoneAggregate.deviceName)
        #expect(configuration[kAudioAggregateDeviceUIDKey as String] as? String == UnifiedMicrophoneAggregate.deviceUID)
        #expect(configuration[kAudioAggregateDeviceMasterSubDeviceKey as String] as? String == "source.one")
        let sources = try #require(configuration[kAudioAggregateDeviceSubDeviceListKey as String] as? [[String: Any]])
        #expect(sources.count == 2)
        #expect(sources[0][kAudioSubDeviceUIDKey as String] as? String == "source.one")
        #expect(sources[0][kAudioSubDeviceDriftCompensationKey as String] as? Bool == true)
        #expect(configuration[kAudioAggregateDeviceIsPrivateKey as String] as? Bool == false)
    }
}
