#if DEBUG
import AppKit
import SwiftUI

/// This process has no ImageGalleryApp, model container, import queue or user settings.
@MainActor
final class DesignGalleryApp: NSObject, NSApplicationDelegate {
    private var window: NSWindow?

    static func main() {
        let delegate = DesignGalleryApp()
        let app = NSApplication.shared
        app.delegate = delegate
        app.setActivationPolicy(.regular)
        withExtendedLifetime(delegate) { app.run() }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        let menu = NSMenu()
        let application = NSMenu(title: "Design Gallery")
        application.addItem(withTitle: "Quit Design Gallery", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        let item = NSMenuItem()
        menu.addItem(item)
        item.submenu = application
        let edit = NSMenu(title: "Edit")
        edit.addItem(withTitle: "Undo", action: Selector(("undo:")), keyEquivalent: "z")
        edit.addItem(withTitle: "Redo", action: Selector(("redo:")), keyEquivalent: "Z")
        edit.addItem(.separator())
        edit.addItem(withTitle: "Cut", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        edit.addItem(withTitle: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        edit.addItem(withTitle: "Paste", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        edit.addItem(withTitle: "Select All", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        let editItem = NSMenuItem()
        menu.addItem(editItem)
        editItem.submenu = edit
        NSApp.mainMenu = menu

        let window = NSWindow(contentViewController: NSHostingController(rootView: DesignGallery()))
        window.title = "Design Gallery"
        window.identifier = NSUserInterfaceItemIdentifier("designGalleryWindow")
        window.isRestorable = false
        window.setContentSize(NSSize(width: 940, height: 660))
        if CommandLine.arguments.contains("--gallery-capture"), let screen = NSScreen.screens.first {
            let area = screen.visibleFrame
            window.setFrameOrigin(NSPoint(x: area.midX - window.frame.width / 2,
                                          y: area.midY - window.frame.height / 2))
        } else {
            window.center()
        }
        self.window = window
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
}

private struct DesignGallery: View {
    @State private var dark = CommandLine.arguments.contains("--gallery-dark")
    @State private var contrast = false
    @State private var compact = false
    private enum Page { case components, foundations, matrix, density }
    @State private var page = Page.components
    @State private var opaque = false
    @State private var simulateReducedMotion = false
    @State private var language = "zh-Hans"
    @State private var disabled = false
    @State private var dialog = false
    @State private var selected = 0
    @State private var note = ""
    @State private var template = "Alpine_{n}"
    @State private var rating = 3
    @State private var color: String? = "blue"
    @State private var tags: Set<String> = ["RAW"]
    private enum Feedback { case idle, progress, failure, recovered }
    @State private var feedback = Feedback.idle
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(spacing: 0) {
            controls
            Divider()
            ScrollView {
                VStack(alignment: .leading, spacing: Spacing.xl) {
                    switch page {
                    case .components:
                        palette
                        componentSamples
                    case .matrix:
                        GalleryStateMatrix(text: text, bundle: bundle)
                    case .density:
                        palette
                        GalleryMetricsComparison()
                    case .foundations:
                        GalleryFoundations()
                    }
                }
                .frame(maxWidth: compact ? 620 : 870)
                .padding(Spacing.xl)
                .frame(maxWidth: .infinity)
            }
            .environment(\.simulateIncreasedContrast, contrast)
            .environment(\.simulateReducedTransparency, page == .matrix && opaque)
            .environment(\.locale, Locale(identifier: language))
            .background(Surface.contentCanvas)
        }
        .frame(minWidth: 700, minHeight: 480)
        .foregroundStyle(Surface.textPrimary)
        .background(Surface.chrome)
        .transaction { transaction in
            if simulateReducedMotion || reduceMotion {
                transaction.animation = nil
                transaction.disablesAnimations = true
            }
        }
        .onAppear { applyAppearance() }
        .onChange(of: dark) { applyAppearance() }
        .onChange(of: contrast) { applyAppearance() }
        .sheet(isPresented: $dialog) {
            AppDialog(title: text("settingsResetConfirmTitle"), message: text("settingsResetConfirmMessage")) {
                EmptyView()
            } actions: {
                Button(text("cancel")) { dialog = false }
                    .sheetSecondaryActionStyle()
                    .keyboardShortcut(.cancelAction)
                    .accessibilityIdentifier("galleryCancel")
                Button(text("settingsResetConfirmAction")) {
                    note = ""
                    template = "Alpine_{n}"
                    rating = 3
                    color = "blue"
                    tags = ["RAW"]
                    selected = 0
                    feedback = .idle
                    dialog = false
                }
                .sheetPrimaryActionStyle()
                .keyboardShortcut(.defaultAction)
            }
        }
    }

    @ViewBuilder private var componentSamples: some View {
        HStack(alignment: .top, spacing: Spacing.lg) {
            panel("01", title: text("settingsCategoryLibrary")) { detail }
            panel("02", title: text("filter")) { filters }
        }
        actions
        Divider()
        HStack(spacing: Spacing.lg) {
            Text(verbatim: "Panel").font(Typography.panelTitle)
            Text(verbatim: "Group").font(Typography.panelGroupTitle)
            Text(verbatim: "Field").font(Typography.panelFieldValue)
            Text(verbatim: "Metadata").font(Typography.panelSupporting)
            Spacer()
            Text(verbatim: "\(Int(LayoutMetrics.compactControlHeight)) / \(Int(LayoutMetrics.controlHeight)) / \(Int(LayoutMetrics.navigationHeight)) pt")
                .font(Typography.captionMono)
        }
        .foregroundStyle(Surface.textSecondary)
        SelectionSamples(text: text, bundle: bundle).disabled(disabled)
    }

    private func pageToggle(_ target: Page, _ label: String, _ identifier: String) -> some View {
        Toggle(isOn: Binding(get: { page == target }, set: { page = $0 ? target : .components })) {
            Text(verbatim: label)
        }
        .accessibilityIdentifier(identifier)
    }

    private var controls: some View {
        HStack(spacing: Spacing.sm) {
            pageToggle(.components, "组件", "galleryComponents")
            pageToggle(.foundations, "基础样本", "galleryFoundations")
            pageToggle(.matrix, "状态矩阵", "galleryMatrix")
            pageToggle(.density, "密度对照", "galleryDensity")
            Spacer()
            if page == .components || page == .matrix {
                languagePicker
            }
            Toggle("深色", isOn: $dark).accessibilityIdentifier("galleryDark")
            Toggle("增强对比度", isOn: Binding(get: { contrast }, set: { value in
                increaseContrastOverride = value
                contrast = value
            })).accessibilityIdentifier("galleryContrast")
            Toggle("窄版", isOn: $compact).accessibilityIdentifier("galleryCompact")
            if page == .matrix {
                Toggle("减少透明度", isOn: $opaque).accessibilityIdentifier("galleryOpaque")
            }
            Toggle("减少动态效果", isOn: $simulateReducedMotion).accessibilityIdentifier("galleryReduceMotion")
            if page == .components {
                Toggle("禁用", isOn: $disabled).accessibilityIdentifier("galleryDisabled")
            }
        }
        .toggleStyle(.button)
        .padding(Spacing.lg)
    }

    private var languagePicker: some View {
        Picker("Language", selection: $language) {
            Text(verbatim: "简体中文").tag("zh-Hans")
            Text(verbatim: "繁體中文").tag("zh-Hant")
            Text(verbatim: "English").tag("en")
        }
        .labelsHidden().fixedSize().accessibilityIdentifier("galleryLanguage")
    }

    private var palette: some View {
        let samples: [(String, Color)] = [
            ("Chrome", Surface.chrome), ("Canvas", Surface.contentCanvas),
            ("Primary", Surface.textPrimary), ("Secondary", Surface.textSecondary),
            ("Link", InkPalette.link), ("Selection", SidebarAccent.selection),
            ("Replace", InkPalette.replacement)
        ]
        return HStack(spacing: Spacing.sm) {
            ForEach(samples, id: \.0) { name, color in
                VStack(alignment: .leading, spacing: Spacing.xs) {
                    RoundedRectangle(cornerRadius: Radius.sm)
                        .fill(color)
                        .overlay { RoundedRectangle(cornerRadius: Radius.sm).strokeBorder(Surface.separator) }
                        .frame(height: LayoutMetrics.controlHeight)
                    Text(verbatim: name)
                        .font(Typography.captionMono)
                        .foregroundStyle(Surface.textSecondary)
                }
            }
        }
    }

    private func panel<Content: View>(_ number: String, title: String,
                                      @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: PhotosChromeRhythm.inspectorSectionSpacing) {
            InspectorHeading(title: title) {
                Text(verbatim: number + "  /  Alpine Lake · 2026")
            }
            Divider()
            content().disabled(disabled)
        }
        .padding(PhotosChromeRhythm.horizontalInset)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Surface.chrome, in: RoundedRectangle(cornerRadius: Radius.md))
    }

    @ViewBuilder private var detail: some View {
        SidebarSelectableRow(systemImage: "photo.stack", title: text("settingsCategoryLibrary"),
                             count: 24, isSelected: selected == 0) { selected = 0 }
        SidebarSelectableRow(systemImage: "folder", title: "Alpine Lake",
                             count: 8, isSelected: selected == 1) { selected = 1 }
        InspectorSection(title: text("inspectorLabelNote")) {
            TextField(formPrompt: text("inspectorLabelNote"), text: $note)
                .accessibilityIdentifier("galleryNote")
                .formField()
            InspectorReadout(value: "Alpine Lake · DSC_000042.dng")
        }
        HStack {
            Text(verbatim: "RAW").font(Typography.captionMono)
                .padding(.horizontal, Spacing.sm).padding(.vertical, Spacing.xs)
                .photoThumbnailBadgeSurface(Capsule())
            InspectorReadout(value: "6,000 × 4,000   ·   24.2 MB")
        }
    }

    private var templateError: String? {
        guard !template.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return nil }
        let preview = try? BatchRenameTemplate.render(template: template, index: 1,
                                                      totalCount: 24, originalFilename: "DSC_000042")
        return preview == nil ? text("batchRenameTemplateInvalid") : nil
    }

    @ViewBuilder private var filters: some View {
        InspectorSection(title: text("batchRenameTemplateTitle")) {
            TextField(formPrompt: text("batchRenameTemplatePlaceholder"), text: $template)
                .accessibilityIdentifier("galleryTemplate")
                .formField(error: templateError)
        }
        InspectorSection(title: text("filterCategoryRating")) {
            InspectorRatingControl(rating: rating, identifier: "galleryRating", bundle: bundle) { rating = $0 }
        }
        InspectorSection(title: text("searchColor")) {
            BalancedChoiceLayout(spacing: Spacing.xxs) {
                ForEach(PhotoColorLabelPresentation.labels) { label in
                    ColorLabelSwatchButton(label: label, isSelected: color == label.value,
                                           identifier: "galleryColor-" + label.id) { color = color == label.value ? nil : label.value }
                }
            }
        }
        InspectorSection(title: text("tagLabel")) {
            HStack(spacing: Spacing.sm) {
                ForEach(["RAW", "35 mm", "ISO 100"], id: \.self) { tag in
                    ChoiceChip(title: tag, isSelected: tags.contains(tag), identifier: "galleryTag-" + tag, isTag: true) {
                        if !tags.insert(tag).inserted { tags.remove(tag) }
                    }
                }
            }
        }
    }

    private var actions: some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            HStack {
                FormActionButton(text("settingsResetAll"), emphasis: .secondary) { dialog = true }
                    .accessibilityIdentifier("galleryDialog")
                FormActionButton(text("settingsRestoreBackup"), emphasis: .replacement) { feedback = .failure }
                    .accessibilityIdentifier("galleryError")
                Spacer()
                FormActionButton(
                    text("settingsCreateBackup"),
                    emphasis: .primary,
                    loadingDescription: feedback == .progress ? text("a11yGridLoading") : nil
                ) { feedback = .progress }
                    .accessibilityIdentifier("galleryProgress")
            }
            Group {
                switch feedback {
                case .idle:
                    FeedbackPlaceholder(title: text("messageHistoryEmpty"), symbol: "tray")
                        .accessibilityIdentifier("galleryIdle")
                case .progress:
                    ProgressBanner(content: ProgressBannerContent(
                        title: text("settingsBackupRowTitle"), cancellingTitle: text("cancel"),
                        cancelTitle: text("cancel"), currentFilename: "Alpine Lake · DSC_000042.dng",
                        fraction: 0.62, isCancelling: false, accessibilityIdentifier: "galleryLoading",
                        cancelAccessibilityIdentifier: "galleryCancelProgress"
                    )) { feedback = .idle }
                case .failure:
                    StorageErrorBanner(message: text("libraryLockFailedTitle"),
                                       onRetry: { feedback = .recovered }, onDismiss: { feedback = .idle },
                                       title: text("storageUnavailableTitle"), retryTitle: text("storageRetry"))
                        .accessibilityIdentifier("galleryFailure")
                case .recovered:
                    ToastView(message: "Demo · " + text("settingsRestoreComplete"), type: .success, duration: 2.5,
                              onDismiss: { feedback = .idle }, undoAction: nil, action: nil)
                        .accessibilityIdentifier("galleryRecovered")
                        .task {
                            do { try await Task.sleep(for: .seconds(2.5)) } catch {
                                // Task.sleep only throws CancellationError;
                                // the demo view disappeared before the toast expired.
                                return
                            }
                            if feedback == .recovered { feedback = .idle }
                        }
                }
            }
            .frame(maxWidth: compact ? 320 : FeedbackPresentationMetrics.maximumWidth, minHeight: 78)
            .frame(maxWidth: .infinity)
            .animation(Animations.resolved(Animations.transientPresentation, reduceMotion: reduceMotion || simulateReducedMotion), value: feedback)
        }
        .disabled(disabled)
    }

    private var bundle: Bundle {
        Bundle.main.path(forResource: language, ofType: "lproj").flatMap(Bundle.init(path:)) ?? .main
    }

    private func text(_ key: String) -> String {
        bundle.localizedString(forKey: key, value: nil, table: nil)
    }

    private func applyAppearance() {
        let name: NSAppearance.Name = contrast
            ? (dark ? .accessibilityHighContrastDarkAqua : .accessibilityHighContrastAqua)
            : (dark ? .darkAqua : .aqua)
        NSApp.appearance = NSAppearance(named: name)
    }
}
private struct SelectionSamples: View {
    let text: (String) -> String
    let bundle: Bundle
    @State private var mode = TagMatchMode.any
    @State private var appearance = AppearanceMode.light
    @State private var filename = true
    @State private var startDate = true

    var body: some View {
        HStack(spacing: Spacing.lg) {
            Toggle("", isOn: $filename)
                .settingsSwitch(text("settingsThumbnailShowFilenameTitle"))
                .accessibilityIdentifier("gallerySwitch")
            Toggle(text("filterStartDate"), isOn: $startDate)
                .filterCheckbox()
                .accessibilityIdentifier("galleryCheckbox")
            TagMatchPicker(mode: $mode, bundle: bundle)
            SettingsSegmentedControl(
                options: AppearanceMode.allCases, selection: $appearance,
                label: { galleryAppearanceTitle($0, text) }, accessibilityLabel: text("settingsAppearanceLabel"),
                accessibilityIdentifier: "gallerySegments", totalWidth: SettingsLayoutMetrics.valueWidth
            )
        }
    }
}
#endif
