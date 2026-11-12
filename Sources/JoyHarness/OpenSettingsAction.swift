import SwiftUI

struct OpenSettingsButton<Label: View>: View {
    @EnvironmentObject private var settingsCoordinator: SettingsCoordinator

    let tab: SettingsCoordinator.Tab
    @ViewBuilder let label: () -> Label

    var body: some View {
        Button {
            settingsCoordinator.presentSettings(tab)
        } label: {
            label()
        }
    }
}

struct OpenSettingsLink: View {
    @EnvironmentObject private var settingsCoordinator: SettingsCoordinator

    let tab: SettingsCoordinator.Tab
    let title: String

    var body: some View {
        Button {
            settingsCoordinator.presentSettings(tab)
        } label: {
            Label(title, systemImage: "gearshape")
        }
        .buttonStyle(.link)
    }
}
