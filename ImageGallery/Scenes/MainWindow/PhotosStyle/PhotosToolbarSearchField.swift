import SwiftUI

struct PhotosToolbarSearchField: View {
    @Binding var searchText: String
    let onSearchSubmit: (String) -> Void

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(.secondary)

            TextField("搜索 #标签 @文件夹 rating:>=4", text: $searchText)
                .textFieldStyle(.plain)
                .onSubmit { onSearchSubmit(searchText) }

            if !searchText.isEmpty {
                Button {
                    searchText = ""
                    onSearchSubmit("")
                } label: {
                    Image(systemName: "xmark.circle.fill")
                }
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .frame(width: 300)
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(.quaternary.opacity(0.35))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .stroke(.separator.opacity(0.45), lineWidth: 0.5)
        )
    }
}
