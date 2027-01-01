//
//  PhotosSearchFilterMenus.swift
//  ImageGallery
//
//  Filter menus shown inside the search panel.
//

import SwiftUI

struct PhotosSearchFilterMenus: View {
    @Bindable var model: ContentViewModel
    let isDisabled: Bool

    var body: some View {
        HStack(spacing: Spacing.sm) {
            Menu(String(localized: "searchFileType", defaultValue: "文件类型")) {
                Button {
                    var filter = model.filterState
                    filter.setMediaKind(nil)
                    model.setFilterState(filter)
                } label: {
                    searchMenuItem(String(localized: "searchAllTypes", defaultValue: "全部类型"),
                                   selected: model.filterState.mediaKinds.isEmpty)
                }
                ForEach(LibraryMediaKind.allCases, id: \.rawValue) { kind in
                    Button {
                        var filter = model.filterState
                        filter.setMediaKindOption(kind, selected: !filter.mediaKinds.contains(kind))
                        model.setFilterState(filter)
                    } label: {
                        searchMenuItem(kind.sidebarTitle, selected: model.filterState.mediaKinds.contains(kind))
                    }
                }
            }
            .accessibilityIdentifier("searchMenuType")
            Menu(String(localized: "searchProjects", defaultValue: "项目")) {
                if model.grid.folders.isEmpty { Text(String(localized: "searchNoProjects", defaultValue: "没有项目")) }
                ForEach(model.grid.folders, id: \.id) { folder in
                    Button {
                        var filter = model.filterState
                        if !filter.folders.insert(folder.id).inserted { filter.folders.remove(folder.id) }
                        model.setFilterState(filter)
                    } label: {
                        searchMenuItem(folder.name, selected: model.filterState.folders.contains(folder.id))
                    }
                }
            }
            .accessibilityIdentifier("searchMenuProjects")
            Menu(String(localized: "searchTags", defaultValue: "标签")) {
                if model.grid.allTags.isEmpty { Text(String(localized: "searchNoTags", defaultValue: "没有标签")) }
                ForEach(model.grid.allTags, id: \.id) { tag in
                    Button {
                        var filter = model.filterState
                        if !filter.tags.insert(tag.id).inserted { filter.tags.remove(tag.id) }
                        model.setFilterState(filter)
                    } label: {
                        searchMenuItem(tag.name, selected: model.filterState.tags.contains(tag.id))
                    }
                }
            }
            .accessibilityIdentifier("searchMenuTags")
            Menu(String(localized: "searchRating", defaultValue: "评分")) {
                Button {
                    var filter = model.filterState
                    filter.setRatingFilter(minimum: 0)
                    model.setFilterState(filter)
                } label: {
                    searchMenuItem(String(localized: "searchAnyRating", defaultValue: "不限评分"),
                                   selected: model.filterState.minRating == 0 && !model.filterState.unratedOnly)
                }
                Button {
                    var filter = model.filterState
                    filter.setUnratedOnly()
                    model.setFilterState(filter)
                } label: {
                    searchMenuItem(String(localized: "filterUnrated", defaultValue: "未评分"),
                                   selected: model.filterState.unratedOnly)
                }
                ForEach(1...5, id: \.self) { rating in
                    Button {
                        var filter = model.filterState
                        filter.setRatingFilter(minimum: rating)
                        model.setFilterState(filter)
                    } label: {
                        searchMenuItem("\(rating) ★ 及以上", selected: model.filterState.minRating == rating)
                    }
                }
            }
            .accessibilityIdentifier("searchMenuRating")
            Menu(String(localized: "searchColor", defaultValue: "色标")) {
                Button {
                    var filter = model.filterState
                    filter.colorLabel = nil
                    model.setFilterState(filter)
                } label: {
                    searchMenuItem(String(localized: "searchAnyColor", defaultValue: "不限色标"),
                                   selected: model.filterState.colorLabels.isEmpty)
                }
                ForEach(PhotoColorLabelPresentation.labels) { label in
                    Button {
                        var filter = model.filterState
                        let value = label.value ?? "none"
                        if !filter.colorLabels.insert(value).inserted { filter.colorLabels.remove(value) }
                        model.setFilterState(filter)
                    } label: {
                        searchMenuItem(label.name, selected: model.filterState.colorLabels.contains(label.value ?? "none"))
                    }
                }
            }
            .accessibilityIdentifier("searchMenuColor")
        }
        .controlSize(.small)
        .font(Typography.panelFieldValue)
        .disabled(isDisabled)
    }

    @ViewBuilder
    private func searchMenuItem(_ title: String, selected: Bool) -> some View {
        if selected { Label(title, systemImage: "checkmark").accessibilityAddTraits(.isSelected) }
        else { Text(title) }
    }
}
