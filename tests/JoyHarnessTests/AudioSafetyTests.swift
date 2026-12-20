import AVFoundation
import CJHAudioSafety
import Testing
@testable import JoyHarness

struct AudioSafetyTests {
    /// The guard converts AVFAudio's Objective-C exception into a plain
    /// failure. Swift cannot catch an NSException, so every player call that
    /// can raise must go through this layer.
    @Test func guardedPlayerCallsRejectMissingNodes() {
        #expect(!JHStartAudioPlayerNode(nil))
        #expect(!JHScheduleAudioBuffer(nil, nil, .dataPlayedBack, { _ in }))
    }

    @Test func guardedPlayerCallsAcceptAReadyNode() throws {
        let format = try #require(AVAudioFormat(standardFormatWithSampleRate: 16_000, channels: 1))
        let engine = AVAudioEngine()
        let player = AVAudioPlayerNode()
        engine.attach(player)
        engine.connect(player, to: engine.mainMixerNode, format: format)
        try engine.enableManualRenderingMode(.offline, format: format, maximumFrameCount: 480)
        engine.prepare()
        try engine.start()

        #expect(JHStartAudioPlayerNode(player))
        #expect(player.isPlaying)

        let buffer = try #require(AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 480))
        buffer.frameLength = 480
        #expect(JHScheduleAudioBuffer(player, buffer, .dataPlayedBack, { _ in }))
        player.stop()
        engine.stop()
    }
}
