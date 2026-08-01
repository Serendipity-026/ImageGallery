//
//  SettingsView+Section.swift
//  ImageGallery
//
//  Thin wrapper around the native Form section and footer treatment.
//

import Foundation
import SwiftUI

struct SettingsSection<Content: View>: View {
    let title: String
    let subtitle: String?
    @ViewBuilder let content: () -> Content

    init(
        title: String,
        subtitle: String? = nil,
        @ViewBuilder content: @escaping () -> Content
    ) {
        self.title = title
        self.subtitle = subtitle
        self.content = content
    }

    var body: some View {
        Section {
            content()
        } footer: {
            if let subtitle = subtitle {
                Text(subtitle)
                    .frame(maxWidth: 420, alignment: .leading)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}
