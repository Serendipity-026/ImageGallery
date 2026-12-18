import AppKit
import SwiftUI
import Testing
@testable import ImageGallery

@MainActor
struct NumericTypographyTests {
    private func width(_ view: some View) -> CGFloat {
        NSHostingView(rootView: view).fittingSize.width
    }

    @Test func pdfCounterKeepsItsWidthAcrossDigitBoundaries() {
        let indices = [0, 8, 9, 98, 99, 119]
        let pageWidths = indices.map {
            width(PDFPageCounterView(position: PDFPagePosition(pageIndex: $0, pageCount: 120)))
        }
        #expect(pageWidths[0] > 0)
        #expect(Set(pageWidths).count == 1)
    }

    @Test func mediaTimecodeAndMetadataUseTabularDigits() {
        let labels = [0, 59, 60, 3599, 3600, 35999, 36000].map {
            MediaPlaybackTime.label(position: Double($0), duration: 36000)
        }
        let widths = labels.map { width(Text(verbatim: $0).font(Typography.captionMono)) }
        #expect(Set(widths).count == 1)
        for font in [Typography.tableMetadata, Typography.panelReadout,
                     Typography.toolbarCountBadge, Typography.sidebarCount] {
            #expect(width(Text("111").font(font)) == width(Text("888").font(font)))
        }
    }

    @Test func commonFileSizesFitTheNumericColumn() {
        for bytes: Int64 in [128, 999_000, 987_650_000, 123_450_000_000, 9_999_000_000_000] {
            let size = FileSizeFormatter.format(bytes)
            #expect(width(Text(verbatim: size).font(Typography.tableMetadata)) < LayoutMetrics.tableSizeColumn)
        }
    }

    @Test func simplifiedListDatesPadMonthAndDayAndFitTheColumn() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .current
        let locale = Locale(identifier: "zh_Hans_CN")
        let dates = try [1, 11].map { month in
            let parts = DateComponents(year: 2026, month: month, day: month, hour: 13, minute: 7)
            return try #require(calendar.date(from: parts))
        }
        let values = dates.map { DateFormatters.listDateTime($0, locale: locale) }
        #expect(values[0].contains("2026/01/01"))
        #expect(values[1].contains("2026/11/11"))
        let widths = values.map { width(Text(verbatim: $0).font(Typography.tableMetadata)) }
        #expect(widths[0] == widths[1])
        #expect(widths[0] < LayoutMetrics.tableDateColumn)
    }
}
