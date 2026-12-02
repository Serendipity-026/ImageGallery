import AppKit
import SwiftUI

struct DuplicateReviewView: View {
    @Bindable var model: ContentViewModel

    @Environment(WorkspaceToolbarState.self) private var workspaceToolbarState

    var body: some View {
        // The Grid view model owns the full-library derived snapshot. Reading
        // it here keeps local confirmation and selection state inexpensive
        // when SwiftUI refreshes this review surface.
        @Bindable var workspaceToolbarState = workspaceToolbarState
        let groups = model.grid.duplicateGroups
        VStack(spacing: 0) {
            if groups.isEmpty {
                // The success state already names and explains the outcome.
                // Omitting the otherwise-empty workspace bar prevents a
                // second, redundant "0 groups / 0 photos" message above it.
                EmptyStateView(
                    icon: "checkmark.circle",
                    title: Copy.duplicatesNone,
                    subtitle: Copy.duplicateReviewEmptyDetail,
                    style: .neutral,
                    // Keep the no-duplicates state in the same native
                    // ContentUnavailableView family as the Library, Albums,
                    // Tags, and maintenance screens. A successful review
                    // should feel quiet, not like a separate celebratory
                    // card inside the window.
                    useNativeStyle: true
                )
                .accessibilityIdentifier("duplicateReviewEmpty")
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: Spacing.xxl) {
                        ForEach(Array(groups.enumerated()), id: \.offset) { index, group in
                            groupSection(group, index: index)
                        }
                    }
                    .padding(Spacing.xxl)
                }
                .accessibilityIdentifier("duplicateReviewList")
                .disabled(model.grid.duplicateCleanupInFlight)
            }
        }
        .task(id: groupSignature(groups)) {
            prepareRecommendations(groups)
        }
        .confirmationDialog(
            Copy.duplicateCleanupConfirmTitle,
            isPresented: $workspaceToolbarState.showingDuplicateConfirmation
        ) {
            Button(Copy.duplicateCleanupConfirmAction, role: .destructive) {
                let request = workspaceToolbarState.duplicateKeepers
                let token = UUID()
                workspaceToolbarState.duplicateCleanupToken = token
                workspaceToolbarState.duplicateCleanupTask = Task { @MainActor in
                    defer {
                        if workspaceToolbarState.duplicateCleanupToken == token {
                            workspaceToolbarState.duplicateCleanupTask = nil
                            workspaceToolbarState.duplicateCleanupToken = nil
                        }
                    }
                    guard await model.grid.cleanDuplicateGroups(keeping: request) != nil else { return }
                    guard workspaceToolbarState.duplicateCleanupToken == token else { return }
                    workspaceToolbarState.duplicateKeepers = [:]
                    workspaceToolbarState.duplicateRecommendations = [:]
                }
            }
            .disabled(model.grid.duplicateCleanupInFlight)
            Button(Copy.cancel, role: .cancel) {}
        } message: {
            Text(Copy.duplicateCleanupConfirmMessage(cleanableCount(groups)))
        }
        .onDisappear {
            workspaceToolbarState.duplicateCleanupTask?.cancel()
            workspaceToolbarState.duplicateCleanupTask = nil
            workspaceToolbarState.duplicateCleanupToken = nil
            workspaceToolbarState.duplicateKeepers = [:]
            workspaceToolbarState.duplicateRecommendations = [:]
            workspaceToolbarState.showingDuplicateConfirmation = false
        }
    }

    private func groupSection(_ group: [Photo], index: Int) -> some View {
        let hash = group.first?.fileHash ?? ""
        let recommendation = workspaceToolbarState.duplicateRecommendations[hash]
        return VStack(alignment: .leading, spacing: Spacing.md) {
            HStack {
                Text(Copy.duplicateGroupTitle(index + 1))
                    .font(Typography.headline)
                Text(Copy.duplicateGroupPhotoCount(group.count))
                    .font(Typography.caption)
                    .foregroundStyle(Surface.textSecondary)
                Spacer()
                if let recommendation {
                    Label(
                        Copy.duplicateRecommendationSummary(recommendation.reasons),
                        systemImage: "sparkles"
                    )
                    .font(Typography.caption)
                    .foregroundStyle(Surface.textSecondary)
                }
            }

            ScrollView(.horizontal) {
                HStack(alignment: .top, spacing: Spacing.md) {
                    ForEach(group) { photo in
                        DuplicateCandidateCard(
                            photo: photo,
                            metadata: model.grid.metadataByPhotoID[photo.id],
                            albumCount: model.grid.albumIDsByPhotoID[photo.id]?.count ?? 0,
                            isKeeper: workspaceToolbarState.duplicateKeepers[hash] == photo.id,
                            isRecommended: recommendation?.photoID == photo.id,
                            onChoose: { workspaceToolbarState.duplicateKeepers[hash] = photo.id }
                        )
                    }
                }
                .padding(.bottom, Spacing.xs)
            }
            // Candidate cards already expose their continuation at the edge.
            // Let macOS reveal the horizontal scroller during interaction
            // instead of permanently splitting the review surface in two.
            .scrollIndicators(.automatic)
        }
        .accessibilityIdentifier("duplicateGroup-\(index)")
    }

    private func duplicatePhotoCount(_ groups: [[Photo]]) -> Int {
        groups.reduce(0) { $0 + $1.count }
    }

    private func cleanableCount(_ groups: [[Photo]]) -> Int {
        groups.reduce(0) { $0 + max(0, $1.count - 1) }
    }

    private func groupSignature(_ groups: [[Photo]]) -> String {
        groups.compactMap { group in
            group.first?.fileHash.map { "\($0):\(group.count)" }
        }.joined(separator: "|")
    }

    private func prepareRecommendations(_ groups: [[Photo]]) {
        var keepers: [String: UUID] = [:]
        var recommendations: [String: DuplicateKeepRecommendation] = [:]
        for group in groups {
            guard let hash = group.first?.fileHash,
                  let recommendation = DuplicateCleanupPolicy.recommendation(
                    for: group,
                    metadataByPhotoID: model.grid.metadataByPhotoID,
                    albumIDsByPhotoID: model.grid.albumIDsByPhotoID
                  ) else { continue }
            keepers[hash] = workspaceToolbarState.duplicateKeepers[hash] ?? recommendation.photoID
            recommendations[hash] = recommendation
        }
        workspaceToolbarState.duplicateKeepers = keepers
        workspaceToolbarState.duplicateRecommendations = recommendations
    }
}

private struct DuplicateCandidateCard: View {
    let photo: Photo
    let metadata: PhotoMetadataSnapshot?
    let albumCount: Int
    let isKeeper: Bool
    let isRecommended: Bool
    let onChoose: () -> Void

    @State private var image: NSImage?

    var body: some View {
        Button(action: onChoose) {
            VStack(alignment: .leading, spacing: Spacing.sm) {
                ZStack(alignment: .topTrailing) {
                    thumbnail
                    if isRecommended {
                        Text(Copy.duplicateRecommendedBadge)
                            .font(Typography.caption2.weight(.semibold))
                            .padding(.horizontal, Spacing.xsPlus)
                            .padding(.vertical, Spacing.xs)
                            .photoThumbnailBadgeSurface(Capsule())
                            .padding(Spacing.xsPlus)
                    }
                }
                Text(photo.filename)
                    .font(.callout.weight(.medium))
                    .lineLimit(1)
                    .truncationMode(.middle)
                HStack(spacing: Spacing.sm) {
                    // Video and audio have no pixel size; omit rather than
                    // promising "0 × 0".
                    if photo.width > 0, photo.height > 0 {
                        Label("\(photo.width) × \(photo.height)", systemImage: "rectangle")
                    }
                    Text(ByteCountFormatter.string(fromByteCount: photo.fileSize, countStyle: .file))
                }
                .font(Typography.caption)
                .foregroundStyle(Surface.textSecondary)
                HStack(spacing: Spacing.sm) {
                    if photo.rating > 0 {
                        Label("\(photo.rating)", systemImage: "star.fill")
                    }
                    if !photo.note.isEmpty {
                        Image(systemName: "note.text")
                    }
                    if albumCount > 0 {
                        Label("\(albumCount)", systemImage: "rectangle.stack")
                    }
                    if metadata?.hasEXIFSummary == true {
                        Image(systemName: "camera")
                    }
                }
                .font(Typography.caption)
                .foregroundStyle(Surface.textSecondary)
                Label(
                    isKeeper ? Copy.duplicateKeepThisCopy : Copy.duplicateChooseAsKeeper,
                    systemImage: isKeeper ? "checkmark.circle.fill" : "circle"
                )
                .font(Typography.caption.weight(.medium))
                .foregroundStyle(isKeeper ? Color.accentColor : Surface.textSecondary)
            }
            .padding(Spacing.md)
            .frame(width: 196, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: Radius.lg, style: .continuous)
                    .fill(Color(nsColor: .controlBackgroundColor))
            )
            .overlay {
                RoundedRectangle(cornerRadius: Radius.lg, style: .continuous)
                    .stroke(isKeeper ? Color.accentColor : Surface.textSecondary.opacity(0.18), lineWidth: isKeeper ? 2 : 1)
            }
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("duplicateCandidate-\(photo.id.uuidString)")
        .accessibilityLabel(photo.filename)
        .accessibilityValue(isKeeper ? Copy.duplicateKeepThisCopy : Copy.duplicateChooseAsKeeper)
        // The accent border is a selection state, not just decoration. Mirror
        // it into the accessibility tree so VoiceOver users can distinguish
        // the chosen keeper from other candidates in a duplicate group.
        .accessibilityAddTraits(isKeeper ? .isSelected : [])
        .task(id: photo.fileURL) {
            let url = photo.fileURL
            image = nil
            let loaded: NSImage?
            switch LibraryMediaKind.candidate(for: url) {
            case .image: loaded = await ImageLoader.loadImageAsync(at: url, maxPixelSize: 360)
            case .video: loaded = await VideoThumbnailGenerator.image(at: url, maxPixelSize: 360)
            default: loaded = nil
            }
            guard !Task.isCancelled, photo.fileURL == url else { return }
            image = loaded
        }
    }

    @ViewBuilder
    private var thumbnail: some View {
        if let image {
            Image(nsImage: image)
                .resizable()
                .scaledToFill()
                .frame(width: 176, height: 112)
                .clipped()
                .clipShape(RoundedRectangle(cornerRadius: Radius.md, style: .continuous))
        } else {
            ZStack {
                Surface.textSecondary.opacity(0.08)
                Image(systemName: LibraryMediaKind.candidate(for: photo.fileURL) == .video ? "film" : (LibraryMediaKind.candidate(for: photo.fileURL) == .audio ? "waveform" : "photo"))
                    .font(Typography.title2)
                    .foregroundStyle(.tertiary)
            }
            .frame(width: 176, height: 112)
            .clipShape(RoundedRectangle(cornerRadius: Radius.md, style: .continuous))
        }
    }
}
