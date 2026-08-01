import SwiftUI

struct CaptureDateEditorSheet: View {
    let count: Int
    let onApply: (Date) -> Void

    @State private var date: Date
    @Environment(\.dismiss) private var dismiss

    init(count: Int, initialDate: Date, onApply: @escaping (Date) -> Void) {
        self.count = count
        self.onApply = onApply
        self._date = State(initialValue: initialDate)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.lg) {
            Text(Copy.captureDateEditorTitle)
                .font(.title2.weight(.semibold))
            Text(Copy.captureDateEditorCount(count))
                .foregroundStyle(.secondary)

            DatePicker(
                Copy.inspectorLabelTakenAt,
                selection: $date,
                displayedComponents: [.date, .hourAndMinute]
            )
            .datePickerStyle(.field)
            .accessibilityIdentifier("batchCaptureDateEditor")

            HStack {
                Spacer()
                Button(Copy.cancel) { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Button(Copy.apply) {
                    onApply(date)
                    dismiss()
                }
                .keyboardShortcut(.defaultAction)
                .accessibilityIdentifier("applyBatchCaptureDate")
            }
        }
        .padding(Spacing.xl)
        .frame(width: 420)
    }
}
