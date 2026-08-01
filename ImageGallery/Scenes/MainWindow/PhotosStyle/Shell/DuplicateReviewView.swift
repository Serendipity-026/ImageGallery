import AppKit
import SwiftUI

struct DuplicateReviewView: View {
    @Bindable var model: ContentViewModel

    @State private var keeperByHash: [String: UUID] = [:]
    @State private var recommendationByHash: [String: DuplicateKeepRecommendation] = [:]
    @State private var showingConfirmation = false

    var body: some View {
        let groups = PhotoStats.duplicateGroups(in: model.grid.allPhotos)
        VStack(spacing: 0) {
            header(groups)
            Divider()
            if groups.isEmpty {
                ContentUnavailableView(
                    Copy.duplicatesNone,
                    systemImage: "checkmark.circle",
                    description: Text(Copy.duplicateReviewEmptyDetail)
                )
                .accessibilityIdentifier("duplicateReviewEmpty")
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 24) {
                        ForEach(Array(groups.enumerated()), id: \.offset) { index, group in
                            groupSection(group, index: index)
                        }
                    }
                    .padding(24)
                }
                .accessibilityIdentifier("duplicateReviewList")
            }
        }
        .task(id: groupSignature(groups)) {
            prepareRecommendations(groups)
        }
        .confirmationDialog(
            Copy.duplicateCleanupConfirmTitle,
            isPresented: $showingConfirmation
        ) {
            Button(Copy.duplicateCleanupConfirmAction, role: .destructive) {
                guard model.grid.cleanDuplicateGroups(keeping: keeperByHash) != nil else { return }
                keeperByHash = [:]
                recommendationByHash = [:]
            }
            Button(Copy.cancel, role: .cancel) {}
        } message: {
            Text(Copy.duplicateCleanupConfirmMessage(cleanableCount(groups)))
        }
    }

    private func header(_ groups: [[Photo]]) -> some View {
        HStack(alignment: .center, spacing: 16) {
            VStack(alignment: .leading, spacing: 4) {
                Text(Copy.duplicateReviewTitle)
                    .font(.title2.weight(.semibold))
                Text(Copy.duplicateReviewSubtitle(groups.count, photos: duplicatePhotoCount(groups)))
                    .foregroundStyle(.secondary)
            }
            Spacer()
            if !groups.isEmpty {
                Button(Copy.duplicateCleanupAction) {
                    showingConfirmation = true
                }
                .buttonStyle(.borderedProminent)
                .disabled(keeperByHash.count != groups.count)
                .accessibilityIdentifier("duplicateReviewCleanButton")
            }
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 18)
    }

    private func groupSection(_ group: [Photo], index: Int) -> some View {
        let hash = group.first?.fileHash ?? ""
        let recommendation = recommendationByHash[hash]
        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(Copy.duplicateGroupTitle(index + 1))
                    .font(.headline)
                Text(Copy.duplicateGroupPhotoCount(group.count))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                if let recommendation {
                    Label(
                        Copy.duplicateRecommendationSummary(recommendation.reasons),
                        systemImage: "sparkles"
                    )
                    .font(.caption)
                    .foregroundStyle(.secondary)
                }
            }

            ScrollView(.horizontal) {
                HStack(alignment: .top, spacing: 12) {
                    ForEach(group) { photo in
                        DuplicateCandidateCard(
                            photo: photo,
                            metadata: model.grid.metadataByPhotoID[photo.id],
                            albumCount: model.grid.albumIDsByPhotoID[photo.id]?.count ?? 0,
                            isKeeper: keeperByHash[hash] == photo.id,
                            isRecommended: recommendation?.photoID == photo.id,
                            onChoose: { keeperByHash[hash] = photo.id }
                        )
                    }
                }
                .padding(.bottom, 4)
            }
            .scrollIndicators(.visible)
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
            keepers[hash] = keeperByHash[hash] ?? recommendation.photoID
            recommendations[hash] = recommendation
        }
        keeperByHash = keepers
        recommendationByHash = recommendations
    }
}

private struct DuplicateCandidateCard: View {
    let photo: Photo
    let metadata: PhotoMetadata?
    let albumCount: Int
    let isKeeper: Bool
    let isRecommended: Bool
    let onChoose: () -> Void

    @State private var image: NSImage?

    var body: some View {
        Button(action: onChoose) {
            VStack(alignment: .leading, spacing: 8) {
                ZStack(alignment: .topTrailing) {
                    thumbnail
                    if isRecommended {
                        Text(Copy.duplicateRecommendedBadge)
                            .font(.caption2.weight(.semibold))
                            .padding(.horizontal, 6)
                            .padding(.vertical, 3)
                            .background(.regularMaterial, in: Capsule())
                            .padding(6)
                    }
                }
                Text(photo.filename)
                    .font(.callout.weight(.medium))
                    .lineLimit(1)
                    .truncationMode(.middle)
                HStack(spacing: 8) {
                    Label("\(photo.width) × \(photo.height)", systemImage: "rectangle")
                    Text(ByteCountFormatter.string(fromByteCount: photo.fileSize, countStyle: .file))
                }
                .font(.caption)
                .foregroundStyle(.secondary)
                HStack(spacing: 8) {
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
                .font(.caption)
                .foregroundStyle(.secondary)
                Label(
                    isKeeper ? Copy.duplicateKeepThisCopy : Copy.duplicateChooseAsKeeper,
                    systemImage: isKeeper ? "checkmark.circle.fill" : "circle"
                )
                .font(.caption.weight(.medium))
                .foregroundStyle(isKeeper ? Color.accentColor : Color.secondary)
            }
            .padding(10)
            .frame(width: 196, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(Color(nsColor: .controlBackgroundColor))
            )
            .overlay {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .stroke(isKeeper ? Color.accentColor : Color.secondary.opacity(0.18), lineWidth: isKeeper ? 2 : 1)
            }
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("duplicateCandidate-\(photo.id.uuidString)")
        .accessibilityValue(isKeeper ? Copy.duplicateKeepThisCopy : Copy.duplicateChooseAsKeeper)
        .task(id: photo.fileURL) {
            image = await ImageLoader.loadImageAsync(at: photo.fileURL, maxPixelSize: 360)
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
        } else {
            ZStack {
                Color.secondary.opacity(0.08)
                Image(systemName: "photo")
                    .font(.title)
                    .foregroundStyle(.tertiary)
            }
            .frame(width: 176, height: 112)
        }
    }
}
