import Foundation
import Testing
@testable import JoyHarness

@MainActor
struct SystemKeyRepeaterTests {
    // CI can delay main-actor tasks; wait for observable repeats, not a fixed scheduling window.
    private func waitForRepeats(_ ready: () -> Bool) async throws {
        let deadline = ContinuousClock.now.advanced(by: .seconds(3))
        while !ready(), ContinuousClock.now < deadline {
            try await Task.sleep(nanoseconds: 10_000_000)
        }
    }

    @Test func heldArrowsRepeatIndependentlyAndStopOnRelease() async throws {
        var events: [SystemKey] = []
        let repeater = SystemKeyRepeater(initialDelay: 20_000_000, interval: 10_000_000) { events.append($0) }
        defer { repeater.stopAll() }
        let arrows: [SystemKey] = [.arrowUp, .arrowDown, .arrowLeft, .arrowRight]
        repeater.start(.backspace)
        repeater.stop(.backspace)
        for key in [SystemKey.enter, .copy, .paste, .rightCommand] { repeater.start(key) }
        for key in arrows { repeater.start(key) }
        try await waitForRepeats { arrows.allSatisfy { key in events.filter { $0 == key }.count > 1 } }
        for key in arrows { #expect(events.filter { $0 == key }.count > 1) }

        repeater.stop(.arrowLeft)
        let leftCount = events.filter { $0 == .arrowLeft }.count
        let count = events.count
        try await waitForRepeats { events.count > count }
        #expect(events.filter { $0 == .arrowLeft }.count == leftCount)
        #expect(events.count > count)

        #expect(Set(events) == Set(arrows))

        // A fresh hold gives the cancelled tasks time to run without a fixed sleep.
        repeater.stopAll()
        events.removeAll()
        repeater.start(.backspace)
        try await waitForRepeats { events.count >= 2 }
        #expect(events.count >= 2)
        #expect(Set(events) == [.backspace])
        let event = try #require(MouseBridge.makeSystemKeyEvent(.arrowUp, pressed: true, isRepeat: true))
        #expect(event.getIntegerValueField(.keyboardEventAutorepeat) == 1)
    }

    @Test(arguments: [false, true])
    func remoteModeChangeAndDisconnectReleaseHeldArrow(disconnect: Bool) {
        let mappings = ControllerMappingStore.defaultMappings(for: .xiaomiRemote)
        let bridge = ButtonBridge(mappingProvider: { mappings[$0] ?? .disabled })
        var events: [Bool] = []
        bridge.systemKeyHandler = { key, pressed in
            if key == .arrowUp { events.append(pressed) }
        }
        bridge.setRemoteControllerActive(true)
        bridge.handleRemoteButton(.dpadUp, isPressed: true)
        #expect(events == [true])
        if disconnect { bridge.setRemoteControllerActive(false) }
        else { bridge.setOperationMode(.native) }
        #expect(events == [true, false])
    }
}
