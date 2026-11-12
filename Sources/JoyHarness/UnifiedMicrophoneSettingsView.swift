import SwiftUI

struct UnifiedMicrophoneSettingsSection: View {
    @State private var installed = false
    @State private var selected = false
    @State private var sourceCount = 0
    @State private var sourceNames: [String] = []
    @State private var defaultInputName = "未知"
    @State private var message: String?

    var body: some View {
        Section(L10n.text("统一麦克风", "Unified Microphone")) {
            Text(L10n.text(
                "DualSense 和 RC003-MS 遥控器保留各自的采音链路，由一个 Joy Harness 统一麦克风作为系统输入。系统声音设置和语音应用只需选择这一项。",
                "DualSense and the RC003-MS remote keep their own capture paths, combined into one Joy Harness microphone for macOS and voice apps. Select this one input in System Settings or your voice app."
            ))
            .font(.caption)
            .foregroundStyle(.secondary)

            LabeledContent(L10n.text("统一输入", "Unified Input"), value: installed
                ? (selected ? L10n.text("Joy Harness 统一麦克风 · 当前默认", "Joy Harness Unified Microphone · Default")
                   : L10n.text("Joy Harness 统一麦克风", "Joy Harness Unified Microphone"))
                : L10n.text("尚未创建", "Not created"))

            LabeledContent(L10n.text("可用音源", "Available Sources"), value: L10n.text("\(sourceCount) 个", "\(sourceCount)"))
            if !sourceNames.isEmpty {
                Text(sourceNames.joined(separator: "、"))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            LabeledContent(L10n.text("当前默认输入", "Current Default Input"), value: defaultInputName)

            Button(L10n.text("检查并刷新统一音源", "Check and Refresh Unified Sources")) {
                do {
                    _ = try UnifiedMicrophoneAggregate.ensureCreated()
                    message = L10n.text("已刷新统一音源；当前默认输入未改变。", "Unified sources refreshed; the current default input was not changed.")
                } catch {
                    message = error.localizedDescription
                }
                refresh()
            }
            .disabled(sourceCount == 0)

            Button(L10n.text("确认后设为系统默认输入", "Set as Default After Confirmation")) {
                do {
                    try UnifiedMicrophoneAggregate.selectAsDefaultInput()
                    message = L10n.text("统一音源已刷新，并已设为系统默认输入。", "Unified sources were refreshed and selected as the system default input.")
                } catch {
                    message = error.localizedDescription
                }
                refresh()
            }
            .disabled(sourceCount == 0)

            Text(L10n.text(
                "底层 DualSense 和遥控器设备仍由各自驱动提供；统一输入负责聚合它们，避免用户在系统设置中反复切换默认音源。",
                "The DualSense and remote drivers remain separate sources. The unified input combines them so you do not have to switch the default source repeatedly."
            ))
            .font(.caption)
            .foregroundStyle(.secondary)

            if let message {
                Text(message).font(.caption).textSelection(.enabled)
            }
        }
        .task {
            while !Task.isCancelled {
                refresh()
                do { try await Task.sleep(nanoseconds: 3_000_000_000) } catch { break }
            }
        }
    }

    private func refresh() {
        installed = UnifiedMicrophoneAggregate.installed
        selected = UnifiedMicrophoneAggregate.isDefaultInput
        sourceNames = UnifiedMicrophoneAggregate.availableSourceNames
        sourceCount = sourceNames.count
        defaultInputName = UnifiedMicrophoneAggregate.currentDefaultInputName
            ?? L10n.text("未知", "Unknown")
    }
}
