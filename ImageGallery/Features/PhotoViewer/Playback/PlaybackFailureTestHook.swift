import AVFoundation
import Combine
import SwiftUI

struct PlaybackFailureTestHook: ViewModifier {
    let player: AVPlayer

    @ViewBuilder func body(content: Content) -> some View {
        #if DEBUG
        content.onReceive(DistributedNotificationCenter.default().publisher(for: Notification.Name("ImageGallery.UITest.InjectPlaybackFailure"))) { notification in
            guard let token = AppRuntimeEnvironment.uiTestPlaybackLifecycleToken(),
                  notification.object as? String == token,
                  let item = player.currentItem else { return }
            NotificationCenter.default.post(name: .AVPlayerItemFailedToPlayToEndTime, object: item)
        }
        .onReceive(DistributedNotificationCenter.default().publisher(for: Notification.Name("ImageGallery.UITest.InjectStalePlaybackFailure"))) { notification in
            guard let token = AppRuntimeEnvironment.uiTestPlaybackLifecycleToken(), notification.object as? String == token,
                  ProcessInfo.processInfo.arguments.contains("-uitest-stale-playback-failure"),
                  let old = PlaybackFailureTestState.previousItem, let current = player.currentItem, old !== current,
                  let root = AppRuntimeEnvironment.storageRoot() else { return }
            PlaybackFailureTestState.previousItem = nil
            NotificationCenter.default.post(name: .AVPlayerItemFailedToPlayToEndTime, object: old)
            try? Data("injected".utf8).write(to: root.appendingPathComponent("stale-failure-injected"), options: .atomic)
        }
        #else
        content
        #endif
    }
}

#if DEBUG
@MainActor enum PlaybackFailureTestState {
    static var previousItem: AVPlayerItem?
}
#endif
