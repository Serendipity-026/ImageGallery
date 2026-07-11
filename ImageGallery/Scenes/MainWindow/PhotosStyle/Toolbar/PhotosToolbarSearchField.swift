import SwiftUI

struct PhotosToolbarSearchField: View {
    @Binding var searchText: String
    let onSearchSubmit: (String) -> Void

    var body: some View {
        HStack(spacing: 7) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(.secondary)

            TextField("搜索 #标签 @文件夹 rating:>=4", text: $searchText)
                .textFieldStyle(.plain)
                .onSubmit { onSearchSubmit(searchText) }
                .help("搜索 #标签、@文件夹、rating:>=4 或普通文本")

            if !searchText.isEmpty {
                Button {
                    searchText = ""
                    onSearchSubmit("")
                } label: {
                    Image(systemName: "xmark.circle.fill")
                }
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)
                .help("清除搜索")
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .frame(width: 320)
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(.quaternary.opacity(0.22))
        )
        .controlSize(.small)
    }
}
