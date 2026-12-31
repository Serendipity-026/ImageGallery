import AppKit
import AVFoundation
import Combine
import SwiftUI

/// One viewer-owned player per selected item. SwiftUI owns its lifetime; the
/// AppKit bridge only hosts the video layer and never creates a second player.
struct MediaPlaybackCanvas: View {
    let url: URL
    let title: String
    let photoID: UUID
    let focusState: PlaybackButtonFocusState
    let isVideo: Bool
    let toggleRequest: Int
    let bottomInset: CGFloat
    let onFileInfoChanged: (PlaybackFileInfo?) -> Void
    let onButtonFocusChanged: ((() -> Void)?) -> Void

    @FocusState private var focusedButton: PlaybackButton?
    @Environment(PlaybackSoundSettings.self) private var playbackSound: PlaybackSoundSettings?
    @State private var session = MediaPlaybackSession()
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var retryID = 0
    @State private var showProgress = false
    @State private var display = VideoDisplayState()
    @State private var externalOpenError: String?

    private var isWaiting: Bool {
        session.phase == .loading || (session.phase == .ready && (session.isWaitingForPlayback || (isVideo && !display.ready)))
    }

    private var progress: some View {
        ProgressView()
            .controlSize(.regular)
            .accessibilityLabel(Text(session.phase == .loading
                ? Copy.Accessibility.a11yGridLoading
                : String(localized: "mediaPlaybackBuffering", defaultValue: "正在缓冲…")))
            .accessibilityIdentifier("mediaPlaybackLoading")
            .allowsHitTesting(false)
    }

    var body: some View {
        VStack(spacing: Spacing.md) {
            ZStack {
                if isVideo {
                    VideoPlaybackStage(session: session, photoID: photoID, url: url, title: title, display: display)
                        .id(retryID)
                } else if session.phase != .failed {
                    AudioPlaybackStage(photoID: photoID, url: url, title: title)
                        .id(retryID)
                }
                if isWaiting && (showProgress || (retryID > 0 && session.phase == .loading)) {
                    progress
                } else if session.phase == .failed {
                    failureView
                        .transition(.opacity)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .animation(
                session.phase == .failed
                    ? Animations.resolved(Animations.transientPresentation, reduceMotion: reduceMotion) : nil,
                value: session.phase == .failed
            )
            MediaPlaybackControls(session: session, isVideo: isVideo, focusedButton: $focusedButton)
        }
        .padding(.horizontal, PhotosChromeRhythm.horizontalInset)
        .padding(.top, Spacing.lg)
        .padding(.bottom, bottomInset)
        .onAppear {
            if let playbackSound { session.useSoundSettings(playbackSound) }
            focusState.mediaSession = session
        }
        .task(id: isWaiting) {
            showProgress = false
            guard isWaiting else { return }
            try? await Task.sleep(for: .milliseconds(350))
            if !Task.isCancelled { showProgress = true }
        }
        .task(id: retryID) {
            externalOpenError = nil
            await session.loadAndMonitor(url: url, requiresVideo: isVideo)
        }
        .onDisappear {
            if focusState.mediaSession === session { focusState.mediaSession = nil }
            session.stop()
            onButtonFocusChanged(nil)
        }
        .onChange(of: session.phase == .ready ? session.fileInfo : nil, initial: true) { _, info in
            onFileInfoChanged(info)
        }
        .onChange(of: focusedButton) { _, focus in
            switch focus {
            case .backward: onButtonFocusChanged { session.skip(-10) }
            case .forward: onButtonFocusChanged { session.skip(10) }
            case .mute: onButtonFocusChanged { session.toggleMute() }
            case .playback: onButtonFocusChanged { if session.phase == .ready { session.togglePlayback() } }
            case .retry: onButtonFocusChanged { retry() }
            case .external: onButtonFocusChanged { if session.phase == .failed { openExternally() } }
            case nil: onButtonFocusChanged(nil)
            }
        }
        .onChange(of: toggleRequest) { _, _ in
            if session.phase == .ready { session.togglePlayback() }
        }
        .onReceive(NotificationCenter.default.publisher(for: .AVPlayerItemFailedToPlayToEndTime)
            .receive(on: RunLoop.main)) { notification in
            session.handleFailure(notification.object)
        }
        .modifier(PlaybackFailureTestHook(player: session.player))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("mediaPlaybackCanvas")
    }

    private func retry() {
        guard session.beginRetry() else { return }
        focusedButton = nil
        onButtonFocusChanged(nil)
        display = VideoDisplayState()
        retryID += 1
    }

    private var failureView: some View {
        VStack(spacing: Spacing.md) {
            Image(systemName: IconNames.exclamationmarkTriangleFill)
                .foregroundStyle(InkPalette.errorInk)
                .font(Typography.title3)
            Text(externalOpenError ?? String(localized: "mediaPlaybackFailed", defaultValue: "无法播放此媒体文件"))
                .multilineTextAlignment(.center)
                .font(Typography.body)
            AppDialogActions {
                Button(String(localized: "mediaPlaybackRetry", defaultValue: "重试")) { retry() }
                    .sheetPrimaryActionStyle()
                    .focused($focusedButton, equals: .retry)
                Button(Copy.Navigation.openInDefaultApp, action: openExternally)
                    .sheetSecondaryActionStyle()
                    .focused($focusedButton, equals: .external)
            }
        }
        .padding(Spacing.xl)
        .frame(maxWidth: FeedbackPresentationMetrics.maximumWidth)
        .feedbackSurface(tone: .critical)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("mediaPlaybackError")
        .task {
            await Task.yield()
            guard !Task.isCancelled, NSApp.isFullKeyboardAccessEnabled,
                  !MainWindowKeyboardFocusPolicy.isTextInputActive else { return }
            focusedButton = .retry
            // Initial focus may already be installed when SwiftUI begins
            // observing this failure view, before the first Tab transition.
            onButtonFocusChanged { retry() }
        }
    }

    private func openExternally() {
        if case .failure = ExternalMediaOpener().openFile(at: url) {
            externalOpenError = GalleryError.externalMediaOpenFailed(filename: title).userMessage
        }
    }
}
