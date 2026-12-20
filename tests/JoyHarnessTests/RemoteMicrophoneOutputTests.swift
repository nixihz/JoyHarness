import AVFoundation
import Foundation
import Testing
@testable import JoyHarness

@MainActor
struct RemoteMicrophoneOutputTests {
    @Test(arguments: [AVAuthorizationStatus.notDetermined, .denied, .restricted])
    func unauthorizedWarmupAndVoiceStartNeverConstructTheAudioBackend(status: AVAuthorizationStatus) {
        let playback = FakeMicrophonePlayback()
        var backendCreations = 0
        let output = RemoteMicrophoneOutput(makePlayback: {
            try RemoteMicrophoneOutput.makeAuthorizedPlayback(authorizationStatus: { status }) {
                backendCreations += 1
                return playback
            }
        })
        defer { output.stop() }

        output.warmUp()
        output.prepareForPress()
        output.handle(.started)
        output.append([1, 2, 3])
        var releases = 0
        output.releaseWhenFinished { releases += 1 }

        #expect(backendCreations == 0)
        #expect(playback.samples.isEmpty)
        #expect(output.queuedSamples == 0)
        #expect(output.failure != nil)
        #expect(releases == 1)
    }

    @Test func explicitAuthorizationThenRetryCanPrepareAndDeliverRemoteAudio() {
        let playback = FakeMicrophonePlayback()
        var authorization = AVAuthorizationStatus.notDetermined
        var backendCreations = 0
        let output = RemoteMicrophoneOutput(makePlayback: {
            try RemoteMicrophoneOutput.makeAuthorizedPlayback(authorizationStatus: { authorization }) {
                backendCreations += 1
                return playback
            }
        })
        defer { output.stop() }
        output.warmUp()
        #expect(backendCreations == 0)

        // Only an explicit permission flow outside warmUp changes this state.
        authorization = .authorized
        output.warmUp()
        #expect(backendCreations == 1)
        output.warmUp()
        output.prepareForPress()
        output.handle(.started)
        output.append([120, -240, 360])

        #expect(backendCreations == 1)
        #expect(playback.samples == [120, -240, 360])
        #expect(output.failure == nil)
    }

    @Test(arguments: [false, true])
    func releasesShortcutOnlyAfterBLEStopAndLastPlayback(hidReleaseFirst: Bool) async throws {
        let playback = FakeMicrophonePlayback()
        var creations = 0
        let output = RemoteMicrophoneOutput(makePlayback: {
            creations += 1
            return playback
        })
        defer { output.stop() }
        var releases = 0
        output.prepareForPress()
        output.handle(.started)
        output.append([Int16](repeating: 10, count: 240))
        if hidReleaseFirst { output.releaseWhenFinished { releases += 1 } }
        output.append([Int16](repeating: 20, count: 240))
        output.handle(.ended)
        if !hidReleaseFirst { output.releaseWhenFinished { releases += 1 } }
        #expect(playback.samples.count == 480)
        #expect(releases == 0)
        try await playback.finishNextBuffer()
        #expect(output.deliveredSamples == 240)
        #expect(releases == 0)
        #expect(!playback.stopped)
        try await playback.finishNextBuffer()
        await waitUntil { releases == 1 }
        #expect(releases == 1)
        #expect(output.deliveredSamples == 480)

        output.prepareForPress()
        output.handle(.started)
        output.append([42])
        #expect(creations == 1)
        #expect(playback.samples.last == 42)
        #expect(!playback.stopped)
        #expect(output.failure == nil)
    }

    @Test(arguments: [false, true])
    func disablingOrDisconnectingImmediatelyClearsDrainingAudio(disconnect: Bool) {
        let playback = FakeMicrophonePlayback()
        let output = RemoteMicrophoneOutput(makePlayback: { playback })
        let voice = XiaomiRemoteVoice()
        voice.onStreamEvent = { output.handle($0) }
        output.prepareForPress()
        output.handle(.started)
        output.append([Int16](repeating: 10, count: 4_800))
        var releases = 0
        output.releaseWhenFinished { releases += 1 }
        output.handle(.ended)
        #expect(!playback.stopped)
        if disconnect { voice.stop() }
        else { voice.enabled = false }
        #expect(playback.stopped)
        #expect(releases == 1)
        output.append([1, 2, 3])
        #expect(playback.samples.count == 4_800)
    }

    @Test func missingBLEStopEventuallyReleasesShortcut() async throws {
        let playback = FakeMicrophonePlayback()
        let output = RemoteMicrophoneOutput(streamEndTimeout: 0.02, makePlayback: { playback })
        defer { output.stop() }
        output.prepareForPress()
        output.handle(.started)
        output.append([1, 2, 3])
        var released = false
        output.releaseWhenFinished { released = true }
        try await playback.finishNextBuffer()
        await waitUntil { released }
        #expect(released)
        #expect(!playback.stopped)
    }

    @Test func audioDeviceReconfigurationResumesBeforeDroppingSpeech() async throws {
        let playback = FakeMicrophonePlayback()
        playback.interruptBeforeNextSchedule()
        let output = RemoteMicrophoneOutput(makePlayback: { playback })
        defer { output.stop() }
        output.prepareForPress()
        output.handle(.started)

        let speech: [Int16] = [120, -240, 360]
        output.append(speech)

        #expect(playback.samples == speech)
        #expect(!playback.stopped)
        #expect(output.failure == nil)
        try await playback.finishNextBuffer()
        #expect(output.deliveredSamples == speech.count)
    }

    @Test func unrecoverableInterruptionStopsTheStreamAndReportsFailure() {
        let playback = FakeMicrophonePlayback()
        playback.interruptBeforeNextSchedule()
        playback.recoverySucceeds = false
        let output = RemoteMicrophoneOutput(makePlayback: { playback })
        defer { output.stop() }
        output.prepareForPress()
        output.handle(.started)

        output.append([1, 2, 3])

        // A player that cannot be revived must stop the stream instead of
        // leaving the caller waiting for audio that never arrives.
        #expect(output.failure != nil)
        #expect(playback.stopped)
    }

    @Test func playbackBacklogDropsOldestUnscheduledSamplesAndAcceptsMoreSpeech() async throws {
        let playback = FakeMicrophonePlayback()
        let output = RemoteMicrophoneOutput(makePlayback: { playback })
        defer { output.stop() }
        output.prepareForPress()
        output.handle(.started)

        // 34 packets overflow the 8,000 sample limit by 160 samples.
        for packet in 0..<34 {
            output.append([Int16](repeating: Int16(packet), count: 240))
        }
        #expect(output.droppedSamples == 160)
        #expect(output.queuedSamples == 8_000)
        #expect(playback.pendingBufferCount == 4)

        // First four packets were already scheduled. Only packet 4 can be trimmed.
        try await playback.finishNextBuffer()
        #expect(playback.samples.count == 4 * 240 + 80)
        #expect(playback.samples.suffix(80) == [Int16](repeating: 4, count: 80)[...])
        output.append([Int16](repeating: 34, count: 240))
        for _ in 0..<34 {
            try await playback.finishNextBuffer()
        }
        #expect(output.deliveredSamples == 8_240)
        #expect(output.queuedSamples == 0)
        #expect(playback.samples.suffix(240) == [Int16](repeating: 34, count: 240)[...])
        #expect(!playback.stopped)
        #expect(output.failure == nil)
    }

    @Test func rapidRepressCompletesOldReleaseWithoutStoppingNewStream() async throws {
        let first = FakeMicrophonePlayback()
        let second = FakeMicrophonePlayback()
        var backends = [first, second]
        let output = RemoteMicrophoneOutput(makePlayback: { backends.removeFirst() })
        defer { output.stop() }
        var events: [Bool] = [true]
        output.prepareForPress()
        output.handle(.started)
        output.append([1, 2, 3])
        output.releaseWhenFinished { events.append(false) }
        // A new HID press can precede the old BLE AUDIO_STOP.
        output.prepareForPress()
        events.append(true)
        output.handle(.ended)
        output.handle(.started)
        output.append([4, 5, 6])
        try await first.finishNextBuffer() // A stale callback cannot affect the new generation.
        #expect(events == [true, false, true])
        #expect(first.stopped)
        #expect(!second.stopped)
        #expect(second.samples == [4, 5, 6])
        #expect(output.deliveredSamples == 0)
        output.releaseWhenFinished { events.append(false) }
        output.handle(.ended)
        try await second.finishNextBuffer()
        await waitUntil { events.count == 4 }
        #expect(events == [true, false, true, false])
    }

    @Test(arguments: [false, true])
    func newBLESessionSurvivesLateHIDEvents(releaseAfterRestart: Bool) {
        let first = FakeMicrophonePlayback()
        let second = FakeMicrophonePlayback()
        var backends = [first, second]
        let output = RemoteMicrophoneOutput(makePlayback: { backends.removeFirst() })
        defer { output.stop() }
        output.prepareForPress()
        output.handle(.started)
        output.append([1, 2, 3])
        var releases = 0
        if !releaseAfterRestart { output.releaseWhenFinished { releases += 1 } }
        output.handle(.ended)
        output.handle(.started)
        if releaseAfterRestart { output.releaseWhenFinished { releases += 1 } }
        output.prepareForPress()
        output.append([4, 5, 6])
        #expect(releases == 1)
        #expect(first.stopped)
        #expect(!second.stopped)
        #expect(second.samples == [4, 5, 6])
    }

    private func waitUntil(_ ready: () -> Bool) async {
        let deadline = ContinuousClock.now.advanced(by: .seconds(3))
        while !ready(), ContinuousClock.now < deadline {
            try? await Task.sleep(nanoseconds: 10_000_000)
        }
    }
}

private final class FakeMicrophonePlayback: RemoteMicrophonePlayback {
    private(set) var samples: [Int16] = []
    private(set) var stopped = false
    private var completions: [() -> Void] = []
    private var interrupted = false
    var recoverySucceeds = true
    var pendingBufferCount: Int { completions.count }

    func schedule(_ pcm: [Int16], completion: @escaping () -> Void) -> Bool {
        guard !interrupted, !stopped else { return false }
        samples += pcm
        completions.append(completion)
        return true
    }

    func interruptBeforeNextSchedule() { interrupted = true }
    func recoverFromInterruption() -> Bool {
        guard !stopped, recoverySucceeds else { return false }
        interrupted = false
        return true
    }
    func stop() { stopped = true }

    @MainActor
    func finishNextBuffer() async throws {
        let completion = try #require(completions.first)
        completions.removeFirst()
        completion()
        // The output enqueues its accounting on the main queue. Wait behind that callback.
        await withCheckedContinuation { continuation in
            DispatchQueue.main.async { continuation.resume() }
        }
    }
}
