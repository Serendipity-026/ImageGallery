import SwiftUI

enum PlaybackButton: Hashable { case mute, playback, retry, external }

struct MediaPlaybackControls: View {
    @Bindable var session: MediaPlaybackSession
    @FocusState.Binding var focusedButton: PlaybackButton?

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
                onEditingChanged: { session.editPosition($0) }
            )
            .frame(height: LayoutMetrics.compactControlHeight)
            .disabled(session.phase != .ready || session.seekWindow.bounds == nil)

            HStack(spacing: Spacing.lg) {
                HStack(spacing: Spacing.xsPlus) {
                    Button {
                        session.toggleMute()
                    } label: {
                        Image(systemName: session.isMuted ? "speaker.slash" : (session.volume == 0 ? "speaker" : "speaker.wave.2"))
                            .frame(width: LayoutMetrics.compactControlHeight, height: LayoutMetrics.compactControlHeight)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(InspectorButtonStyle(shape: Circle()))
                    .focused($focusedButton, equals: .mute)
                    .accessibilityLabel(Text(session.isMuted
                        ? String(localized: "mediaPlaybackUnmute", defaultValue: "取消静音")
                        : String(localized: "mediaPlaybackMute", defaultValue: "静音")))
                    .accessibilityAddTraits(session.isMuted ? .isSelected : [])
                    .accessibilityIdentifier("mediaPlaybackMute")
                    ContinuousSlider(
                        value: $session.volume,
                        range: 0...1,
                        step: 0.05,
                        label: String(localized: "mediaPlaybackVolume", defaultValue: "音量"),
                        identifier: "mediaPlaybackVolume",
                        valueDescription: "\(Int((session.volume * 100).rounded()))%"
                    )
                    .frame(width: 80, height: LayoutMetrics.compactControlHeight)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                Button(action: session.togglePlayback) {
                    Image(systemName: session.isPlaying ? "pause.fill" : "play.fill")
                        .font(Typography.playbackActionIcon)
                        .frame(width: 44, height: 44)
                        .background(Circle().fill(Surface.textPrimary))
                        .foregroundStyle(Surface.contentCanvas)
                }
                .buttonStyle(.plain)
                .focused($focusedButton, equals: .playback)
                .disabled(session.phase != .ready)
                .accessibilityLabel(Text(session.isPlaying
                    ? String(localized: "mediaPlaybackPause", defaultValue: "暂停")
                    : String(localized: "mediaPlaybackPlay", defaultValue: "播放")))
                .accessibilityIdentifier("mediaPlaybackToggle")

                Text(verbatim: timeLabel)
                    .font(Typography.captionMono)
                    .lineLimit(1)
                    .fixedSize(horizontal: true, vertical: false)
                    .foregroundStyle(Surface.textSecondary)
                    .frame(maxWidth: .infinity, alignment: .trailing)
                    .accessibilityLabel(Text(verbatim: timeLabel))
                    .accessibilityIdentifier("mediaPlaybackTime")
            }
        }
    }

    private var timeLabel: String {
        MediaPlaybackTime.label(position: session.time, duration: session.duration)
    }
}
