import Foundation
import Testing
@testable import JoyHarness

@Suite(.serialized)
struct ControllerMappingMigrationTests {
    @Test
    func configuredDeviceSwitchesProfilesWithoutLosingCustomMappings() throws {
        let suiteName = "ControllerMappingMigrationTests.devices.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let store = ControllerMappingStore(userDefaults: defaults)
        let xbox = ConnectedControllerDescriptor(
            id: "xbox-1",
            name: "Xbox Wireless Controller",
            family: .xbox,
            source: .gameController
        )
        let remote = ConnectedControllerDescriptor(
            id: "remote-1",
            name: "小米蓝牙遥控器",
            family: .xiaomiRemote,
            source: .xiaomiRemote
        )
        var displayRequests: [String] = []
        store.onDisplayedDeviceRequest = { displayRequests.append($0) }
        store.setConnectedDevices([xbox, remote])
        store.setDisplayedDevice(xbox.id)

        #expect(store.selectedConnectedDeviceID == xbox.id)
        store.setAction(.copy, for: .buttonA)
        store.selectConnectedDevice(remote.id)
        #expect(store.controllerFamily == .xiaomiRemote)
        #expect(store.action(for: .buttonA) == .enter)
        #expect(store.action(for: .buttonA, family: .xbox) == .copy)

        store.setAction(.paste, for: .buttonY)
        store.selectConnectedDevice(xbox.id)
        #expect(store.controllerFamily == .xbox)
        #expect(store.action(for: .buttonA) == .copy)
        #expect(store.action(for: .buttonY) == .escape)

        store.selectConnectedDevice(remote.id)
        #expect(store.action(for: .buttonY) == .paste)
        // Choosing what to configure never moves the Dashboard.
        #expect(displayRequests.isEmpty)

        // Only the hub can change the displayed device.
        store.requestDisplayedDevice(xbox.id)
        store.requestDisplayedDevice("disconnected")
        store.requestDisplayedDevice(remote.id)
        #expect(displayRequests == [remote.id])
        #expect(store.displayedDeviceID == xbox.id)
        #expect(store.selectedConnectedDeviceID == remote.id)
    }

    @Test
    func changingAProfileDoesNotReplaceTheSelectedSameFamilyDevice() throws {
        let suiteName = "ControllerMappingMigrationTests.sameFamily.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let store = ControllerMappingStore(userDefaults: defaults)
        let first = ConnectedControllerDescriptor(
            id: "xbox-a",
            name: "Xbox Wireless Controller",
            family: .xbox,
            source: .gameController
        )
        let second = ConnectedControllerDescriptor(
            id: "xbox-b",
            name: "Xbox Wireless Controller",
            family: .xbox,
            source: .gameController
        )
        store.setConnectedDevices([first, second])
        store.selectConnectedDevice(second.id)

        store.setControllerFamily(.xbox)

        #expect(store.selectedConnectedDeviceID == second.id)
    }

    @Test
    func deviceInputsReachSettingsAndDashboardSeparately() throws {
        let suiteName = "ControllerMappingMigrationTests.inputs.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let store = ControllerMappingStore(userDefaults: defaults)
        let remote = ConnectedControllerDescriptor(
            id: "remote-1",
            name: "小米蓝牙遥控器",
            family: .xiaomiRemote,
            source: .xiaomiRemote
        )
        // The stick click is unreadable, and the touchpad is not a Joy-Con input.
        let joyCon = ConnectedControllerDescriptor(
            id: "joycon-1",
            name: "",
            family: .joyConLeft,
            source: .gameController,
            availableInputs: [.buttonA, .leftShoulder, .touchpadButton]
        )
        store.setConnectedDevices([remote, joyCon])
        store.selectConnectedDevice(remote.id)
        store.setAction(.mouseLeft, for: .buttonY)
        store.setDisplayedDevice(joyCon.id)

        #expect(store.selectedConnectedDeviceID == remote.id)
        #expect(store.controllerFamily == .xiaomiRemote)
        #expect(store.action(for: .buttonY) == .mouseLeft)
        #expect(store.displayedInputs(for: .joyConLeft) == [.buttonA, .leftShoulder])
        #expect(store.availableInputs == ControllerInput.availableInputs(for: .xiaomiRemote))

        store.setDisplayedDevice(nil)
        #expect(store.displayedDeviceID.isEmpty)
        #expect(store.selectedConnectedDeviceID == remote.id)
        store.selectConnectedDevice(joyCon.id)
        #expect(store.availableInputs == [.buttonA, .leftShoulder])

        store.setConnectedDevices([remote])
        // Rail buttons require a connected endpoint with unambiguous HID reports.
        #expect(store.displayedInputs(for: .joyConLeft) == ControllerInput.availableInputs(for: .joyConLeft)
            .subtracting([.joyConSL, .joyConSR]))
    }

    @Test
    func dashboardProfileReadsAnotherFamilyWithoutChangingTheConfiguredProfile() throws {
        let suiteName = "ControllerMappingMigrationTests.profile.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let store = ControllerMappingStore(userDefaults: defaults)
        store.setControllerFamily(.xiaomiRemote)
        store.setAction(.mouseLeft, for: .buttonA)
        store.setAction(.openApplication, for: .buttonY)
        store.setOpenApplicationTarget("com.example.remote", for: .buttonY)
        store.setAction(.recordedShortcut, for: .buttonB)
        store.setRecordedShortcut(
            RecordedKeyboardShortcut(keyCode: 0x2D, keyName: "N", modifiers: [.shift, .command]),
            for: .buttonB
        )
        store.setRecordedShortcutNote("remote shortcut", for: .buttonB)
        store.setControllerFamily(.xbox)
        store.setAction(.copy, for: .buttonA)

        let remote = store.profile(for: .xiaomiRemote)

        #expect(remote.action(for: .buttonA) == .mouseLeft)
        #expect(remote.openApplicationDisplayName(for: .buttonY) == "com.example.remote")
        #expect(remote.mappedActionDisplayName(for: .buttonB) == "remote shortcut")
        #expect(!remote.isReservedForHarnessSwitcher(.home))
        #expect(store.profile(for: .xbox).isReservedForHarnessSwitcher(.home))
        #expect(store.controllerFamily == .xbox)
        #expect(store.action(for: .buttonA) == .copy)
        #expect(store.openApplicationTarget(for: .buttonY) == nil)
    }

    @Test
    func dashboardGripChangeKeepsTheConfiguredProfile() throws {
        let suiteName = "ControllerMappingMigrationTests.grip.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let store = ControllerMappingStore(userDefaults: defaults)
        store.setControllerFamily(.xiaomiRemote)
        var changes: [JoyConOrientation] = []
        store.onJoyConOrientationChange = { changes.append($0) }

        store.setJoyConOrientation(.vertical, for: .joyConRight)
        store.setJoyConOrientation(.vertical, for: .joyConRight)
        store.setJoyConOrientation(.vertical, for: .joyConPair)

        #expect(changes == [.vertical])
        #expect(store.controllerFamily == .xiaomiRemote)
        #expect(store.joyConOrientation(for: .joyConRight) == .vertical)
        #expect(store.joyConOrientation(for: .joyConLeft) == .horizontal)

        let reloaded = ControllerMappingStore(userDefaults: defaults)
        reloaded.setControllerFamily(.joyConRight)
        #expect(reloaded.joyConOrientation == .vertical)
    }

    @Test func remoteMappingsSurviveReconnectAndRemainSeparateFromGamepads() throws {
        let suite = "ControllerMappingMigrationTests.Remote.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let shortcut = RecordedKeyboardShortcut(keyCode: 0x2D, keyName: "N", modifiers: [.shift, .command])
        let store = ControllerMappingStore(userDefaults: defaults)
        store.setAction(.paste, for: .buttonA)
        store.setControllerFamily(.xiaomiRemote)
        #expect(store.action(for: .buttonA) == .enter)
        store.setAction(.mouseLeft, for: .buttonA)
        store.setAction(.disabled, for: .options)
        store.setOpenApplicationTarget("com.example.remote", for: .buttonY)
        store.setAction(.recordedShortcut, for: .buttonB)
        store.setRecordedShortcut(shortcut, for: .buttonB)
        store.setRecordedShortcutNote("remote shortcut", for: .buttonB)

        store.setControllerFamily(.generic)
        #expect(store.action(for: .buttonA) == .paste)
        #expect(store.openApplicationTarget(for: .buttonY) == nil)
        #expect(store.recordedShortcutConfiguration(for: .buttonB).shortcut == nil)
        store.setControllerFamily(.xiaomiRemote)
        #expect(store.action(for: .buttonA) == .mouseLeft)
        #expect(store.action(for: .options) == .disabled)
        #expect(store.openApplicationTarget(for: .buttonY) == "com.example.remote")
        #expect(store.action(for: .buttonB) == .recordedShortcut)
        #expect(store.recordedShortcutConfiguration(for: .buttonB).shortcut == shortcut)
        #expect(store.recordedShortcutConfiguration(for: .buttonB).note == "remote shortcut")

        let reloaded = ControllerMappingStore(userDefaults: defaults)
        #expect(reloaded.action(for: .buttonA) == .mouseLeft)
        #expect(reloaded.recordedShortcutConfiguration(for: .buttonB).shortcut == shortcut)
        reloaded.setControllerFamily(.xbox)
        #expect(reloaded.action(for: .buttonA) == .paste)
    }

    @Test func legacyRemoteProfileMigratesWithoutApplyingGamepadMigrations() throws {
        let suite = "ControllerMappingMigrationTests.LegacyRemote.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let key = "controllerMappings.v1"
        let configuration = RecordedShortcutConfiguration(
            shortcut: RecordedKeyboardShortcut(keyCode: 0x2D, keyName: "N", modifiers: [.shift, .command]),
            note: "legacy remote shortcut"
        )
        defaults.set("xiaomi-remote", forKey: "\(key).controllerFamily")
        defaults.set(["buttonA": "mouseLeft", "options": "disabled", "buttonB": "recordedShortcut"], forKey: key)
        defaults.set(["buttonY": "com.example.remote"], forKey: "\(key).openApplications")
        defaults.set(try JSONEncoder().encode([ControllerInput.buttonB: configuration]), forKey: "\(key).recordedShortcuts")
        let store = ControllerMappingStore(userDefaults: defaults)
        #expect(store.action(for: .buttonA) == .mouseLeft)
        #expect(store.action(for: .options) == .disabled)
        #expect(store.openApplicationTarget(for: .buttonY) == "com.example.remote")
        #expect(store.recordedShortcutConfiguration(for: .buttonB) == configuration)
        store.setControllerFamily(.generic)
        #expect(store.action(for: .options) == .screenshotTool)
        #expect(store.openApplicationTarget(for: .buttonY) == nil)
        #expect(store.recordedShortcutConfiguration(for: .buttonB).shortcut == nil)
        store.setControllerFamily(.xiaomiRemote)
        #expect(store.action(for: .options) == .disabled)
        #expect(store.openApplicationTarget(for: .buttonY) == "com.example.remote")
        #expect(store.recordedShortcutConfiguration(for: .buttonB) == configuration)
    }

    @Test func legacyDisconnectedRemoteKeepsCustomizationsAfterUpgrade() throws {
        let suite = "ControllerMappingMigrationTests.DisconnectedRemote.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let key = "controllerMappings.v1"
        let configuration = RecordedShortcutConfiguration(
            shortcut: RecordedKeyboardShortcut(keyCode: 0x2D, keyName: "N", modifiers: [.shift, .command]),
            note: "legacy shortcut"
        )
        // The old version changed the family to generic when the remote disconnected.
        defaults.set("generic", forKey: "\(key).controllerFamily")
        defaults.set(8, forKey: "\(key).schemaVersion")
        defaults.set(["buttonA": "copy", "buttonB": "recordedShortcut", "options": "screenshotTool"], forKey: key)
        defaults.set(["buttonY": "com.example.remote"], forKey: "\(key).openApplications")
        defaults.set(try JSONEncoder().encode([ControllerInput.buttonB: configuration]), forKey: "\(key).recordedShortcuts")
        let store = ControllerMappingStore(userDefaults: defaults)
        store.setControllerFamily(.xiaomiRemote)
        #expect(store.action(for: .buttonA) == .copy)
        #expect(store.action(for: .buttonB) == .recordedShortcut)
        #expect(store.action(for: .options) == .rightCommand)
        #expect(store.openApplicationTarget(for: .buttonY) == "com.example.remote")
        #expect(store.recordedShortcutConfiguration(for: .buttonB) == configuration)
        store.setAction(.mouseLeft, for: .buttonA)
        store.setControllerFamily(.generic)
        #expect(store.action(for: .buttonA) == .copy)
        #expect(store.action(for: .options) == .screenshotTool)
        store.setControllerFamily(.xiaomiRemote)
        #expect(store.action(for: .buttonA) == .mouseLeft)
    }

    @Test
    func legacyCompletedMigrationFlagsAreHonoredWhileAdvancingSchemaVersion() throws {
        let suiteName = "ControllerMappingMigrationTests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }
        let storageKey = "controllerMappings.v1"
        defaults.set([
            ControllerInput.buttonA.rawValue: ControllerMappedAction.enter.rawValue,
            ControllerInput.dpadUp.rawValue: ControllerMappedAction.radialInput.rawValue,
            ControllerInput.touchpadButton.rawValue: ControllerMappedAction.pushToTalk.rawValue,
            ControllerInput.home.rawValue: ControllerMappedAction.disabled.rawValue,
        ], forKey: storageKey)
        defaults.set(true, forKey: "\(storageKey).dpadUpRightCommandMigrated")
        defaults.set(true, forKey: "\(storageKey).homeButtonToggleOperationModeMigrated")

        let store = ControllerMappingStore(userDefaults: defaults, storageKey: storageKey)

        #expect(store.action(for: .buttonA) == .enter)
        #expect(store.action(for: .dpadUp) == .radialInput)
        #expect(store.action(for: .touchpadButton) == .mouseLeft)
        #expect(store.action(for: .home) == .disabled)
        #expect(defaults.integer(forKey: "\(storageKey).schemaVersion") == 8)
        #expect(defaults.object(forKey: "\(storageKey).homeButtonToggleOperationModeMigrated") == nil)
    }

    @Test
    func currentSchemaDoesNotRewriteCustomizedMappings() throws {
        let suiteName = "ControllerMappingMigrationTests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }
        let storageKey = "controllerMappings.v1"
        defaults.set([
            ControllerInput.buttonA.rawValue: ControllerMappedAction.enter.rawValue,
            ControllerInput.touchpadButton.rawValue: ControllerMappedAction.pushToTalk.rawValue,
            ControllerInput.home.rawValue: ControllerMappedAction.disabled.rawValue,
        ], forKey: storageKey)
        defaults.set(8, forKey: "\(storageKey).schemaVersion")

        let store = ControllerMappingStore(userDefaults: defaults, storageKey: storageKey)

        #expect(store.action(for: .buttonA) == .enter)
        #expect(store.action(for: .touchpadButton) == .pushToTalk)
        #expect(store.action(for: .home) == .disabled)
        #expect(defaults.integer(forKey: "\(storageKey).schemaVersion") == 8)
    }

    @Test
    func dualSenseDefaultsUseArrowKeysAndOptionsHoldsRightCommand() {
        for provider in HarnessProviderID.builtIns {
            let defaults = ControllerMappingStore.defaultMappings(for: .dualSense, provider: provider)
            #expect(defaults[.dpadUp] == .arrowUp)
            #expect(defaults[.dpadDown] == .arrowDown)
            #expect(defaults[.dpadLeft] == .arrowLeft)
            #expect(defaults[.dpadRight] == .arrowRight)
            #expect(defaults[.menu] == .rightCommand)
            #expect(defaults[.options] == .screenshotTool)
            #expect(defaults[.functionButtonA] == .closeWindow)
        }
        #expect(SystemKey.closeWindow.eventDescriptor(pressed: true).keyCode == 0x0D)
        #expect(SystemKey.closeWindow.eventDescriptor(pressed: true).flags == .maskCommand)
        #expect(SystemKey.closeWindow.eventDescriptor(pressed: false).flags.isEmpty)
    }

    @Test
    func dualSenseDefaultsDoNotLeakIntoTheSharedXboxProfile() throws {
        let suiteName = "ControllerMappingMigrationTests.dualSenseShared.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }
        let store = ControllerMappingStore(userDefaults: defaults)

        store.setControllerFamily(.dualSense)
        store.setAction(.copy, for: .buttonA)

        #expect(store.action(for: .dpadLeft, family: .xbox) == .radialInput)
        #expect(store.action(for: .menu, family: .xbox) == .pushToTalk)
        #expect(store.action(for: .functionButtonA, family: .xbox) == .approve)
        #expect(store.action(for: .buttonA, family: .xbox) == .copy)

        store.setControllerFamily(.xbox)
        #expect(store.action(for: .dpadUp) == .rightCommand)
        #expect(store.action(for: .dpadLeft) == .radialInput)
        #expect(store.action(for: .menu) == .pushToTalk)
        #expect(store.action(for: .buttonA) == .copy)
        #expect(store.action(for: .dpadRight, family: .dualSense) == .arrowRight)
    }

    @Test
    func savedDualSenseProfileMovesToNewNavigationDefaultsOnce() throws {
        let suiteName = "ControllerMappingMigrationTests.dualSenseMigration.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }
        let storageKey = "controllerMappings.v1"
        defaults.set(ControllerFamily.dualSense.rawValue, forKey: "\(storageKey).controllerFamily")
        defaults.set(8, forKey: "\(storageKey).schemaVersion")
        defaults.set([
            ControllerInput.buttonA.rawValue: ControllerMappedAction.enter.rawValue,
            ControllerInput.dpadUp.rawValue: ControllerMappedAction.rightCommand.rawValue,
            ControllerInput.dpadLeft.rawValue: ControllerMappedAction.radialInput.rawValue,
            ControllerInput.dpadDown.rawValue: ControllerMappedAction.copy.rawValue,
            ControllerInput.dpadRight.rawValue: ControllerMappedAction.radialInput.rawValue,
            ControllerInput.menu.rawValue: ControllerMappedAction.pushToTalk.rawValue,
        ], forKey: storageKey)

        let store = ControllerMappingStore(userDefaults: defaults, storageKey: storageKey)

        #expect(store.action(for: .dpadUp) == .arrowUp)
        #expect(store.action(for: .dpadLeft) == .arrowLeft)
        #expect(store.action(for: .dpadRight) == .arrowRight)
        #expect(store.action(for: .menu) == .rightCommand)
        #expect(store.action(for: .dpadDown) == .copy)
        #expect(store.action(for: .buttonA) == .enter)

        store.setAction(.pushToTalk, for: .menu)
        let reloaded = ControllerMappingStore(userDefaults: defaults, storageKey: storageKey)
        #expect(reloaded.action(for: .menu) == .pushToTalk)
    }
}
