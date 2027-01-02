#if DEBUG
    import SwiftUI

    func galleryAppearanceTitle(_ mode: AppearanceMode, _ text: (String) -> String) -> String {
        switch mode {
        case .system: text("appearanceModeSystem")
        case .light: text("appearanceModeLight")
        case .dark: text("appearanceModeDark")
        }
    }

    /// Both columns read one sample. Only the first can mutate it.
    struct GalleryStateMatrix: View {
        let text: (String) -> String
        let bundle: Bundle
        @State private var mode = TagMatchMode.any
        @State private var appearance = AppearanceMode.light
        @State private var filename = true
        @State private var date = false
        @State private var rating: Int? = nil
        @State private var raw = true
        @State private var template = "Alpine_{n}"
        @State private var busy = false
        private var preferences = OverlayPreferences()

        init(text: @escaping (String) -> String, bundle: Bundle) {
            self.text = text
            self.bundle = bundle
        }

        private var invalid: Bool {
            guard !template.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return false }
            return
                (try? BatchRenameTemplate.render(
                    template: template, index: 1, totalCount: 24,
                    originalFilename: "DSC_000042")) == nil
        }

        private var material: String {
            switch preferences.rendering {
            case .highContrast: "增强对比度"
            case .opaque: "不透明"
            case .material: "材质"
            }
        }

        var body: some View {
            VStack(alignment: .leading, spacing: Spacing.lg) {
                HStack {
                    Text(verbatim: "状态矩阵").font(Typography.panelHeading)
                    Spacer()
                    Text(verbatim: "左侧操作同步到右侧 · 方向键切换选项")
                        .font(Typography.supportingText).foregroundStyle(Surface.textSecondary)
                }
                HStack(alignment: .top, spacing: Spacing.lg) {
                    column(locked: false)
                    column(locked: true)
                }
                HStack {
                    Image(systemName: "square.on.square")
                    Text(verbatim: "反馈底色 · " + material).accessibilityIdentifier("matrixMaterial")
                    Spacer()
                    Text(verbatim: busy ? text("a11yGridLoading") : text("messageHistoryEmpty"))
                }
                .font(Typography.panelFieldValue)
                .padding(Spacing.lg)
                .feedbackSurface()
            }
        }

        private func ratingAndTagRow(id: String) -> some View {
            HStack {
                InspectorRatingControl(rating: rating, identifier: id + "Rating", bundle: bundle) {
                    rating = $0
                }
                Spacer()
                ChoiceChip(title: "RAW", isSelected: raw, identifier: id + "Tag", isTag: true) { raw.toggle() }
            }
        }

        private func column(locked: Bool) -> some View {
            let id = locked ? "locked" : "live"
            return VStack(alignment: .leading, spacing: Spacing.md) {
                Text(verbatim: locked ? "禁用" : "可操作").font(Typography.panelTitle)
                Divider()
                Group {
                    TextField(formPrompt: text("batchRenameTemplatePlaceholder"), text: $template)
                        .accessibilityIdentifier(id + "Template")
                        .formField(error: invalid ? text("batchRenameTemplateInvalid") : nil)
                    HStack {
                        Text(verbatim: text("settingsThumbnailShowFilenameTitle"))
                        Spacer()
                        Toggle("", isOn: $filename)
                            .settingsSwitch(text("settingsThumbnailShowFilenameTitle"))
                            .accessibilityIdentifier(id + "Switch")
                    }
                    HStack {
                        Toggle(text("filterStartDate"), isOn: $date).filterCheckbox()
                            .accessibilityIdentifier(id + "Date")
                        Spacer()
                        TagMatchPicker(mode: $mode, bundle: bundle)
                    }
                    SettingsSegmentedControl(
                        options: AppearanceMode.allCases, selection: $appearance,
                        label: { galleryAppearanceTitle($0, text) },
                        accessibilityLabel: text("settingsAppearanceLabel"),
                        accessibilityIdentifier: id + "Segments", totalWidth: 264
                    )
                    ratingAndTagRow(id: id)
                    Divider()
                    HStack {
                        FormActionButton(
                            text("apply"), emphasis: .primary,
                            loadingDescription: busy ? text("a11yGridLoading") : nil
                        ) { busy = true }
                        .accessibilityIdentifier(id + "Start")
                        .disabled(invalid || template.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                        FormActionButton(text("cancel"), emphasis: .secondary) { busy = false }
                            .accessibilityIdentifier(id + "Cancel")
                            .disabled(!busy)
                    }
                }
                .disabled(locked)
            }
            .font(Typography.panelFieldValue)
            .padding(Spacing.lg)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Surface.chrome, in: RoundedRectangle(cornerRadius: Radius.md))
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier(id + "Column")
        }
    }
#endif
