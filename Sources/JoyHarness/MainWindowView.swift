import SwiftUI

struct MainWindowView: View {
    @ObservedObject var dashboard: DashboardStore
    @ObservedObject var mappings: ControllerMappingStore
    @ObservedObject var harnessProviderSettings: HarnessProviderSettings
    @ObservedObject var appearanceSettings: AppearanceSettings
    @ObservedObject var languageSettings: AppLanguageSettings
    @ObservedObject var settingsCoordinator: SettingsCoordinator
    @ObservedObject var launchAtLogin: LaunchAtLoginManager
    @ObservedObject var updater: AppUpdater
    @ObservedObject var scrollDirectionSettings: ScrollDirectionSettings
    @ObservedObject var pointerSensitivitySettings: PointerSensitivitySettings
    @ObservedObject var motionJump: MotionJumpCoordinator
    @ObservedObject var nativeModeSettings: NativeGamepadAppSettings
    @ObservedObject var slotShortcutSettings: SlotShortcutSettings
    @ObservedObject var edgeLightSettings: EdgeLightSettings
    @ObservedObject var aiVoiceSettings: AIVoiceSettings
    @ObservedObject var aiVoiceSession: AIVoiceSession
    @ObservedObject var dualSenseMicrophone: DualSenseMicrophoneSession
    let aiVoiceInputIssue: () -> String?

    var body: some View {
        Group {
            if settingsCoordinator.isSettingsPresented {
                settingsContent
                    .toolbar {
                        ToolbarItem(placement: .navigation) {
                            Button {
                                settingsCoordinator.dismissSettings()
                            } label: {
                                Label(
                                    L10n.text("返回主面板", "Back to Dashboard"),
                                    systemImage: "chevron.left"
                                )
                            }
                            .help(L10n.text("返回主面板", "Back to Dashboard"))
                        }
                    }
            } else {
                DashboardView(
                    store: dashboard,
                    mappingStore: mappings,
                    harnessProviderSettings: harnessProviderSettings
                )
            }
        }
        .environmentObject(languageSettings)
        .environmentObject(settingsCoordinator)
        .environment(\.locale, languageSettings.locale)
        .fixedSize()
        .animation(.easeInOut(duration: 0.16), value: settingsCoordinator.isSettingsPresented)
    }

    private var settingsContent: some View {
        AppSettingsView(
            mappingStore: mappings,
            appearanceSettings: appearanceSettings,
            languageSettings: languageSettings,
            launchAtLogin: launchAtLogin,
            updater: updater,
            scrollDirectionSettings: scrollDirectionSettings,
            pointerSensitivitySettings: pointerSensitivitySettings,
            motionJump: motionJump,
            nativeModeSettings: nativeModeSettings,
            harnessProviderSettings: harnessProviderSettings,
            settingsCoordinator: settingsCoordinator,
            slotShortcutSettings: slotShortcutSettings,
            edgeLightSettings: edgeLightSettings,
            aiVoiceSettings: aiVoiceSettings,
            aiVoiceSession: aiVoiceSession,
            aiVoiceInputIssue: aiVoiceInputIssue,
            dualSenseMicrophone: dualSenseMicrophone
        )
    }
}
