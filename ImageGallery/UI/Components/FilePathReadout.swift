import AppKit
import SwiftUI

/// The displayed text can truncate, but selection, help and copy use the original path.
struct FilePathReadout: View {
    let path: String
    let label: String
    let identifier: String
    var startsCollapsed = false
    @State private var expandedPath: String?
    private var expanded: Bool { expandedPath == path }

    var body: some View {
        ViewThatFits(in: .horizontal) {
            if !startsCollapsed {
                HStack(spacing: Spacing.xs) {
                    pathText.fixedSize()
                    Spacer(minLength: 0)
                    copyButton
                }
            }
            VStack(alignment: .leading, spacing: Spacing.xxs) {
                // Keep both controls above the text so expanding cannot push them offscreen.
                HStack(spacing: Spacing.xs) {
                    Button {
                        expandedPath = expanded ? nil : path
                    } label: {
                        Text(expanded
                             ? String(localized: "filterShowLess", defaultValue: "收起")
                             : collapsedTitle)
                            .font(Typography.panelAction)
                            .foregroundStyle(InkPalette.link)
                            .frame(minHeight: PhotosChromeRhythm.panelActionHeight)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .help(path)
                    .accessibilityIdentifier(identifier + "Toggle")
                    Spacer(minLength: 0)
                    copyButton
                }
                if expanded || !startsCollapsed {
                    pathText
                        .lineLimit(expanded ? nil : 2)
                        .truncationMode(.middle)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .onChange(of: path) { expandedPath = nil }
    }

    private var collapsedTitle: String {
        startsCollapsed ? Copy.Navigation.sidebarExpand : String(localized: "filterShowAll", defaultValue: "显示全部")
    }

    private var copyButton: some View {
        Button { copy() } label: {
            Image(systemName: IconNames.docOnDoc)
                .font(Typography.panelAction)
                .frame(width: PhotosChromeRhythm.panelActionHeight, height: PhotosChromeRhythm.panelActionHeight)
                .contentShape(Rectangle())
        }
        .buttonStyle(InspectorButtonStyle(shape: RoundedRectangle(cornerRadius: Radius.sm)))
        .accessibilityLabel("\(Copy.Navigation.copyAction) \(label)")
        .accessibilityIdentifier(identifier + "Copy")
        .help("\(Copy.Navigation.copyAction) \(label)")
    }

    private var pathText: some View {
        Text(verbatim: path)
            .lineSpacing(Spacing.xxs)
            .textSelection(.enabled)
            .help(path)
            .accessibilityIdentifier(identifier)
            .contextMenu { Button(Copy.Navigation.copyAction) { copy() } }
    }

    func copy(to pasteboard: NSPasteboard = .general) {
        pasteboard.clearContents()
        pasteboard.setString(path, forType: .string)
    }
}
