import SwiftUI

struct CaptureDateEditorSheet: View {
    @State private var session: PhotoEditingSession
    private var count: Int { session.photos.count }
    /// Returns whether the date was persisted. Keeping the sheet open on a
    /// failed write preserves the user's chosen value so they can retry.
    let onApply: ([Photo], Date) -> Bool

    @State private var date: Date
    @Environment(\.dismiss) private var dismiss

    init(photos: [Photo], initialDate: Date, onApply: @escaping ([Photo], Date) -> Bool) {
        self._session = State(initialValue: PhotoEditingSession(photos: photos))
        self.onApply = onApply
        self._date = State(initialValue: initialDate)
    }

    var body: some View {
        AppDialog(title: Copy.Detail.captureDateEditorTitle, message: Copy.Detail.captureDateEditorCount(count)) {
            DatePicker(
                Copy.Panel.inspectorLabelTakenAt,
                selection: $date,
                displayedComponents: [.date, .hourAndMinute]
            )
            .datePickerStyle(.field)
            .accessibilityIdentifier("batchCaptureDateEditor")

        } actions: {
            Button(Copy.Navigation.cancel) { session.end(); dismiss() }
                .sheetSecondaryActionStyle()
                .keyboardShortcut(.cancelAction)
            Button(Copy.Navigation.apply) {
                if session.apply({ onApply($0, date) }) {
                    dismiss()
                }
            }
            .sheetPrimaryActionStyle()
            .keyboardShortcut(.defaultAction)
            .accessibilityIdentifier("applyBatchCaptureDate")
        }
        .onAppear { session.begin() }
        .onDisappear { session.end() }
    }
}
