import AppKit
import SwiftUI

/// The displayed text can truncate, but selection, help and copy use the original path.
struct FilePathReadout: View {
    let path: String
    let label: String
    let identifier: String
    @State private var expanded = false

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: Spacing.xs) {
                pathText.fixedSize()
                Spacer(minLength: 0)
                copyButton
            }
            VStack(alignment: .leading, spacing: Spacing.xxs) {
                // Keep both controls above the text so expanding cannot push them offscreen.
                HStack(spacing: Spacing.xs) {
                    Button {
                        expanded.toggle()
                    } label: {
                        Text(expanded
                             ? String(localized: "filterShowLess", defaultValue: "收起")
                             : String(localized: "filterShowAll", defaultValue: "显示全部"))
                            .font(Typography.panelAction)
                            .foregroundStyle(InkPalette.link)
                            .frame(minHeight: PhotosChromeRhythm.panelActionHeight)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier(identifier + "Toggle")
                    Spacer(minLength: 0)
                    copyButton
                }
                pathText
                    .lineLimit(expanded ? nil : 2)
                    .truncationMode(.middle)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .onChange(of: path) { expanded = false }
    }

    private var copyButton: some View {
        Button { copy() } label: {
            Image(systemName: IconNames.docOnDoc)
                .font(Typography.panelAction)
                .frame(width: PhotosChromeRhythm.panelActionHeight, height: PhotosChromeRhythm.panelActionHeight)
                .contentShape(Rectangle())
        }
        .buttonStyle(InspectorButtonStyle(shape: RoundedRectangle(cornerRadius: Radius.sm)))
        .accessibilityLabel("\(Copy.copyAction) \(label)")
        .accessibilityIdentifier(identifier + "Copy")
        .help("\(Copy.copyAction) \(label)")
    }

    private var pathText: some View {
        Text(verbatim: path)
            .lineSpacing(Spacing.xxs)
            .textSelection(.enabled)
            .help(path)
            .accessibilityIdentifier(identifier)
            .contextMenu { Button(Copy.copyAction) { copy() } }
    }

    func copy(to pasteboard: NSPasteboard = .general) {
        pasteboard.clearContents()
        pasteboard.setString(path, forType: .string)
    }
}
