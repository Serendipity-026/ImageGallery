# DS-02.1 字体测量与源码索引

| 角色或输入 | pt | 默认字体 PostScript 名 |
|---|---:|---|
| heroBackdropIcon | 48.0 | .SFNS-Light |
| audioWaveformIcon | 42.0 | .SFNS-Regular |
| sectionIcon | 32.0 | .SFNS-Light |
| documentTitle | 26.0 | .SFNS-Semibold |
| largeTitle | 22.0 | .SFNS-Semibold |
| settingsSectionTitle.titleSize | 18.0 | .SFNS-Semibold |
| panelHeading | 17.0 | .SFNS-Semibold |
| playbackActionIcon | 17.0 | .SFNS-Semibold |
| formTitle | 17.0 | .SFNS-Regular |
| documentHeading | 17.0 | .SFNS-Semibold |
| title3 | 15.0 | .SFNS-Medium |
| panelTitle | 15.0 | .SFNS-Semibold |
| documentSubheading | 15.0 | .SFNS-Semibold |
| chromeIndex | 13.0 | .SFNS-Semibold |
| headline | 13.0 | .SFNS-Bold |
| body | 13.0 | .SFNS-Medium |
| bodyMono | 13.0 | .SFNSMono-Medium |
| documentMinorHeading | 13.0 | .SFNS-Bold |
| documentCode | 13.0 | .SFNSMono-Regular |
| settingsRowTitle | 13.0 | .SFNS-Medium |
| settingsSectionTitle.headerSize | 13.0 | .SFNS-Semibold |
| NSFont.body | 13.0 | .SFNS-Regular |
| panelSectionTitle | 12.0 | .SFNS-Semibold |
| callout | 12.0 | .SFNS-Medium |
| supportingText | 12.0 | .SFNS-Regular |
| panelFieldValue | 12.0 | .SFNS-Regular |
| panelReadout | 12.0 | .SFNS-Regular |
| panelAction | 12.0 | .SFNS-Medium |
| settingsRowDescription | 12.0 | .SFNS-Regular |
| settingsSegment.false | 12.0 | .SFNS-Regular |
| settingsSegment.true | 12.0 | .SFNS-Medium |
| tableMetadata | 11.0 | .SFNS-Regular |
| subheadline | 11.0 | .SFNS-Medium |
| panelGroupTitle | 11.0 | .SFNS-Semibold |
| tableRatingFilledIcon | 11.0 | .SFNS-Regular |
| NSFont.smallBadge | 11.0 | .AppleSystemUIFontDemi |
| sidebarCount | 10.0 | .SFNS-Regular |
| caption | 10.0 | .SFNS-Medium |
| captionMono | 10.0 | .SFNS-Medium |
| caption2 | 10.0 | .SFNS-Medium |
| toolbarCountBadge | 10.0 | .SFNS-Semibold |
| panelFieldLabel | 10.0 | .SFNS-Regular |
| panelSupporting | 10.0 | .SFNS-Regular |
| sidebarSectionHeader | 10.0 | .SFNS-Semibold |
| sectionChevron | 9.0 | .SFNS-Semibold |
| tableRatingEmptyIcon | 7.0 | .SFNS-Regular |

## Typography 直接引用（208 处）

路径相对 ImageGallery 源码目录，箭头表示调用处显式指定的字重。

### audioWaveformIcon（1）

~~~text
Features/PhotoViewer/Playback/MediaPlaybackCanvas.swift:30
~~~

### body（30）

~~~text
Features/Filter/FilterPanelView+Fields.swift:280
Features/PhotoViewer/Playback/MediaPlaybackCanvas.swift:86
Features/PhotoViewer/Views/Detail/Markdown/MarkdownBlockView.swift:103
Features/PhotoViewer/Views/Detail/Markdown/MarkdownBlockView.swift:104
Features/PhotoViewer/Views/Detail/Markdown/MarkdownBlockView.swift:135
Features/PhotoViewer/Views/Detail/Markdown/MarkdownBlockView.swift:136
Features/PhotoViewer/Views/Detail/Markdown/MarkdownBlockView.swift:162
Features/PhotoViewer/Views/Detail/Markdown/MarkdownBlockView.swift:163
Features/PhotoViewer/Views/Detail/Markdown/MarkdownBlockView.swift:175
Features/PhotoViewer/Views/Detail/Markdown/MarkdownBlockView.swift:183
Features/PhotoViewer/Views/Detail/Markdown/MarkdownBlockView.swift:213
Features/PhotoViewer/Views/Detail/Markdown/MarkdownBlockView.swift:214
Features/PhotoViewer/Views/Detail/Markdown/MarkdownPaperView.swift:50
Features/PhotoViewer/Views/Zoomable/ZoomablePhotoView+LoadingState.swift:37
Features/PhotoViewer/Views/Zoomable/ZoomablePhotoView+LoadingState.swift:60
Features/PhotoViewer/Views/Zoomable/ZoomablePhotoView+LoadingState.swift:68
Features/PhotoViewer/Views/Zoomable/ZoomablePhotoView+LoadingState.swift:70
Features/Sheets/KeyboardShortcutsSheet.swift:122
Scenes/MainWindow/Workspace/Shell/AlbumOverview/AlbumOverviewView.swift:179
Scenes/MainWindow/Workspace/Sidebar/PhotosSidebar+Albums.swift:12 → medium
Scenes/Settings/Views/BrowserExtensionInstallSheet.swift:157
Scenes/Settings/Views/SettingsSidebar.swift:21 → semibold
Scenes/Settings/Views/SettingsSidebar.swift:21
UI/Components/Dialogs/AppDialog.swift:40
UI/Components/Dialogs/SheetActionStyle.swift:15 → medium
UI/Components/EmptyState/EmptyStateView+Body.swift:33
UI/Components/Feedback/ProgressBanner.swift:102 → semibold
UI/Components/Feedback/StorageErrorBanner.swift:71 → semibold
UI/Components/FormActionButton.swift:53
UI/Components/Sidebar/SidebarRow.swift:16
~~~

### bodyMono（2）

~~~text
Features/Sheets/BatchRenameSheet.swift:121
Features/Sheets/BatchRenameSheet.swift:125
~~~

### callout（8）

~~~text
Scenes/MainWindow/Root/Presentation/Sheets/SmartFolderCreateSheet.swift:103
Scenes/MainWindow/Workspace/Sidebar/PhotosSidebar+Rows.swift:111 → semibold
Scenes/MainWindow/Workspace/Sidebar/PhotosSidebar+Rows.swift:111
UI/Components/Feedback/ToastView.swift:118
UI/Components/Feedback/ToastView.swift:131
UI/Components/Feedback/ToastView.swift:147
UI/Components/Feedback/ToastView.swift:165 → semibold
UI/Components/Feedback/ToastView.swift:180 → semibold
~~~

### caption（43）

~~~text
Features/PhotoViewer/Playback/MediaPlaybackControls.swift:13
Features/PhotoViewer/Views/Zoomable/ZoomablePhotoView+LoadingState.swift:41
Features/Sheets/BatchRenameSheet.swift:92
Features/Sheets/BatchRenameSheet.swift:114
Features/Sheets/BatchRenameSheet.swift:139
Scenes/MainWindow/Root/Presentation/Sheets/SmartFolderCreateSheet.swift:106
Scenes/MainWindow/Workspace/Shell/AlbumOverview/AlbumOverviewView.swift:170 → semibold
Scenes/MainWindow/Workspace/Shell/DuplicateReviewView.swift:89
Scenes/MainWindow/Workspace/Shell/DuplicateReviewView.swift:97
Scenes/MainWindow/Workspace/Shell/DuplicateReviewView.swift:193
Scenes/MainWindow/Workspace/Shell/DuplicateReviewView.swift:209
Scenes/MainWindow/Workspace/Shell/DuplicateReviewView.swift:215
Scenes/MainWindow/Workspace/Shell/ListTimeline/PhotoListView.swift:153
Scenes/MainWindow/Workspace/Shell/ListTimeline/PhotoListView.swift:332
Scenes/MainWindow/Workspace/Shell/PhotosMainContent/PhotosMainContentView+Search.swift:23
Scenes/MainWindow/Workspace/Shell/PhotosMainContent/PhotosMainContentView+Search.swift:81
Scenes/MainWindow/Workspace/Shell/PhotosMainContent/PhotosMainContentView+Search.swift:92 → semibold
Scenes/MainWindow/Workspace/Shell/PhotosMainContent/PhotosMainContentView+Search.swift:105
Scenes/MainWindow/Workspace/Shell/PhotosMainContent/PhotosMainContentView+Search.swift:118
Scenes/MainWindow/Workspace/Shell/PhotosMainContent/PhotosMainContentView+Search.swift:233 → semibold
Scenes/MainWindow/Workspace/Shell/PhotosMainContent/PhotosMainContentView+Search.swift:358
Scenes/MainWindow/Workspace/Shell/PhotosMainContent/PhotosMainContentView+WorkspacePanel.swift:14
Scenes/MainWindow/Workspace/Shell/PhotosMainWindowView+Feedback.swift:146
Scenes/MainWindow/Workspace/Shell/PhotosMainWindowView+Feedback.swift:152 → medium
Scenes/MainWindow/Workspace/Shell/PhotosMainWindowView+Feedback.swift:153
Scenes/MainWindow/Workspace/Shell/PhotosMainWindowView+Feedback.swift:180
Scenes/MainWindow/Workspace/Sidebar/PhotosSidebar+Rows.swift:84
Scenes/MainWindow/Workspace/Sidebar/PhotosSidebar+Rows.swift:90
Scenes/MainWindow/Workspace/Toolbar/WorkspaceStatusBadge.swift:16
Scenes/MainWindow/Workspace/Toolbar/WorkspaceStatusBadge.swift:20
Scenes/Settings/Views/LibraryHealthCheckView.swift:43
Scenes/Settings/Views/LibraryHealthCheckView.swift:115
Scenes/Settings/Views/LibraryHealthCheckView.swift:138
Scenes/Settings/Views/LibraryHealthCheckView.swift:152
Scenes/Settings/Views/LibraryHealthCheckView.swift:173
Scenes/Settings/Views/SettingsView+Browser.swift:191
Scenes/Settings/Views/SettingsView+Browser.swift:231
UI/Components/Feedback/FeedbackSurface.swift:74 → semibold
UI/Components/Feedback/ProgressBanner.swift:106
UI/Components/Feedback/StorageErrorBanner.swift:74
UI/Components/Feedback/StorageErrorBanner.swift:88 → medium
UI/Components/FormField.swift:61
UI/Components/Sidebar/SidebarRow.swift:62 → semibold
~~~

### caption2（8）

~~~text
Features/Filter/FilterPanelView+Fields.swift:181 → semibold
Features/PhotoViewer/Views/Detail/Markdown/MarkdownBlockView.swift:114
Features/PhotoViewer/Views/PhotoViewerFilmstripView.swift:109 → semibold
Features/PhotoViewer/Views/PhotoViewerFilmstripView.swift:140 → medium
Features/PhotoViewer/Views/PhotoViewerFilmstripView.swift:293 → semibold
Scenes/MainWindow/Workspace/Shell/DuplicateReviewView.swift:174 → semibold
Scenes/Settings/Views/SettingsView+Advanced.swift:87
UI/Components/Sidebar/SidebarRow.swift:53
~~~

### captionMono（8）

~~~text
Features/PhotoViewer/Playback/MediaPlaybackControls.swift:71
Features/Sheets/KeyboardShortcutsSheet.swift:128
Scenes/MainWindow/Workspace/Shell/AlbumOverview/AlbumOverviewView.swift:186
Scenes/MainWindow/Workspace/Shell/TagOverviewView.swift:125
Scenes/Settings/Views/LibraryHealthCheckView.swift:119
Scenes/Settings/Views/SettingsView+Advanced.swift:28
Scenes/Settings/Views/SettingsView+Advanced.swift:74
Scenes/Settings/Views/SettingsView+Components+SettingRow.swift:158
~~~

### chromeIndex（3）

~~~text
Features/PhotoViewer/Views/PDFPageCounterView.swift:31
Features/PhotoViewer/Views/PhotoBottomCounterView.swift:22
Features/PhotoViewer/Views/Zoomable/PhotoViewerZoomFeedbackView.swift:10
~~~

### documentCode（3）

~~~text
Features/PhotoViewer/Views/Detail/Markdown/MarkdownBlockView.swift:21
Features/PhotoViewer/Views/Detail/Markdown/MarkdownBlockView.swift:119
Features/PhotoViewer/Views/Detail/Markdown/MarkdownBlockView.swift:179
~~~

### documentHeading（1）

~~~text
Features/PhotoViewer/Views/Detail/Markdown/MarkdownBlockView.swift:96
~~~

### documentMinorHeading（1）

~~~text
Features/PhotoViewer/Views/Detail/Markdown/MarkdownBlockView.swift:98
~~~

### documentSubheading（1）

~~~text
Features/PhotoViewer/Views/Detail/Markdown/MarkdownBlockView.swift:97
~~~

### documentTitle（1）

~~~text
Features/PhotoViewer/Views/Detail/Markdown/MarkdownBlockView.swift:95
~~~

### formTitle（1）

~~~text
Scenes/MainWindow/Root/Presentation/Sheets/SmartFolderCreateSheet.swift:143
~~~

### headline（5）

~~~text
Features/PhotoViewer/Playback/MediaPlaybackCanvas.swift:32
Features/PhotoViewer/Views/Detail/Markdown/MarkdownBlockView.swift:201
Features/PhotoViewer/Views/Detail/Markdown/MarkdownBlockView.swift:202
Features/Sheets/KeyboardShortcutsSheet.swift:94
Scenes/Settings/Views/LibraryHealthCheckView.swift:150
~~~

### heroBackdropIcon（1）

~~~text
Features/PhotoViewer/Views/Zoomable/ZoomablePhotoView+LoadingState.swift:57
~~~

### largeTitle（2）

~~~text
Features/PhotoViewer/Views/Detail/Markdown/MarkdownPaperView.swift:47
Scenes/MainWindow/Workspace/Shell/DuplicateReviewView.swift:264
~~~

### panelAction（4）

~~~text
Features/Filter/FilterPanelView.swift:124
Scenes/MainWindow/Workspace/Shell/DuplicateReviewView.swift:182
Scenes/MainWindow/Workspace/Shell/TagOverviewView.swift:120
UI/Components/Selection/ChoiceChip.swift:54
~~~

### panelFieldLabel（11）

~~~text
Features/Filter/FilterPanelView+Fields.swift:178
Features/Filter/FilterPanelView.swift:228
Features/PhotoViewer/Views/Inspector/BatchPhotoInfoInspectorView.swift:46
Features/PhotoViewer/Views/Inspector/BatchPhotoInfoInspectorView.swift:128
Features/PhotoViewer/Views/Inspector/BatchPhotoInfoInspectorView.swift:138
Features/PhotoViewer/Views/Inspector/BatchPhotoInfoInspectorView.swift:167
Features/PhotoViewer/Views/Inspector/BatchPhotoInfoInspectorView.swift:213
Features/PhotoViewer/Views/Inspector/PhotoInfoInspectorRows.swift:64
UI/Components/InspectorControls.swift:29
UI/Components/InspectorControls.swift:82
UI/Components/Selection/InspectorRatingControl.swift:31
~~~

### panelFieldValue（11）

~~~text
Features/Filter/FilterPanelView+Fields.swift:298
Features/Filter/FilterPanelView.swift:249
Features/PhotoViewer/Views/Inspector/BatchPhotoInfoInspectorView.swift:184
Features/PhotoViewer/Views/Inspector/PhotoInfoInspectorMenuViews.swift:40
Features/PhotoViewer/Views/Inspector/PhotoInfoInspectorMenuViews.swift:44
Features/PhotoViewer/Views/Inspector/PhotoInfoInspectorRows.swift:19
Features/PhotoViewer/Views/Inspector/PhotoInfoInspectorRows.swift:156
Features/PhotoViewer/Views/Inspector/PhotoInfoInspectorView.swift:101
Features/PhotoViewer/Views/Inspector/PhotoInfoInspectorView.swift:181
UI/Components/FormField.swift:50
UI/Components/Selection/ChoiceChip.swift:23
~~~

### panelGroupTitle（5）

~~~text
Features/Filter/FilterPanelView+Fields.swift:10
Features/PhotoViewer/Views/Inspector/PhotoInfoInspectorView.swift:231
Scenes/MainWindow/Workspace/Shell/PhotosMainWindowView+Feedback.swift:103
Scenes/MainWindow/Workspace/Shell/PhotosMainWindowView+Feedback.swift:112
UI/Components/InspectorControls.swift:65
~~~

### panelHeading（5）

~~~text
Scenes/MainWindow/Workspace/Shell/PhotosMainContent/PhotosMainContentView+Search.swift:7
Scenes/MainWindow/Workspace/Shell/PhotosMainContent/PhotosMainContentView+WorkspacePanel.swift:13
Scenes/MainWindow/Workspace/Shell/PhotosMainContent/PhotosMainContentView+WorkspacePanel.swift:22
Scenes/MainWindow/Workspace/Shell/PhotosMainWindowView+Feedback.swift:92
UI/Components/Dialogs/AppDialog.swift:33
~~~

### panelReadout（1）

~~~text
UI/Components/InspectorControls.swift:99
~~~

### panelSectionTitle（3）

~~~text
Scenes/MainWindow/Workspace/Shell/AlbumOverview/AlbumOverviewView.swift:120
Scenes/MainWindow/Workspace/Shell/DuplicateReviewView.swift:87
Scenes/MainWindow/Workspace/Shell/TagOverviewView.swift:95
~~~

### panelSupporting（12）

~~~text
Features/Filter/FilterPanelView+Fields.swift:31
Features/Filter/FilterPanelView+Fields.swift:55
Features/Filter/FilterPanelView+Fields.swift:74
Features/Filter/FilterPanelView+Fields.swift:86
Features/Filter/FilterPanelView+Fields.swift:155
Features/Filter/FilterPanelView.swift:39
Features/Filter/FilterPanelView.swift:64
Features/PhotoViewer/Views/Inspector/BatchPhotoInfoInspectorView.swift:41
Features/PhotoViewer/Views/Inspector/BatchPhotoInfoInspectorView.swift:93
Features/PhotoViewer/Views/Inspector/PhotoInfoInspectorRows.swift:101
Features/PhotoViewer/Views/Inspector/PhotoInfoInspectorView.swift:149
UI/Components/InspectorControls.swift:15
~~~

### panelTitle（1）

~~~text
UI/Components/InspectorControls.swift:11
~~~

### playbackActionIcon（1）

~~~text
Features/PhotoViewer/Playback/MediaPlaybackControls.swift:57
~~~

### sectionChevron（2）

~~~text
Scenes/MainWindow/Workspace/Sidebar/PhotosSidebar+SectionHeader.swift:53
Scenes/MainWindow/Workspace/Sidebar/PhotosSidebar+SectionHeader.swift:89
~~~

### sectionIcon（3）

~~~text
Scenes/MainWindow/Root/Presentation/Sheets/SmartFolderCreateSheet.swift:67
Scenes/MainWindow/Workspace/Shell/AlbumOverview/AlbumCoverImage.swift:40
Scenes/Settings/Views/LibraryHealthCheckView.swift:147
~~~

### settingsRowDescription（10）

~~~text
Scenes/Settings/Views/BrowserExtensionInstallSheet.swift:36
Scenes/Settings/Views/BrowserExtensionInstallSheet.swift:53
Scenes/Settings/Views/BrowserExtensionInstallSheet.swift:62
Scenes/Settings/Views/BrowserExtensionInstallSheet.swift:70
Scenes/Settings/Views/BrowserExtensionInstallSheet.swift:79
Scenes/Settings/Views/BrowserExtensionInstallSheet.swift:86
Scenes/Settings/Views/BrowserExtensionInstallSheet.swift:159
Scenes/Settings/Views/SettingsView+Browser.swift:262
Scenes/Settings/Views/SettingsView+Components+SettingRow.swift:151
Scenes/Settings/Views/SettingsView+Components+SettingRow.swift:209
~~~

### settingsRowTitle（1）

~~~text
Scenes/Settings/Views/SettingsView+Components+SettingRow.swift:145
~~~

### settingsSectionTitle（2）

~~~text
Scenes/Settings/Views/SettingsView+Components+SettingRow.swift:28
Scenes/Settings/Views/SettingsView+Components+SettingRow.swift:77
~~~

### settingsSegment（1）

~~~text
Scenes/Settings/Views/SettingsSegmentedControl.swift:94
~~~

### sidebarCount（1）

~~~text
UI/Components/Sidebar/SidebarRow.swift:69
~~~

### sidebarSectionHeader（1）

~~~text
Scenes/MainWindow/Workspace/Sidebar/PhotosSidebar+SectionHeader.swift:105
~~~

### subheadline（4）

~~~text
Features/Sheets/BatchRenameSheet.swift:89
Features/Sheets/BatchRenameSheet.swift:110
Scenes/MainWindow/Root/Presentation/Sheets/SmartFolderCreateSheet.swift:82
Scenes/MainWindow/Root/Presentation/Sheets/SmartFolderCreateSheet.swift:99
~~~

### supportingText（1）

~~~text
UI/Components/Feedback/FeedbackSurface.swift:60
~~~

### tableMetadata（2）

~~~text
Scenes/MainWindow/Workspace/Shell/ListTimeline/PhotoListView.swift:80
Scenes/MainWindow/Workspace/Shell/ListTimeline/PhotoListView.swift:93
~~~

### tableRatingEmptyIcon（2）

~~~text
Scenes/MainWindow/Workspace/Shell/ListTimeline/PhotoListView.swift:114
UI/Components/Selection/InspectorRatingControl.swift:19
~~~

### tableRatingFilledIcon（2）

~~~text
Scenes/MainWindow/Workspace/Shell/ListTimeline/PhotoListView.swift:114
UI/Components/Selection/InspectorRatingControl.swift:19
~~~

### title3（2）

~~~text
Features/PhotoViewer/Playback/MediaPlaybackCanvas.swift:83
UI/Components/Feedback/StorageErrorBanner.swift:65
~~~

### toolbarCountBadge（1）

~~~text
UI/Components/Navigation/ToolbarIconStyle.swift:204
~~~

## AppKit 与局部系统字体

~~~text
Features/PhotoViewer/Views/Navigation/PhotoNavigationOverlay.swift:83  .font(.system(size: PhotoNavigationOverlayMetrics.iconSize, weight: .semibold))
Scenes/MainWindow/Workspace/Grid/Cell/NativePhotoBadgeView.swift:16  .font: NSFont.systemFont(ofSize: NSFont.smallSystemFontSize, weight: .semibold),
Scenes/MainWindow/Workspace/Grid/Cell/NativePhotoCollectionItem+Metadata.swift:89  .font: NSFont.systemFont(ofSize: 11, weight: .medium),
Scenes/MainWindow/Workspace/Grid/Cell/NativePhotoCollectionItem.swift:98  filenameLabel.font = NSFont.preferredFont(forTextStyle: .body)
Scenes/MainWindow/Workspace/Grid/Cell/NativePhotoCollectionItem.swift:137  hoverCaptionLabel.font = NSFont.systemFont(ofSize: 11, weight: .medium)
Scenes/MainWindow/Workspace/Shell/PhotosMainContent/PhotosMainContentView.swift:103  .font(.system(size: 1))
Scenes/MainWindow/Workspace/Shell/PhotosMainWindowView.swift:131  .font(.system(size: 1))
UI/Components/Navigation/ToolbarIconStyle.swift:97  font(.system(size: ToolbarIconStyle.symbolSize, weight: .regular))
~~~
