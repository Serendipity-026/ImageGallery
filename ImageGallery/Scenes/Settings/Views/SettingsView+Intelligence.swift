import SwiftUI

struct AISettingsView: View {
    @State private var showsExternal = false
    @State private var revision = 0
    @State private var statuses: [AIEngine: AIEngineStatus] = [:]

    var body: some View {
        SettingsPane(title: Copy.aiTitle) {
            SettingsSection(Copy.aiLocal) {
                SettingsRow(title: "Apple Vision", description: localDescription) {
                    status(.vision)
                }
            }
            SettingsRow(title: Copy.aiDetection, description: Copy.aiPrivacy) {
                FormActionButton(Copy.aiRefresh, emphasis: .secondary) {
                    revision += 1
                }
                .disabled(statuses[.vision] == nil)
                .accessibilityIdentifier("aiRefresh")
            }
            DisclosureGroup(isExpanded: $showsExternal) {
                SettingsRow(title: "ChatGPT / Codex", showsDivider: true) { status(.codex) }
                SettingsRow(title: "DeepSeek Harness", showsDivider: true) { status(.deepSeek) }
                SettingsRow(title: "WorkBuddy") { status(.workBuddy) }
                Text(Copy.aiScope)
                    .font(Typography.settingsRowDescription)
                    .foregroundStyle(Surface.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            } label: {
                Text(Copy.aiExternal)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
                    .onTapGesture { showsExternal.toggle() }
            }
            .task(id: showsExternal ? revision : nil) {
                guard showsExternal else { return }
                await detectExternalApps()
            }
        }
        .task(id: revision) {
            statuses[.vision] = nil
            let result = await AIEngineDetection().status(for: .vision)
            guard !Task.isCancelled else { return }
            statuses[.vision] = result
        }
    }

    private func detectExternalApps() async {
        let detector = AIEngineDetection()
        await withTaskGroup(of: (AIEngine, AIEngineStatus).self) { group in
            for engine in AIEngine.allCases where engine != .vision {
                statuses[engine] = nil
                group.addTask { (engine, await detector.status(for: engine)) }
            }
            for await (engine, result) in group where !Task.isCancelled {
                statuses[engine] = result
            }
        }
    }

    private var localDescription: String {
        statuses[.vision]?.canAnalyze == false ? Copy.aiFallback : Copy.aiVision
    }

    private func status(_ engine: AIEngine) -> some View {
        let label: String = switch statuses[engine] {
        case nil: Copy.aiChecking
        case .localReady: Copy.aiReady
        case .detected: Copy.aiDetected
        case .missing: Copy.aiMissing
        case .denied: Copy.aiDenied
        case .timedOut: Copy.aiTimeout
        case .unavailable: Copy.aiUnavailable
        }
        return Text(label)
            .font(Typography.body)
            .foregroundStyle(Surface.textPrimary)
            .accessibilityIdentifier("aiStatus-\(engine.rawValue)")
    }
}
