import AVFoundation
import AVKit
import Observation
import SwiftUI
import UIKit

// MARK: - Native Apple TV Video Player Controller

@Observable
@MainActor
final class VideoPlayerController: NSObject {
    nonisolated(unsafe) let player: AVPlayer = {
        let p = AVPlayer()
        p.automaticallyWaitsToMinimizeStalling = true
        p.isMuted = true
        p.allowsExternalPlayback = false
        p.usesExternalPlaybackWhileExternalScreenIsActive = false
        return p
    }()

    static let playbackSpeeds: [AVPlaybackSpeed] = [
        AVPlaybackSpeed(rate: 0.5, localizedName: "0.5x"),
        AVPlaybackSpeed(rate: 0.75, localizedName: "0.75x"),
        AVPlaybackSpeed(rate: 1.0, localizedName: "1x"),
        AVPlaybackSpeed(rate: 1.25, localizedName: "1.25x"),
        AVPlaybackSpeed(rate: 1.5, localizedName: "1.5x"),
        AVPlaybackSpeed(rate: 2.0, localizedName: "2x")
    ]

    var isPlaying: Bool = false
    var isBuffering: Bool = true
    var currentTime: Double = 0
    var duration: Double = 0
    var hasFailed: Bool = false
    var isInFullscreen: Bool = false
    var isPiPActive: Bool = false

    nonisolated(unsafe) private var timeObserverToken: Any?
    private var statusObservation: NSKeyValueObservation?
    private var timeControlObservation: NSKeyValueObservation?

    private var pendingSeekTime: Double?
    private var lastSavedTime: Double = 0
    private var lastStreamRequest: (url: String, referer: String, origin: String, title: String?, subtitle: String?)?
    private var onProgressCallback: ((Double, Double) -> Void)?

    override init() {
        super.init()
        configureAudioSession()
        installPlayerObservers()
    }

    private func configureAudioSession() {
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .moviePlayback, options: [])
        try? session.setActive(true)
    }

    private func installPlayerObservers() {
        let interval = CMTime(seconds: 0.5, preferredTimescale: 600)
        timeObserverToken = player.addPeriodicTimeObserver(forInterval: interval, queue: .main) { [weak self] time in
            Task { @MainActor [weak self] in
                guard let self else { return }
                let sec = CMTimeGetSeconds(time)
                if sec.isFinite && sec >= 0 {
                    self.currentTime = sec
                }
                if let item = self.player.currentItem {
                    let dur = CMTimeGetSeconds(item.duration)
                    if dur.isFinite && dur > 0 {
                        self.duration = dur
                    }
                }
                if let seekTarget = self.pendingSeekTime, seekTarget >= 3, self.duration > 0 {
                    self.pendingSeekTime = nil
                    self.seek(to: min(seekTarget, max(0, self.duration - 2)))
                }
                if abs(self.currentTime - self.lastSavedTime) >= 3, self.currentTime >= 2 {
                    self.lastSavedTime = self.currentTime
                    self.onProgressCallback?(self.currentTime, self.duration)
                }
            }
        }

        timeControlObservation = player.observe(\.timeControlStatus, options: [.new]) { [weak self] player, _ in
            let status = player.timeControlStatus
            Task { @MainActor [weak self] in
                guard let self else { return }
                switch status {
                case .playing:
                    self.isPlaying = true
                    self.isBuffering = false
                case .waitingToPlayAtSpecifiedRate:
                    self.isBuffering = true
                case .paused:
                    self.isPlaying = false
                    self.isBuffering = false
                    if self.currentTime >= 2 {
                        self.onProgressCallback?(self.currentTime, self.duration)
                    }
                @unknown default:
                    break
                }
            }
        }
    }

    func setProgressHandler(_ handler: @escaping (Double, Double) -> Void) {
        onProgressCallback = handler
    }

    func loadStream(
        urlString: String,
        referer: String,
        origin: String,
        title: String? = nil,
        subtitle: String? = nil,
        resumeTime: Double? = nil,
        preserveMuteState: Bool = false
    ) {
        lastStreamRequest = (url: urlString, referer: referer, origin: origin, title: title, subtitle: subtitle)

        guard let url = URL(string: urlString) else {
            hasFailed = true
            isBuffering = false
            return
        }

        hasFailed = false
        isBuffering = true
        pendingSeekTime = resumeTime

        let headers: [String: String] = [
            "Referer": "\(referer)/",
            "Origin": origin,
            "User-Agent": JavHDzService.userAgent
        ]
        let options: [String: Any] = [
            "AVURLAssetHTTPHeaderFieldsKey": headers,
            AVURLAssetHTTPUserAgentKey: JavHDzService.userAgent
        ]

        let asset = AVURLAsset(url: url, options: options)
        let item = AVPlayerItem(asset: asset)

        // Populate Apple TV / Lock Screen / Control Center Now Playing metadata
        var metadataItems: [AVMetadataItem] = []
        if let title, !title.isEmpty {
            let titleMeta = AVMutableMetadataItem()
            titleMeta.key = AVMetadataKey.commonKeyTitle as NSString
            titleMeta.keySpace = .common
            titleMeta.locale = Locale.current
            titleMeta.value = title as NSString
            metadataItems.append(titleMeta)
        }
        if let subtitle, !subtitle.isEmpty {
            let subMeta = AVMutableMetadataItem()
            subMeta.key = AVMetadataKey.commonKeyDescription as NSString
            subMeta.keySpace = .common
            subMeta.locale = Locale.current
            subMeta.value = subtitle as NSString
            metadataItems.append(subMeta)
        }
        item.externalMetadata = metadataItems

        statusObservation?.invalidate()
        statusObservation = item.observe(\.status, options: [.new]) { [weak self] playerItem, _ in
            let itemStatus = playerItem.status
            let itemDuration = CMTimeGetSeconds(playerItem.duration)
            Task { @MainActor [weak self] in
                guard let self else { return }
                switch itemStatus {
                case .readyToPlay:
                    self.isBuffering = false
                    if itemDuration.isFinite && itemDuration > 0 {
                        self.duration = itemDuration
                    }
                    if let seekTarget = self.pendingSeekTime, seekTarget >= 3 {
                        self.pendingSeekTime = nil
                        self.seek(to: seekTarget)
                    }
                case .failed:
                    self.isBuffering = false
                    self.isPlaying = false
                    self.hasFailed = true
                default:
                    break
                }
            }
        }

        player.allowsExternalPlayback = false
        player.usesExternalPlaybackWhileExternalScreenIsActive = false
        if !preserveMuteState {
            player.isMuted = true
        }
        player.replaceCurrentItem(with: item)
        player.play()
    }

    func retryLoad() {
        guard let req = lastStreamRequest else { return }
        HapticEngine.selection()
        let resume = currentTime >= 3 ? currentTime : nil
        loadStream(
            urlString: req.url,
            referer: req.referer,
            origin: req.origin,
            title: req.title,
            subtitle: req.subtitle,
            resumeTime: resume,
            preserveMuteState: true
        )
    }

    func seek(to seconds: Double) {
        let clamped = max(0, duration > 0 ? min(seconds, duration) : seconds)
        let target = CMTime(seconds: clamped, preferredTimescale: 600)
        let tolerance = CMTime(seconds: 0.5, preferredTimescale: 600)
        currentTime = clamped
        player.seek(to: target, toleranceBefore: tolerance, toleranceAfter: tolerance)
    }

    func restartFromBeginning() {
        HapticEngine.selection()
        pendingSeekTime = nil
        seek(to: 0)
        player.play()
    }

    func pauseAndSave() {
        if currentTime >= 2 {
            onProgressCallback?(currentTime, duration)
        }
        player.pause()
        isPlaying = false
    }

    func cleanup() {
        pauseAndSave()
        if let token = timeObserverToken {
            player.removeTimeObserver(token)
            timeObserverToken = nil
        }
        statusObservation?.invalidate()
        timeControlObservation?.invalidate()
        player.replaceCurrentItem(with: nil)
    }

    deinit {
        if let token = timeObserverToken {
            player.removeTimeObserver(token)
        }
        player.pause()
    }
}

// MARK: - Native Apple TV AVPlayerViewController (iOS 26 Liquid Glass AVKit)

struct NativeAppleTVPlayerView: UIViewControllerRepresentable {
    let controller: VideoPlayerController

    func makeCoordinator() -> Coordinator {
        Coordinator(controller: controller)
    }

    func makeUIViewController(context: Context) -> AVPlayerViewController {
        let playerVC = AVPlayerViewController()
        playerVC.player = controller.player
        playerVC.delegate = context.coordinator
        playerVC.showsPlaybackControls = true
        playerVC.allowsPictureInPicturePlayback = true
        playerVC.canStartPictureInPictureAutomaticallyFromInline = true
        playerVC.entersFullScreenWhenPlaybackBegins = false
        playerVC.exitsFullScreenWhenPlaybackEnds = false
        playerVC.updatesNowPlayingInfoCenter = true
        playerVC.videoGravity = .resizeAspect
        playerVC.speeds = VideoPlayerController.playbackSpeeds
        playerVC.view.backgroundColor = .black
        return playerVC
    }

    func updateUIViewController(_ uiViewController: AVPlayerViewController, context: Context) {
        if uiViewController.player !== controller.player {
            uiViewController.player = controller.player
        }
        context.coordinator.controller = controller
    }

    final class Coordinator: NSObject, AVPlayerViewControllerDelegate {
        var controller: VideoPlayerController

        init(controller: VideoPlayerController) {
            self.controller = controller
        }

        func playerViewController(
            _ playerViewController: AVPlayerViewController,
            willBeginFullScreenPresentationWithAnimationCoordinator coordinator: UIViewControllerTransitionCoordinator
        ) {
            Task { @MainActor in
                self.controller.isInFullscreen = true
                OrientationController.allowAllVideoOrientations()
            }
        }

        func playerViewController(
            _ playerViewController: AVPlayerViewController,
            willEndFullScreenPresentationWithAnimationCoordinator coordinator: UIViewControllerTransitionCoordinator
        ) {
            coordinator.animate(alongsideTransition: nil) { context in
                guard !context.isCancelled else { return }
                Task { @MainActor in
                    self.controller.isInFullscreen = false
                    OrientationController.lockPortrait()
                }
            }
        }

        func playerViewControllerWillStartPictureInPicture(_ playerViewController: AVPlayerViewController) {
            Task { @MainActor in
                self.controller.isPiPActive = true
            }
        }

        func playerViewControllerDidStopPictureInPicture(_ playerViewController: AVPlayerViewController) {
            Task { @MainActor in
                self.controller.isPiPActive = false
            }
        }

        func playerViewController(
            _ playerViewController: AVPlayerViewController,
            restoreUserInterfaceForPictureInPictureStopWithCompletionHandler completionHandler: @escaping (Bool) -> Void
        ) {
            completionHandler(true)
        }
    }
}
