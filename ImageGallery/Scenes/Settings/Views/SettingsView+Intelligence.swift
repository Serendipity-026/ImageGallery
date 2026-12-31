import SwiftUI

struct AISettingsView: View {
    @State private var showsExternal = false
    @State private var revision = 0
    @State private var statuses: [AIEngine: AIEngineStatus] = [:]

    var body: some View {
        SettingsPane(title: Copy.AI.aiTitle) {
            SettingsSection(Copy.AI.aiLocal) {
                SettingsRow(title: "Apple Vision", description: localDescription) {
                    status(.vision)
                }
            }
            SettingsRow(title: Copy.AI.aiDetection, description: Copy.AI.aiPrivacy) {
                FormActionButton(Copy.AI.aiRefresh, emphasis: .secondary) {
                    revision += 1
                }
                .disabled(statuses[.vision] == nil)
                .accessibilityIdentifier("aiRefresh")
            }
            DisclosureGroup(isExpanded: $showsExternal) {
                SettingsRow(title: "ChatGPT / Codex", showsDivider: true) { status(.codex) }
                SettingsRow(title: "DeepSeek Harness", showsDivider: true) { status(.deepSeek) }
                SettingsRow(title: "WorkBuddy") { status(.workBuddy) }
                Text(Copy.AI.aiScope)
                    .font(Typography.settingsRowDescription)
                    .foregroundStyle(Surface.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            } label: {
                Text(Copy.AI.aiExternal)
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
        statuses[.vision]?.canAnalyze == false ? Copy.AI.aiFallback : Copy.AI.aiVision
    }

    private func status(_ engine: AIEngine) -> some View {
        let label: String = switch statuses[engine] {
        case nil: Copy.AI.aiChecking
        case .localReady: Copy.AI.aiReady
        case .detected: Copy.AI.aiDetected
        case .missing: Copy.AI.aiMissing
        case .denied: Copy.AI.aiDenied
        case .timedOut: Copy.AI.aiTimeout
        case .unavailable: Copy.AI.aiUnavailable
        }
        return Text(label)
            .font(Typography.body)
            .foregroundStyle(Surface.textPrimary)
            .accessibilityIdentifier("aiStatus-\(engine.rawValue)")
    }
}
