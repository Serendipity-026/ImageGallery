import SwiftUI

enum PlaybackButton: Hashable { case mute, backward, forward, playback, retry, external }

struct MediaPlaybackControls: View {
    @Bindable var session: MediaPlaybackSession
    let isVideo: Bool
    @FocusState.Binding var focusedButton: PlaybackButton?

    private let auxiliarySize: CGFloat = 38
    @State private var hoverX: CGFloat?

    var body: some View {
        VStack(spacing: Spacing.sm) {
            if session.seekInterrupted {
                Text(String(localized: "mediaSeekInterrupted", defaultValue: "定位中断，已恢复当前播放位置"))
                    .font(Typography.caption)
                    .accessibilityIdentifier("mediaSeekInterrupted")
            }
            ContinuousSlider(
                value: Binding(
                    get: { MediaPlaybackTime.sliderPosition(session.time, duration: session.duration) },
                    set: { session.updatePreview($0) }
                ),
                range: session.seekWindow.bounds ?? 0...max(session.duration, 0.001),
                step: 1,
                label: "\(String(localized: "mediaPlaybackPosition", defaultValue: "播放进度")), \(timeLabel)",
                identifier: "mediaPlaybackPosition",
                acceptsMediaShortcuts: true,
                onPointerDrag: { session.previewScrub(video: isVideo) },
                onPointerHover: { hoverX = $0 },
                onEditingChanged: { session.editPosition($0) }
            )
            .frame(height: LayoutMetrics.compactControlHeight)
            .disabled(session.phase != .ready || session.seekWindow.bounds == nil)
            .overlay {
                if session.phase == .ready, let bounds = session.seekWindow.bounds {
                    GeometryReader { proxy in
                        timeHint(width: proxy.size.width, bounds: bounds)
                    }
                    .allowsHitTesting(false)
                }
            }

            HStack(spacing: Spacing.xs) {
                HStack(spacing: Spacing.xsPlus) {
                    Button {
                        session.toggleMute()
                    } label: {
                        Image(
                            systemName: session.isMuted
                                ? "speaker.slash" : (session.volume == 0 ? "speaker" : "speaker.wave.2")
                        )
                        .symbolVariant(.fill)
                        .font(Typography.playbackVolumeIcon)
                        .foregroundStyle(Surface.textPrimary)
                        .frame(
                            width: auxiliarySize,
                            height: auxiliarySize
                        )
                        .contentShape(Circle())
                    }
                    .buttonStyle(InspectorButtonStyle(shape: Circle()))
                    .focused($focusedButton, equals: .mute)
                    .accessibilityLabel(
                        Text(
                            session.isMuted
                                ? String(localized: "mediaPlaybackUnmute", defaultValue: "取消静音")
                                : String(localized: "mediaPlaybackMute", defaultValue: "静音"))
                    )
                    .help(
                        (session.isMuted
                            ? String(localized: "mediaPlaybackUnmute", defaultValue: "取消静音")
                            : String(localized: "mediaPlaybackMute", defaultValue: "静音")) + "  M"
                    )
                    .accessibilityAddTraits(session.isMuted ? .isSelected : [])
                    .accessibilityIdentifier("mediaPlaybackMute")
                    ContinuousSlider(
                        value: $session.volume,
                        range: 0...1,
                        step: 0.05,
                        label: String(localized: "mediaPlaybackVolume", defaultValue: "音量"),
                        identifier: "mediaPlaybackVolume",
                        valueDescription: "\(Int((session.volume * 100).rounded()))%",
                        acceptsMediaShortcuts: true
                    )
                    .frame(minWidth: 40, idealWidth: 80, maxWidth: 80)
                    .frame(height: LayoutMetrics.compactControlHeight)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                HStack(spacing: Spacing.md) {
                    skipButton(backward: true)
                    Button {
                        session.togglePlayback()
                    } label: {
                        Image(systemName: session.isPlaying ? "pause.fill" : "play.fill")
                            .font(Typography.playbackActionIcon)
                            .frame(width: 44, height: 44)
                            .background(Circle().fill(Surface.textPrimary))
                            .foregroundStyle(Surface.contentCanvas)
                    }
                    .buttonStyle(.plain)
                    .focused($focusedButton, equals: .playback)
                    .disabled(session.phase != .ready)
                    .accessibilityLabel(
                        Text(
                            session.isPlaying
                                ? String(localized: "mediaPlaybackPause", defaultValue: "暂停")
                                : String(localized: "mediaPlaybackPlay", defaultValue: "播放"))
                    )
                    .help(
                        (session.isPlaying
                            ? String(localized: "mediaPlaybackPause", defaultValue: "暂停")
                            : String(localized: "mediaPlaybackPlay", defaultValue: "播放")) + "  Space / K"
                    )
                    .accessibilityIdentifier("mediaPlaybackToggle")
                    skipButton(backward: false)
                }

                ViewThatFits(in: .horizontal) {
                    HStack(spacing: Spacing.md) {
                        rateMenu
                        clock
                    }
                    VStack(alignment: .trailing, spacing: Spacing.xs) {
                        rateMenu
                        clock
                    }
                }
                .frame(maxWidth: .infinity, alignment: .trailing)
            }
        }
    }

    @ViewBuilder
    private func timeHint(width: CGFloat, bounds: ClosedRange<Double>) -> some View {
        if session.isScrubbing || hoverX != nil {
            let inset: CGFloat = 7
            let track = max(1, width - 2 * inset)
            let span = bounds.upperBound - bounds.lowerBound
            let fraction = min(1, max(0, ((hoverX ?? inset) - inset) / track))
            let proposed = bounds.lowerBound + fraction * span
            let time = session.isScrubbing ? session.time : (session.seekWindow.target(proposed) ?? proposed)
            let x = inset + (time - bounds.lowerBound) / span * track
            let halfWidth: CGFloat = session.duration >= 3600 ? 48 : 33
            Text(verbatim: MediaPlaybackTime.previewLabel(time, duration: session.duration))
                .font(Typography.panelReadout)
                .foregroundStyle(Surface.contentCanvas)
                .frame(width: halfWidth * 2, height: 26)
                .background(Surface.textPrimary, in: Capsule())
                .position(x: min(width - halfWidth, max(halfWidth, x)), y: -14)
                .accessibilityIdentifier("mediaPlaybackTimeHint")
        }
    }

    private var clock: some View {
        Text(verbatim: timeLabel)
            .font(Typography.playbackClock)
            .lineLimit(1)
            .fixedSize(horizontal: true, vertical: false)
            .foregroundStyle(Surface.textPrimary)
            .accessibilityLabel(Text(verbatim: timeLabel))
            .accessibilityIdentifier("mediaPlaybackTime")
    }

    private func skipButton(backward: Bool) -> some View {
        let label =
            backward
            ? String(localized: "mediaPlaybackBackward", defaultValue: "后退 10 秒")
            : String(localized: "mediaPlaybackForward", defaultValue: "前进 10 秒")
        return Button {
            session.skip(backward ? -10 : 10)
        } label: {
            Image(systemName: backward ? "backward.end.fill" : "forward.end.fill")
                .font(Typography.playbackSkipIcon)
                .foregroundStyle(Surface.textPrimary)
                .frame(width: auxiliarySize, height: auxiliarySize)
                .contentShape(Circle())
        }
        .buttonStyle(InspectorButtonStyle(shape: Circle()))
        .focused($focusedButton, equals: backward ? .backward : .forward)
        .disabled(session.phase != .ready || session.seekWindow.bounds == nil)
        .help(label + (backward ? "  J" : "  L"))
        .accessibilityLabel(Text(label))
        .accessibilityIdentifier(backward ? "mediaPlaybackBackward" : "mediaPlaybackForward")
    }

    private var rateMenu: some View {
        let label = String(localized: "mediaPlaybackRate", defaultValue: "播放速度")
        return Menu {
            Picker(
                label,
                selection: Binding(
                    get: { session.playbackRate },
                    set: { session.setPlaybackRate($0) }
                )
            ) {
                ForEach(MediaPlaybackSession.rates, id: \.self) { rate in
                    Text(verbatim: speed(rate)).tag(rate)
                }
            }
            .pickerStyle(.inline)
        } label: {
            Text(verbatim: speed(session.playbackRate))
                .font(Typography.playbackRate)
                .foregroundStyle(Surface.textPrimary)
                .frame(width: 62, height: auxiliarySize)
                .contentShape(Capsule())
        }
        .menuIndicator(.hidden)
        .menuStyle(.button)
        .buttonStyle(InspectorButtonStyle(shape: Capsule()))
        .disabled(session.phase != .ready)
        .help(String(localized: "videoRateHelp", defaultValue: "[ 减速，] 加速，\\ 恢复原速"))
        .accessibilityLabel(Text(label))
        .accessibilityValue(Text(verbatim: speed(session.playbackRate)))
        .accessibilityIdentifier("mediaPlaybackRate")
    }

    private func speed(_ rate: Float) -> String {
        rate.formatted(.number.precision(.fractionLength(0...2))) + "×"
    }

    private var timeLabel: String {
        MediaPlaybackTime.label(position: session.time, duration: session.duration)
    }
}
