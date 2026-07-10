import SwiftUI

struct PhotosToolbar: View {
    @Binding var showSidebar: Bool
    @Binding var searchText: String
    @Binding var thumbnailSize: Double
    @Binding var sortOption: SortOption
    @Binding var viewMode: ViewMode
    @Binding var filterState: FilterState

    let folders: [Folder]
    let tags: [Tag]
    let title: String
    let selectedCount: Int
    let isInDuplicatesMode: Bool
    let onSearchSubmit: (String) -> Void
    let onMergeDuplicates: () -> Void
    let onRevealInFinder: () -> Void
    let onRotateLeft: () -> Void
    let onRotateRight: () -> Void
    let onMarkup: () -> Void

    @State private var showingFilter = false

    var body: some View {
        HStack(spacing: 12) {
            Button {
                showSidebar.toggle()
            } label: {
                Image(systemName: "sidebar.left")
            }
            .buttonStyle(.borderless)
            .help("显示或隐藏侧边栏")

            Text(title)
                .font(.system(size: 14, weight: .semibold))
                .lineLimit(1)
                .frame(minWidth: 72, alignment: .leading)

            Divider().frame(height: 20)

            zoomButton(systemName: "minus.magnifyingglass") {
                if let prev = ThumbnailDensity.smaller(than: thumbnailSize) {
                    thumbnailSize = prev.size
                }
            }
            .disabled(ThumbnailDensity.smaller(than: thumbnailSize) == nil)

            zoomButton(systemName: "plus.magnifyingglass") {
                if let next = ThumbnailDensity.larger(than: thumbnailSize) {
                    thumbnailSize = next.size
                }
            }
            .disabled(ThumbnailDensity.larger(than: thumbnailSize) == nil)

            Picker("显示方式", selection: $viewMode) {
                ForEach(ViewMode.allCases) { mode in
                    Image(systemName: mode.icon).tag(mode)
                }
            }
            .pickerStyle(.segmented)
            .frame(width: 104)

            Button {
                showingFilter.toggle()
            } label: {
                Image(systemName: filterState.isActive ? "line.3.horizontal.decrease.circle.fill" : "line.3.horizontal.decrease.circle")
            }
            .buttonStyle(.borderless)
            .popover(isPresented: $showingFilter) {
                FilterPanelView(
                    filterState: $filterState,
                    folders: folders,
                    tags: tags,
                    onClose: { showingFilter = false }
                )
            }
            .help(filterState.isActive ? "筛选：\(filterState.activeCount) 项" : "筛选")

            Menu {
                ForEach(SortOption.allCases) { option in
                    Button {
                        sortOption = option
                    } label: {
                        Label(option.label, systemImage: option == sortOption ? "checkmark" : "")
                    }
                }
            } label: {
                Image(systemName: "arrow.up.arrow.down")
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .help("排序")

            if isInDuplicatesMode {
                Button(action: onMergeDuplicates) {
                    Label("保留最新", systemImage: "checkmark.circle")
                }
                .buttonStyle(.borderless)
            }

            Menu {
                Button(action: onRotateLeft) {
                    Label("向左旋转", systemImage: "rotate.left")
                }
                .disabled(selectedCount == 0)

                Button(action: onRotateRight) {
                    Label("向右旋转", systemImage: "rotate.right")
                }
                .disabled(selectedCount == 0)

                Divider()

                Button(action: onRevealInFinder) {
                    Label("在 Finder 中显示", systemImage: "folder")
                }
                .disabled(selectedCount == 0)

                Button(action: onMarkup) {
                    Label("标注", systemImage: "pencil.tip.crop.circle")
                }
                .disabled(selectedCount == 0)
            } label: {
                Image(systemName: "ellipsis.circle")
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)

            Spacer(minLength: 16)

            searchField
        }
        .padding(.horizontal, 14)
        .frame(height: 52)
        .background(.bar)
    }

    private var searchField: some View {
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

    private func zoomButton(systemName: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemName)
        }
        .buttonStyle(.borderless)
    }
}
