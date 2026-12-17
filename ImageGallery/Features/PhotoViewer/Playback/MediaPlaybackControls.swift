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
            PlaybackSlider(
                value: Binding(
                    get: { MediaPlaybackTime.sliderPosition(session.time, duration: session.duration) },
                    set: { session.updatePreview($0) }
                ),
                range: session.seekWindow.bounds ?? 0...max(session.duration, 0.001),
                label: "\(String(localized: "mediaPlaybackPosition", defaultValue: "播放进度")), \(timeLabel)",
                identifier: "mediaPlaybackPosition"
            ) { editing in
                session.editPosition(editing)
            }
            .frame(height: 20)
            .disabled(session.phase != .ready || session.seekWindow.bounds == nil)

            HStack(spacing: Spacing.lg) {
                HStack(spacing: Spacing.xsPlus) {
                    Button {
                        session.toggleMute()
                    } label: {
                        Image(systemName: session.isMuted || session.volume == 0 ? "speaker.slash" : "speaker.wave.2")
                            .frame(width: LayoutMetrics.compactControlHeight, height: LayoutMetrics.compactControlHeight)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(InspectorButtonStyle(shape: Circle()))
                    .focused($focusedButton, equals: .mute)
                    .accessibilityLabel(Text(session.isMuted
                        ? String(localized: "mediaPlaybackUnmute", defaultValue: "取消静音")
                        : String(localized: "mediaPlaybackMute", defaultValue: "静音")))
                    .accessibilityIdentifier("mediaPlaybackMute")
                    PlaybackSlider(
                        value: $session.volume,
                        range: 0...1,
                        label: String(localized: "mediaPlaybackVolume", defaultValue: "音量"),
                        identifier: "mediaPlaybackVolume"
                    )
                    .frame(width: 80, height: 20)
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
                    .foregroundStyle(Surface.textSecondary)
                    .frame(maxWidth: .infinity, alignment: .trailing)
                    .accessibilityLabel(Text(verbatim: timeLabel))
                    .accessibilityIdentifier("mediaPlaybackTime")
            }
        }
    }

    private var timeLabel: String {
        "\(formatted(session.time)) / \(session.duration > 0 ? formatted(session.duration) : "--:--")"
    }

    private func formatted(_ seconds: Double) -> String {
        let value = seconds.isFinite ? max(0, Int(seconds)) : 0
        return value >= 3600
            ? String(format: "%d:%02d:%02d", value / 3600, value / 60 % 60, value % 60)
            : String(format: "%02d:%02d", value / 60, value % 60)
    }
}
