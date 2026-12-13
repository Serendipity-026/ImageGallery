//
//  HighlightedText.swift
//  ImageGallery
import SwiftUI

struct HighlightedText: View {
    let text: String
    let query: String

    @ViewBuilder
    var body: some View {
        // The list uses this view for every visible row. Most browsing happens
        // without an active query, where allocating an AttributedString gives
        // no visual benefit and adds churn while the table scrolls.
        if query.isEmpty {
            Text(text)
        } else {
            Text(attributedString)
        }
    }

    private var attributedString: AttributedString {
        var attrStr = AttributedString(text)
        let lowerText = text.lowercased()
        let lowerQuery = query.lowercased()

        var searchStart = lowerText.startIndex
        while searchStart < lowerText.endIndex {
            guard let range = lowerText[searchStart...].range(of: lowerQuery) else { break }
            guard let attrRange = Range(range, in: attrStr) else {
                searchStart = range.upperBound
                continue
            }
            attrStr[attrRange].inlinePresentationIntent = .stronglyEmphasized
            attrStr[attrRange].underlineStyle = .single
            searchStart = range.upperBound
        }

        return attrStr
    }
}

#Preview("HighlightedText") {
    VStack(spacing: Spacing.xl) {
        HighlightedText(text: "我的猫照片.jpg", query: "猫")
        HighlightedText(text: "无匹配文字.png", query: "猫")
        HighlightedText(text: "Cat photo.jpg", query: "cat")
        HighlightedText(text: "多段匹配 cat vs Cat.jpg", query: "cat")
    }
    .padding()
    .frame(width: 300)
}
