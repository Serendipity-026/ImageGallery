import AppKit
import SwiftUI

/// Finder-style, reusable collection grid for the library's primary browsing
/// surface. SwiftUI owns its data and selection; AppKit owns the high-frequency
/// resize, reuse and pointer-selection work.
struct NativePhotosCollectionGrid: NSViewRepresentable {
    let photos: [Photo]
    @Binding var selection: SelectionState
    let thumbnailSize: Double
    let spacing: Double
    let cornerRadius: Double
    let showFilename: Bool
    let showRatingBadge: Bool
    let thumbnailCacheQuality: ThumbnailCacheQuality
    let thumbnailRefreshTokens: [UUID: UInt]
    let thumbnailRefreshRevision: UInt
    let visiblePhotosRevision: UInt
    let unavailablePhotoIDs: Set<UUID>
    @Binding var isDropTargeted: Bool
    let onDrop: ([NSItemProvider]) -> Bool
    let onDoubleTap: (Photo) -> Void
    let onDelete: (Photo) -> Void
    let onRevealInFinder: (Photo) -> Void
    let onRelink: (Photo) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    func makeNSView(context: Context) -> NSScrollView {
        let layout = NativePhotoGridFlowLayout()
        layout.scrollDirection = .vertical

        let collectionView = NativePhotoCollectionView()
        collectionView.collectionViewLayout = layout
        collectionView.isSelectable = true
        collectionView.allowsMultipleSelection = true
        collectionView.register(NativePhotoCollectionItem.self, forItemWithIdentifier: NativePhotoCollectionItem.identifier)
        collectionView.setDraggingSourceOperationMask(.copy, forLocal: false)
        collectionView.registerForDraggedTypes([.fileURL])

        let scrollView = NSScrollView()
        scrollView.drawsBackground = false
        scrollView.borderType = .noBorder
        scrollView.hasHorizontalScroller = false
        scrollView.hasVerticalScroller = true
        scrollView.autohidesScrollers = NSScroller.preferredScrollerStyle == .overlay
        scrollView.scrollerStyle = NSScroller.preferredScrollerStyle
        scrollView.documentView = collectionView

        context.coordinator.install(on: collectionView, layout: layout)
        context.coordinator.update(from: self)
        return scrollView
    }

    func updateNSView(_ scrollView: NSScrollView, context: Context) {
        guard let collectionView = scrollView.documentView as? NSCollectionView,
              let layout = collectionView.collectionViewLayout as? NativePhotoGridFlowLayout else {
            return
        }
        context.coordinator.install(on: collectionView, layout: layout)
        context.coordinator.update(from: self)
    }

    @MainActor
    final class Coordinator: NSObject, NSCollectionViewDelegate, NSCollectionViewDelegateFlowLayout {
        private enum Section: Hashable {
            case library
        }

        private weak var collectionView: NSCollectionView?
        private weak var layout: NativePhotoGridFlowLayout?
        private var dataSource: NSCollectionViewDiffableDataSource<Section, UUID>?
        private var photosByID: [UUID: Photo] = [:]
        private var orderedIDs: [UUID] = []
        private var presentation = Presentation()
        private var selectedIDs: Set<UUID> = []
        private var isSynchronizingSelection = false
        private var onSelectionChange: ((SelectionState) -> Void)?
        private var onDoubleTap: ((Photo) -> Void)?
        private var onDrop: (([NSItemProvider]) -> Bool)?
        private var isDropTargeted: Binding<Bool>?

        fileprivate func install(on collectionView: NSCollectionView, layout: NativePhotoGridFlowLayout) {
            guard self.collectionView !== collectionView else { return }
            self.collectionView = collectionView
            self.layout = layout
            collectionView.delegate = self
            if let collectionView = collectionView as? NativePhotoCollectionView {
                collectionView.onDoubleClick = { [weak self] indexPath in
                    self?.handleDoubleClick(at: indexPath)
                }
            }

            dataSource = NSCollectionViewDiffableDataSource<Section, UUID>(collectionView: collectionView) { [weak self] collectionView, indexPath, identifier in
                guard let self,
                      let photo = self.photosByID[identifier],
                      let item = collectionView.makeItem(
                        withIdentifier: NativePhotoCollectionItem.identifier,
                        for: indexPath
                      ) as? NativePhotoCollectionItem else {
                    return nil
                }
                item.apply(
                    photo: photo,
                    configuration: self.itemConfiguration(for: photo)
                )
                return item
            }
        }

        func update(from view: NativePhotosCollectionGrid) {
            let selection = view.$selection
            onSelectionChange = { selection.wrappedValue = $0 }
            onDoubleTap = view.onDoubleTap
            onDrop = view.onDrop
            isDropTargeted = view.$isDropTargeted
            selectedIDs = view.selection.selectedIDs

            let newIDs = view.photos.map(\.id)
            photosByID = Dictionary(uniqueKeysWithValues: view.photos.map { ($0.id, $0) })
            presentation = Presentation(
                thumbnailSize: CGFloat(view.thumbnailSize),
                spacing: CGFloat(view.spacing),
                cornerRadius: CGFloat(view.cornerRadius),
                showFilename: view.showFilename,
                showRatingBadge: view.showRatingBadge,
                thumbnailCacheQuality: view.thumbnailCacheQuality,
                thumbnailRefreshTokens: view.thumbnailRefreshTokens,
                unavailablePhotoIDs: view.unavailablePhotoIDs,
                onDelete: view.onDelete,
                onRevealInFinder: view.onRevealInFinder,
                onRelink: view.onRelink
            )
            configureLayout()

            guard let dataSource else { return }
            let snapshotIDs = dataSource.snapshot().itemIdentifiers
            if snapshotIDs != newIDs {
                var snapshot = NSDiffableDataSourceSnapshot<Section, UUID>()
                snapshot.appendSections([.library])
                snapshot.appendItems(newIDs, toSection: .library)
                dataSource.apply(snapshot, animatingDifferences: false)
                orderedIDs = newIDs
            } else {
                refreshVisibleItems()
            }
            synchronizeSelection()
        }

        private func configureLayout() {
            guard let layout else { return }
            let cellSize = max(96, min(360, presentation.thumbnailSize))
            let spacing = max(2, min(18, presentation.spacing))
            let labelHeight: CGFloat = presentation.showFilename ? 21 : 0
            layout.updateGridMetrics(
                preferredCellWidth: cellSize,
                minimumCellWidth: 96,
                labelHeight: labelHeight,
                spacing: spacing,
                sectionInset: NSEdgeInsets(top: 14, left: 16, bottom: 14, right: 16)
            )
        }

        private func refreshVisibleItems() {
            guard let collectionView else { return }
            for item in collectionView.visibleItems() {
                guard let item = item as? NativePhotoCollectionItem,
                      let photoID = item.representedPhotoID,
                      let photo = photosByID[photoID] else { continue }
                item.apply(photo: photo, configuration: itemConfiguration(for: photo))
            }
        }

        private func itemConfiguration(for photo: Photo) -> NativePhotoCollectionItem.Configuration {
            NativePhotoCollectionItem.Configuration(
                size: max(96, min(360, presentation.thumbnailSize)),
                cornerRadius: presentation.cornerRadius,
                showFilename: presentation.showFilename,
                showRatingBadge: presentation.showRatingBadge,
                thumbnailCacheQuality: presentation.thumbnailCacheQuality,
                thumbnailRefreshToken: presentation.thumbnailRefreshTokens[photo.id, default: 0],
                isUnavailable: presentation.unavailablePhotoIDs.contains(photo.id),
                onDelete: presentation.onDelete,
                onRevealInFinder: presentation.onRevealInFinder,
                onRelink: presentation.onRelink
            )
        }

        private func synchronizeSelection() {
            guard let collectionView else { return }
            let indexPaths = Set(orderedIDs.enumerated().compactMap { index, id in
                selectedIDs.contains(id) ? IndexPath(item: index, section: 0) : nil
            })
            guard collectionView.selectionIndexPaths != indexPaths else { return }
            isSynchronizingSelection = true
            collectionView.selectionIndexPaths = indexPaths
            isSynchronizingSelection = false
        }

        private func handleDoubleClick(at indexPath: IndexPath) {
            guard orderedIDs.indices.contains(indexPath.item),
                  let photo = photosByID[orderedIDs[indexPath.item]] else {
                return
            }
            onDoubleTap?(photo)
        }

        func collectionView(_ collectionView: NSCollectionView, didSelectItemsAt indexPaths: Set<IndexPath>) {
            publishNativeSelection(preferredIndexPath: indexPaths.first)
        }

        func collectionView(_ collectionView: NSCollectionView, didDeselectItemsAt indexPaths: Set<IndexPath>) {
            publishNativeSelection(preferredIndexPath: indexPaths.first)
        }

        private func publishNativeSelection(preferredIndexPath: IndexPath?) {
            guard !isSynchronizingSelection, let collectionView else { return }
            let selected = Set(collectionView.selectionIndexPaths.compactMap { indexPath in
                orderedIDs.indices.contains(indexPath.item) ? orderedIDs[indexPath.item] : nil
            })
            let preferredID = preferredIndexPath.flatMap { indexPath in
                orderedIDs.indices.contains(indexPath.item) ? orderedIDs[indexPath.item] : nil
            }
            let singleID = selected.count == 1 ? selected.first : nil
            onSelectionChange?(SelectionState(
                selectedIDs: selected,
                lastSelectedID: preferredID ?? singleID,
                selectedPhotoID: singleID
            ))
        }

        func collectionView(
            _ collectionView: NSCollectionView,
            validateDrop draggingInfo: NSDraggingInfo,
            proposedIndexPath: AutoreleasingUnsafeMutablePointer<NSIndexPath>,
            dropOperation: UnsafeMutablePointer<NSCollectionView.DropOperation>
        ) -> NSDragOperation {
            let containsFileURL = draggingInfo.draggingPasteboard.canReadObject(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true])
            isDropTargeted?.wrappedValue = containsFileURL
            return containsFileURL ? .copy : []
        }

        func collectionView(
            _ collectionView: NSCollectionView,
            acceptDrop draggingInfo: NSDraggingInfo,
            indexPath: IndexPath,
            dropOperation: NSCollectionView.DropOperation
        ) -> Bool {
            defer { isDropTargeted?.wrappedValue = false }
            guard let urls = draggingInfo.draggingPasteboard.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL] else {
                return false
            }
            return onDrop?(urls.map { NSItemProvider(object: $0 as NSURL) }) ?? false
        }

        func collectionView(_ collectionView: NSCollectionView, draggingSessionEndedAt screenPoint: NSPoint, dragOperation operation: NSDragOperation) {
            isDropTargeted?.wrappedValue = false
        }

        private struct Presentation {
            var thumbnailSize: CGFloat = 200
            var spacing: CGFloat = 8
            var cornerRadius: CGFloat = 8
            var showFilename = false
            var showRatingBadge = true
            var thumbnailCacheQuality: ThumbnailCacheQuality = .defaultValue
            var thumbnailRefreshTokens: [UUID: UInt] = [:]
            var unavailablePhotoIDs: Set<UUID> = []
            var onDelete: (Photo) -> Void = { _ in }
            var onRevealInFinder: (Photo) -> Void = { _ in }
            var onRelink: (Photo) -> Void = { _ in }
        }
    }
}

/// Keeps the visual grid density stable while a split-view sidebar animates.
/// A user-selected thumbnail size chooses the column count once. Subsequent
/// width changes resize the cells inside that count instead of allowing the
/// flow layout to drop or add a whole column at every threshold.
nonisolated struct NativePhotoGridColumnPolicy: Equatable, Sendable {
    private(set) var columnCount: Int?

    mutating func reset() {
        columnCount = nil
    }

    mutating func resolve(
        availableWidth: CGFloat,
        preferredCellWidth: CGFloat,
        minimumCellWidth: CGFloat,
        spacing: CGFloat,
        horizontalInsets: CGFloat
    ) -> (columnCount: Int, cellWidth: CGFloat)? {
        let usableWidth = availableWidth - horizontalInsets
        guard usableWidth > 0 else { return nil }

        if columnCount == nil {
            columnCount = max(1, Int((usableWidth + spacing) / (preferredCellWidth + spacing)))
        }

        var count = columnCount ?? 1
        while count > 1, cellWidth(for: count, usableWidth: usableWidth, spacing: spacing) < minimumCellWidth {
            count -= 1
        }
        columnCount = count
        return (count, max(1, cellWidth(for: count, usableWidth: usableWidth, spacing: spacing)))
    }

    private func cellWidth(for count: Int, usableWidth: CGFloat, spacing: CGFloat) -> CGFloat {
        (usableWidth - CGFloat(count - 1) * spacing) / CGFloat(count)
    }
}

@MainActor
fileprivate final class NativePhotoGridFlowLayout: NSCollectionViewFlowLayout {
    private var policy = NativePhotoGridColumnPolicy()
    private var preferredCellWidth: CGFloat = 200
    private var minimumCellWidth: CGFloat = 96
    private var labelHeight: CGFloat = 0

    func updateGridMetrics(
        preferredCellWidth: CGFloat,
        minimumCellWidth: CGFloat,
        labelHeight: CGFloat,
        spacing: CGFloat,
        sectionInset: NSEdgeInsets
    ) {
        let densityChanged = self.preferredCellWidth != preferredCellWidth ||
            self.minimumCellWidth != minimumCellWidth ||
            self.minimumInteritemSpacing != spacing ||
            !self.sectionInset.matches(sectionInset)
        let metricsChanged = densityChanged ||
            self.minimumLineSpacing != spacing ||
            self.labelHeight != labelHeight
        guard metricsChanged else { return }
        self.preferredCellWidth = preferredCellWidth
        self.minimumCellWidth = minimumCellWidth
        self.labelHeight = labelHeight
        self.minimumInteritemSpacing = spacing
        self.minimumLineSpacing = spacing
        self.sectionInset = sectionInset
        if densityChanged {
            policy.reset()
        }
        invalidateLayout()
    }

    override func prepare() {
        updateItemSizeForCurrentViewport()
        super.prepare()
    }

    override func shouldInvalidateLayout(forBoundsChange newBounds: NSRect) -> Bool {
        true
    }

    private func updateItemSizeForCurrentViewport() {
        guard let collectionView else { return }
        let viewportWidth = collectionView.enclosingScrollView?.contentView.bounds.width ?? collectionView.bounds.width
        guard let resolved = policy.resolve(
            availableWidth: viewportWidth,
            preferredCellWidth: preferredCellWidth,
            minimumCellWidth: minimumCellWidth,
            spacing: minimumInteritemSpacing,
            horizontalInsets: sectionInset.left + sectionInset.right
        ) else { return }

        let newSize = NSSize(width: resolved.cellWidth, height: resolved.cellWidth + labelHeight)
        if itemSize != newSize {
            itemSize = newSize
        }
    }
}

private extension NSEdgeInsets {
    func matches(_ other: NSEdgeInsets) -> Bool {
        top == other.top && left == other.left && bottom == other.bottom && right == other.right
    }
}

@MainActor
private final class NativePhotoCollectionItem: NSCollectionViewItem {
    static let identifier = NSUserInterfaceItemIdentifier("NativePhotoCollectionItem")

    struct Configuration {
        let size: CGFloat
        let cornerRadius: CGFloat
        let showFilename: Bool
        let showRatingBadge: Bool
        let thumbnailCacheQuality: ThumbnailCacheQuality
        let thumbnailRefreshToken: UInt
        let isUnavailable: Bool
        let onDelete: (Photo) -> Void
        let onRevealInFinder: (Photo) -> Void
        let onRelink: (Photo) -> Void
    }

    private let thumbnailView = NSImageView()
    private let filenameLabel = NSTextField(labelWithString: "")
    private let badgeLabel = NSTextField(labelWithString: "")
    private var imageTask: Task<Void, Never>?
    private var photo: Photo?
    private var configuration: Configuration?
    private var thumbnailSize: CGFloat = 200

    var representedPhotoID: UUID? { photo?.id }

    override func loadView() {
        view = NativePhotoCollectionItemView()
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        guard let rootView = view as? NativePhotoCollectionItemView else { return }

        thumbnailView.imageScaling = .scaleProportionallyUpOrDown
        thumbnailView.imageAlignment = .alignCenter
        thumbnailView.wantsLayer = true
        thumbnailView.layer?.masksToBounds = true

        filenameLabel.lineBreakMode = .byTruncatingMiddle
        filenameLabel.font = NSFont.preferredFont(forTextStyle: .caption1)
        filenameLabel.textColor = .secondaryLabelColor

        badgeLabel.alignment = .right
        badgeLabel.font = NSFont.systemFont(ofSize: NSFont.smallSystemFontSize, weight: .semibold)
        badgeLabel.textColor = .white
        badgeLabel.wantsLayer = true
        badgeLabel.layer?.backgroundColor = NSColor.black.withAlphaComponent(0.55).cgColor
        badgeLabel.layer?.cornerRadius = 8
        badgeLabel.isHidden = true

        rootView.addSubview(thumbnailView)
        rootView.addSubview(filenameLabel)
        rootView.addSubview(badgeLabel)
        rootView.menuProvider = { [weak self] in self?.makeContextMenu() }
        thumbnailView.translatesAutoresizingMaskIntoConstraints = false
        filenameLabel.translatesAutoresizingMaskIntoConstraints = false
        badgeLabel.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            thumbnailView.topAnchor.constraint(equalTo: rootView.topAnchor),
            thumbnailView.leadingAnchor.constraint(equalTo: rootView.leadingAnchor),
            thumbnailView.trailingAnchor.constraint(equalTo: rootView.trailingAnchor),
            thumbnailView.heightAnchor.constraint(equalTo: thumbnailView.widthAnchor),
            filenameLabel.topAnchor.constraint(equalTo: thumbnailView.bottomAnchor, constant: 4),
            filenameLabel.leadingAnchor.constraint(equalTo: rootView.leadingAnchor),
            filenameLabel.trailingAnchor.constraint(equalTo: rootView.trailingAnchor),
            badgeLabel.trailingAnchor.constraint(equalTo: thumbnailView.trailingAnchor, constant: -6),
            badgeLabel.topAnchor.constraint(equalTo: thumbnailView.topAnchor, constant: 6)
        ])
    }

    override func prepareForReuse() {
        super.prepareForReuse()
        imageTask?.cancel()
        imageTask = nil
        photo = nil
        configuration = nil
        representedObject = nil
        thumbnailView.image = nil
    }

    func apply(photo: Photo, configuration: Configuration) {
        let imageRequestChanged = self.photo?.id != photo.id ||
            self.configuration?.thumbnailCacheQuality != configuration.thumbnailCacheQuality ||
            self.configuration?.thumbnailRefreshToken != configuration.thumbnailRefreshToken
        self.photo = photo
        self.configuration = configuration
        thumbnailSize = configuration.size
        representedObject = photo.id
        if let rootView = view as? NativePhotoCollectionItemView {
            rootView.setAccessibilityElement(true)
            rootView.setAccessibilityRole(.group)
            rootView.setAccessibilityIdentifier("photoCell-\(photo.id.uuidString)")
            rootView.setAccessibilityLabel(photo.filename)
        }
        filenameLabel.stringValue = configuration.showFilename ? photo.filename : ""
        filenameLabel.isHidden = !configuration.showFilename
        thumbnailView.layer?.cornerRadius = configuration.cornerRadius
        updateBadge()
        updateSelectionAppearance()

        guard imageRequestChanged else { return }
        imageTask?.cancel()
        thumbnailView.image = NSImage(systemSymbolName: "photo", accessibilityDescription: nil)
        let photoID = photo.id
        let url = photo.fileURL
        let maxPixelSize = ThumbnailRenderConfiguration.cachePixelSize(quality: configuration.thumbnailCacheQuality)
        imageTask = Task { [weak self] in
            let image = await ImageLoader.loadImageAsync(at: url, maxPixelSize: maxPixelSize)
            guard !Task.isCancelled,
                  self?.photo?.id == photoID else { return }
            self?.thumbnailView.image = image
        }
    }

    override var isSelected: Bool {
        didSet { updateSelectionAppearance() }
    }

    private func makeContextMenu() -> NSMenu? {
        guard photo != nil, let configuration else { return nil }
        let menu = NSMenu()
        let reveal = NSMenuItem(title: "在 Finder 中显示", action: #selector(revealInFinder(_:)), keyEquivalent: "")
        reveal.target = self
        menu.addItem(reveal)
        if configuration.isUnavailable {
            let relink = NSMenuItem(title: "重新定位原片…", action: #selector(relinkPhoto(_:)), keyEquivalent: "")
            relink.target = self
            menu.addItem(relink)
        }
        menu.addItem(.separator())
        let delete = NSMenuItem(title: "删除", action: #selector(deletePhoto(_:)), keyEquivalent: "")
        delete.target = self
        return menu
    }

    @objc private func revealInFinder(_ sender: Any?) {
        guard let photo else { return }
        configuration?.onRevealInFinder(photo)
    }

    @objc private func relinkPhoto(_ sender: Any?) {
        guard let photo else { return }
        configuration?.onRelink(photo)
    }

    @objc private func deletePhoto(_ sender: Any?) {
        guard let photo else { return }
        configuration?.onDelete(photo)
    }

    private func updateBadge() {
        guard let photo, let configuration else { return }
        if configuration.isUnavailable {
            badgeLabel.stringValue = " ⚠ "
            badgeLabel.isHidden = false
        } else if configuration.showRatingBadge, photo.isFavoriteComputed || photo.rating > 0 {
            badgeLabel.stringValue = photo.rating > 1 ? " ★ \(photo.rating) " : " ★ "
            badgeLabel.isHidden = false
        } else {
            badgeLabel.isHidden = true
        }
    }

    private func updateSelectionAppearance() {
        guard let rootView = view as? NativePhotoCollectionItemView else { return }
        rootView.isSelected = isSelected
        rootView.cornerRadius = configuration?.cornerRadius ?? 8
    }
}

@MainActor
private final class NativePhotoCollectionItemView: NSView {
    var isSelected = false { didSet { needsDisplay = true } }
    var cornerRadius: CGFloat = 8 { didSet { needsDisplay = true } }
    var menuProvider: (() -> NSMenu?)?

    override var isFlipped: Bool { true }

    override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)
        guard isSelected else { return }
        NSColor.controlAccentColor.setStroke()
        let rect = bounds.insetBy(dx: 1.5, dy: 1.5)
        NSBezierPath(roundedRect: rect, xRadius: cornerRadius, yRadius: cornerRadius).stroke()
    }

    override func menu(for event: NSEvent) -> NSMenu? {
        menuProvider?()
    }
}

@MainActor
private final class NativePhotoCollectionView: NSCollectionView {
    var onDoubleClick: ((IndexPath) -> Void)?

    override func mouseDown(with event: NSEvent) {
        super.mouseDown(with: event)
        guard event.clickCount == 2 else { return }
        let point = convert(event.locationInWindow, from: nil)
        guard let indexPath = indexPathForItem(at: point) else { return }
        onDoubleClick?(indexPath)
    }
}
