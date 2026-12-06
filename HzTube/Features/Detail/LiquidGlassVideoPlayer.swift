import AVFoundation
import AVKit
import Observation
import SwiftUI
import UIKit

// MARK: - Video Player Controller

@Observable
@MainActor
final class VideoPlayerController: NSObject {
    nonisolated(unsafe) let player: AVPlayer = {
        let p = AVPlayer()
        p.automaticallyWaitsToMinimizeStalling = true
        p.allowsExternalPlayback = true
        return p
    }()

    var isPlaying: Bool = false
    var isBuffering: Bool = true
    var isMuted: Bool = false
    var isFillMode: Bool = false
    var currentSpeed: Float = 1.0
    var currentTime: Double = 0
    var duration: Double = 0
    var isPiPPossible: Bool = false
    var isPiPActive: Bool = false
    var hasFailed: Bool = false

    nonisolated(unsafe) private var timeObserverToken: Any?
    private var statusObservation: NSKeyValueObservation?
    private var timeControlObservation: NSKeyValueObservation?
    private var pipPossibleObservation: NSKeyValueObservation?
    private var pipActiveObservation: NSKeyValueObservation?
    private var pipController: AVPictureInPictureController?

    private var pendingSeekTime: Double?
    private var lastSavedTime: Double = 0
    private var lastStreamRequest: (url: String, referer: String, origin: String)?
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

    func loadStream(urlString: String, referer: String, origin: String, resumeTime: Double? = nil) {
        lastStreamRequest = (url: urlString, referer: referer, origin: origin)

        guard let url = URL(string: urlString) else {
            hasFailed = true
            isBuffering = false
            return
        }

        hasFailed = false
        isBuffering = true
        isPlaying = true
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

        player.replaceCurrentItem(with: item)
        player.isMuted = isMuted
        player.playImmediately(atRate: currentSpeed)
    }

    func retryLoad() {
        guard let req = lastStreamRequest else { return }
        HapticEngine.selection()
        let resume = currentTime >= 3 ? currentTime : nil
        loadStream(urlString: req.url, referer: req.referer, origin: req.origin, resumeTime: resume)
    }

    func attachPictureInPicture(to playerLayer: AVPlayerLayer) {
        guard AVPictureInPictureController.isPictureInPictureSupported() else { return }
        if pipController?.playerLayer === playerLayer { return }

        pipPossibleObservation?.invalidate()
        pipActiveObservation?.invalidate()

        let pip = AVPictureInPictureController(playerLayer: playerLayer)
        pip?.canStartPictureInPictureAutomaticallyFromInline = true
        pipController = pip

        pipPossibleObservation = pip?.observe(\.isPictureInPicturePossible, options: [.initial, .new]) { [weak self] controller, _ in
            let possible = controller.isPictureInPicturePossible
            Task { @MainActor [weak self] in
                self?.isPiPPossible = possible
            }
        }
        pipActiveObservation = pip?.observe(\.isPictureInPictureActive, options: [.initial, .new]) { [weak self] controller, _ in
            let active = controller.isPictureInPictureActive
            Task { @MainActor [weak self] in
                self?.isPiPActive = active
            }
        }
    }

    func togglePiP() {
        guard let pipController else { return }
        HapticEngine.selection()
        if pipController.isPictureInPictureActive {
            pipController.stopPictureInPicture()
        } else if pipController.isPictureInPicturePossible {
            pipController.startPictureInPicture()
        }
    }

    func togglePlay() {
        HapticEngine.impact(.medium)
        let shouldPause = player.timeControlStatus != .paused || player.rate > 0 || isPlaying
        if shouldPause {
            player.pause()
            isPlaying = false
            isBuffering = false
        } else {
            isPlaying = true
            player.playImmediately(atRate: currentSpeed)
        }
    }

    func toggleMute() {
        HapticEngine.selection()
        isMuted.toggle()
        player.isMuted = isMuted
    }

    func toggleFillMode() {
        HapticEngine.selection()
        isFillMode.toggle()
    }

    func setSpeed(_ rate: Float) {
        HapticEngine.selection()
        currentSpeed = rate
        if player.timeControlStatus != .paused || player.rate > 0 || isPlaying {
            player.rate = rate
        }
    }

    func seek(to seconds: Double) {
        let clamped = max(0, duration > 0 ? min(seconds, duration) : seconds)
        let target = CMTime(seconds: clamped, preferredTimescale: 600)
        let tolerance = CMTime(seconds: 0.5, preferredTimescale: 600)
        currentTime = clamped
        player.seek(to: target, toleranceBefore: tolerance, toleranceAfter: tolerance)
    }

    func seekBy(_ delta: Double) {
        HapticEngine.impact(.medium)
        seek(to: currentTime + delta)
    }

    func restartFromBeginning() {
        HapticEngine.selection()
        pendingSeekTime = nil
        seek(to: 0)
        isPlaying = true
        player.playImmediately(atRate: currentSpeed)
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
        pipPossibleObservation?.invalidate()
        pipActiveObservation?.invalidate()
        pipController = nil
        player.replaceCurrentItem(with: nil)
    }

    deinit {
        if let token = timeObserverToken {
            player.removeTimeObserver(token)
        }
        player.pause()
    }
}

// MARK: - AVPlayerLayer UIViewRepresentable

private final class PlayerLayerHostView: UIView {
    override static var layerClass: AnyClass { AVPlayerLayer.self }

    var playerLayer: AVPlayerLayer {
        // swiftlint:disable:next force_cast
        layer as! AVPlayerLayer
    }
}

private struct AVPlayerSurfaceView: UIViewRepresentable {
    let controller: VideoPlayerController
    let isFillMode: Bool

    func makeUIView(context: Context) -> PlayerLayerHostView {
        let view = PlayerLayerHostView()
        view.backgroundColor = .black
        view.isUserInteractionEnabled = false
        view.playerLayer.player = controller.player
        view.playerLayer.videoGravity = isFillMode ? .resizeAspectFill : .resizeAspect
        controller.attachPictureInPicture(to: view.playerLayer)
        return view
    }

    func updateUIView(_ uiView: PlayerLayerHostView, context: Context) {
        if uiView.playerLayer.player !== controller.player {
            uiView.playerLayer.player = controller.player
        }
        let targetGravity: AVLayerVideoGravity = isFillMode ? .resizeAspectFill : .resizeAspect
        if uiView.playerLayer.videoGravity != targetGravity {
            uiView.playerLayer.videoGravity = targetGravity
        }
        controller.attachPictureInPicture(to: uiView.playerLayer)
    }
}

// MARK: - Native AirPlay Route Picker

private struct AirPlayRoutePickerView: UIViewRepresentable {
    func makeUIView(context: Context) -> AVRoutePickerView {
        let picker = AVRoutePickerView()
        picker.backgroundColor = .clear
        picker.tintColor = .white
        picker.activeTintColor = UIColor.systemBlue
        picker.prioritizesVideoDevices = true
        return picker
    }

    func updateUIView(_ uiView: AVRoutePickerView, context: Context) {}
}

// MARK: - Liquid Glass Video Player View

struct LiquidGlassVideoPlayer: View {
    let controller: VideoPlayerController
    let title: String?
    let code: String?
    let activeVariant: VideoVariant?
    let variants: [VideoVariant]
    let onSelectVariant: (VideoVariant) -> Void
    let showResumeBanner: Bool
    let savedResumeTime: Double?
    let onRestartFromBeginning: () -> Void
    let onDismissResumeBanner: () -> Void
    let isFullscreen: Bool
    let onToggleFullscreen: () -> Void

    @Environment(AppStore.self) private var store

    @State private var controlsVisible = true
    @State private var isLocked = false
    @State private var showRemainingTime = true
    @State private var isScrubbing = false
    @State private var scrubTime: Double = 0
    @State private var hideControlsTask: Task<Void, Never>?

    // Double-Tap Seek Ripple Feedback
    @State private var seekRippleSide: SeekSide?
    @State private var seekRippleID = UUID()

    private enum SeekSide {
        case backward
        case forward
    }

    private let speedOptions: [Float] = [0.5, 0.75, 1.0, 1.25, 1.5, 2.0]

    private var displayedTime: Double {
        isScrubbing ? scrubTime : controller.currentTime
    }

    private var progressRatio: Double {
        guard controller.duration > 0 else { return 0 }
        return min(1.0, max(0.0, displayedTime / controller.duration))
    }

    var body: some View {
        ZStack {
            Color.black

            // 1. Native Hardware AVPlayerLayer Surface (non-interactive)
            AVPlayerSurfaceView(controller: controller, isFillMode: controller.isFillMode)
                .ignoresSafeArea(edges: isFullscreen ? .all : [])
                .allowsHitTesting(false)

            // 2. Background Gesture Layer (Single-tap controls toggle + Double-tap ±10s seek)
            if !isLocked {
                backgroundGestureLayer
                    .zIndex(1)
            }

            // 3. Double-Tap Liquid Glass Seek Ripple
            if let side = seekRippleSide {
                seekRippleOverlay(side: side)
                    .zIndex(5)
            }

            // 4. Liquid Glass HUD Overlay (Native iOS 26 .buttonStyle(.glass) for 100% reliable taps)
            if !isLocked && controlsVisible {
                hudOverlay
                    .zIndex(10)
                    .transition(.opacity)
            }

            // 5. Locked Screen Overlay + Unlock Glass Pill
            if isLocked {
                lockedOverlay
                    .zIndex(20)
            }

            // 6. Failure Overlay with Retry Action
            if controller.hasFailed {
                failureOverlay
                    .zIndex(30)
            }
        }
        .environment(\.colorScheme, .dark)
        .onAppear {
            scheduleAutoHide()
        }
        .onChange(of: controller.isPlaying) { _, playing in
            if playing {
                scheduleAutoHide()
            } else {
                cancelAutoHide()
                withAnimation(.easeInOut(duration: 0.2)) {
                    controlsVisible = true
                }
            }
        }
        .onDisappear {
            cancelAutoHide()
        }
    }

    // MARK: - Background Gesture Layer

    private var backgroundGestureLayer: some View {
        HStack(spacing: 0) {
            Color.clear
                .contentShape(Rectangle())
                .onTapGesture(count: 2) {
                    triggerDoubleTapSeek(.backward)
                }
                .onTapGesture(count: 1) {
                    toggleControls()
                }

            Color.clear
                .contentShape(Rectangle())
                .onTapGesture(count: 1) {
                    toggleControls()
                }

            Color.clear
                .contentShape(Rectangle())
                .onTapGesture(count: 2) {
                    triggerDoubleTapSeek(.forward)
                }
                .onTapGesture(count: 1) {
                    toggleControls()
                }
        }
    }

    // MARK: - Seek Ripple Overlay

    private func seekRippleOverlay(side: SeekSide) -> some View {
        HStack {
            if side == .forward { Spacer() }
            VStack(spacing: 4) {
                Image(systemName: side == .backward ? "gobackward.10" : "goforward.10")
                    .font(.system(size: isFullscreen ? 28 : 20, weight: .bold))
                Text(side == .backward ? "-10s" : "+10s")
                    .font(.caption.weight(.heavy))
            }
            .foregroundStyle(Color.white)
            .frame(width: isFullscreen ? 92 : 70, height: isFullscreen ? 92 : 70)
            .glassEffect(.clear, in: Circle())
            .padding(.horizontal, isFullscreen ? 64 : 24)
            if side == .backward { Spacer() }
        }
        .id(seekRippleID)
        .transition(.scale(scale: 0.72).combined(with: .opacity))
        .allowsHitTesting(false)
    }

    // MARK: - Locked Overlay

    private var lockedOverlay: some View {
        ZStack(alignment: .bottom) {
            Color.clear
                .contentShape(Rectangle())

            Button {
                HapticEngine.notification(.warning)
                withAnimation(.spring(response: 0.32, dampingFraction: 0.82)) {
                    isLocked = false
                    controlsVisible = true
                }
                scheduleAutoHide()
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "lock.fill")
                        .font(.caption.weight(.bold))
                    Text(isFullscreen ? "Màn hình đã khóa · Chạm để mở" : "Đã khóa · Mở")
                        .font(.caption.weight(.bold))
                }
                .foregroundStyle(Color.white)
            }
            .buttonStyle(.glass)
            .buttonBorderShape(.capsule)
            .controlSize(isFullscreen ? ControlSize.regular : ControlSize.small)
            .padding(.bottom, isFullscreen ? 28 : 14)
        }
    }

    // MARK: - Failure Overlay

    private var failureOverlay: some View {
        VStack(spacing: 12) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.title)
                .foregroundStyle(store.accentColor)

            Text("Không thể phát luồng video này")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Color.white)

            Button {
                controller.retryLoad()
            } label: {
                Label("Thử lại", systemImage: "arrow.clockwise")
                    .font(.caption.weight(.bold))
            }
            .buttonStyle(.glassProminent)
            .buttonBorderShape(.capsule)
            .controlSize(.small)
            .tint(store.accentColor)
        }
        .padding(18)
        .background {
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(Color.black.opacity(0.68))
                .overlay(
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .stroke(Color.white.opacity(0.18), lineWidth: 0.5)
                )
                .allowsHitTesting(false)
        }
    }

    // MARK: - HUD Overlay

    private var hudOverlay: some View {
        ZStack {
            // Subtle Top & Bottom Scrim Gradients (never block taps)
            VStack(spacing: 0) {
                LinearGradient(
                    colors: [Color.black.opacity(0.72), Color.black.opacity(0.20), Color.clear],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .frame(height: isFullscreen ? 104 : 58)

                Spacer()

                LinearGradient(
                    colors: [Color.clear, Color.black.opacity(0.32), Color.black.opacity(0.84)],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .frame(height: isFullscreen ? 136 : 78)
            }
            .allowsHitTesting(false)

            VStack(spacing: 0) {
                topBar

                Spacer(minLength: 4)

                centerPlaybackTrio

                Spacer(minLength: 4)

                if showResumeBanner, let savedResumeTime {
                    resumeBanner(time: savedResumeTime)
                        .padding(.bottom, 4)
                }

                bottomBar
            }
            .padding(.horizontal, isFullscreen ? 24 : 10)
            .padding(.top, isFullscreen ? 16 : 6)
            .padding(.bottom, isFullscreen ? 16 : 6)
        }
    }

    // MARK: - Top Control Bar

    private var topBar: some View {
        let ctrlSize: ControlSize = isFullscreen ? .regular : .small

        return HStack(spacing: 8) {
            if isFullscreen {
                Button {
                    HapticEngine.impact(.light)
                    onToggleFullscreen()
                } label: {
                    Image(systemName: "chevron.backward")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(Color.white)
                }
                .buttonStyle(.glass)
                .buttonBorderShape(.circle)
                .controlSize(.regular)
            }

            HStack(spacing: 6) {
                if let code, !code.isEmpty {
                    Text(code)
                        .font(.system(size: isFullscreen ? 11 : 10, weight: .heavy, design: .rounded))
                        .foregroundStyle(Color.white)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(store.accentColor.opacity(0.78), in: Capsule())
                }

                Text(title ?? "Đang phát video")
                    .font(isFullscreen ? .subheadline.weight(.bold) : .caption.weight(.bold))
                    .foregroundStyle(Color.white)
                    .lineLimit(1)
            }
            .allowsHitTesting(false)

            Spacer(minLength: 6)

            HStack(spacing: 6) {
                // Native AirPlay Route Picker (non-interactive backdrop so UIKit tap passes cleanly)
                AirPlayRoutePickerView()
                    .frame(width: isFullscreen ? 38 : 30, height: isFullscreen ? 38 : 30)
                    .background {
                        Circle()
                            .fill(Color.clear)
                            .glassEffect(.clear, in: Circle())
                            .allowsHitTesting(false)
                    }

                GlassEffectContainer(spacing: 6) {
                    HStack(spacing: 6) {
                        if controller.isPiPPossible {
                            Button {
                                controller.togglePiP()
                                scheduleAutoHide()
                            } label: {
                                Image(systemName: controller.isPiPActive ? "pip.exit" : "pip.enter")
                                    .font(.system(size: isFullscreen ? 14 : 12, weight: .semibold))
                                    .foregroundStyle(Color.white)
                            }
                            .buttonStyle(.glass)
                            .buttonBorderShape(.circle)
                            .controlSize(ctrlSize)
                        }

                        Button {
                            controller.toggleFillMode()
                            scheduleAutoHide()
                        } label: {
                            Image(
                                systemName: controller.isFillMode
                                    ? "arrow.down.right.and.arrow.up.left"
                                    : "arrow.up.left.and.arrow.down.right"
                            )
                            .font(.system(size: isFullscreen ? 14 : 11, weight: .semibold))
                            .foregroundStyle(Color.white)
                        }
                        .buttonStyle(.glass)
                        .buttonBorderShape(.circle)
                        .controlSize(ctrlSize)

                        Button {
                            controller.toggleMute()
                            scheduleAutoHide()
                        } label: {
                            Image(systemName: controller.isMuted ? "speaker.slash.fill" : "speaker.wave.2.fill")
                                .font(.system(size: isFullscreen ? 14 : 12, weight: .semibold))
                                .foregroundStyle(Color.white)
                        }
                        .buttonStyle(.glass)
                        .buttonBorderShape(.circle)
                        .controlSize(ctrlSize)
                    }
                }
            }
        }
    }

    // MARK: - Center Liquid Glass Playback Trio

    private var centerPlaybackTrio: some View {
        GlassEffectContainer(spacing: isFullscreen ? 30 : 18) {
            HStack(spacing: isFullscreen ? 30 : 18) {
                Button {
                    controller.seekBy(-10)
                    scheduleAutoHide()
                } label: {
                    Image(systemName: "gobackward.10")
                        .font(.system(size: isFullscreen ? 22 : 16, weight: .semibold))
                        .foregroundStyle(Color.white)
                        .frame(width: isFullscreen ? 42 : 28, height: isFullscreen ? 42 : 28)
                }
                .buttonStyle(.glass)
                .buttonBorderShape(.circle)

                Button {
                    controller.togglePlay()
                    scheduleAutoHide()
                } label: {
                    ZStack {
                        if controller.isBuffering {
                            ProgressView()
                                .tint(Color.white)
                        } else {
                            Image(systemName: controller.isPlaying ? "pause.fill" : "play.fill")
                                .font(.system(size: isFullscreen ? 28 : 20, weight: .bold))
                                .foregroundStyle(Color.white)
                                .contentTransition(.symbolEffect(.replace))
                                .offset(x: controller.isPlaying ? 0 : 1.5)
                        }
                    }
                    .frame(width: isFullscreen ? 54 : 38, height: isFullscreen ? 54 : 38)
                }
                .buttonStyle(.glass)
                .buttonBorderShape(.circle)

                Button {
                    controller.seekBy(10)
                    scheduleAutoHide()
                } label: {
                    Image(systemName: "goforward.10")
                        .font(.system(size: isFullscreen ? 22 : 16, weight: .semibold))
                        .foregroundStyle(Color.white)
                        .frame(width: isFullscreen ? 42 : 28, height: isFullscreen ? 42 : 28)
                }
                .buttonStyle(.glass)
                .buttonBorderShape(.circle)
            }
        }
    }

    // MARK: - Resume Banner

    private func resumeBanner(time: Double) -> some View {
        HStack(spacing: 8) {
            Image(systemName: "play.circle.fill")
                .font(.caption.weight(.bold))
                .foregroundStyle(store.accentColor)

            Text("Tiếp tục từ \(TimeFormatterHelper.formatPlaybackTime(time))")
                .font(.caption2.weight(.semibold))
                .foregroundStyle(Color.white)

            Button {
                onRestartFromBeginning()
            } label: {
                Text("Xem từ đầu")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(Color.white)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3.5)
                    .background(store.accentColor, in: Capsule())
                    .contentShape(Capsule())
            }
            .buttonStyle(.plain)

            Button {
                onDismissResumeBanner()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(Color.white.opacity(0.8))
                    .frame(width: 22, height: 22)
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .background {
            Capsule()
                .fill(Color.black.opacity(0.68))
                .overlay(
                    Capsule()
                        .stroke(Color.white.opacity(0.18), lineWidth: 0.5)
                )
                .allowsHitTesting(false)
        }
        .transition(.move(edge: .bottom).combined(with: .opacity))
    }

    // MARK: - Bottom Bar & Scrubber

    private var bottomBar: some View {
        let ctrlSize: ControlSize = isFullscreen ? .regular : .small
        let pillShape: ButtonBorderShape = isFullscreen ? .capsule : .circle

        return VStack(spacing: isFullscreen ? 8 : 4) {
            scrubberTrack

            HStack(spacing: 8) {
                HStack(spacing: 4) {
                    Text(TimeFormatterHelper.formatPlaybackTime(displayedTime))
                        .font(.caption2.weight(.semibold).monospacedDigit())
                        .foregroundStyle(Color.white)

                    Text("/")
                        .font(.caption2)
                        .foregroundStyle(Color.white.opacity(0.55))

                    Button {
                        HapticEngine.selection()
                        showRemainingTime.toggle()
                        scheduleAutoHide()
                    } label: {
                        Text(
                            showRemainingTime && controller.duration > 0
                                ? "-\(TimeFormatterHelper.formatPlaybackTime(max(0, controller.duration - displayedTime)))"
                                : TimeFormatterHelper.formatPlaybackTime(controller.duration)
                        )
                        .font(.caption2.weight(.semibold).monospacedDigit())
                        .foregroundStyle(Color.white.opacity(0.9))
                        .padding(.vertical, 4)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }

                Spacer(minLength: 6)

                GlassEffectContainer(spacing: 6) {
                    HStack(spacing: 6) {
                        // Lock Screen
                        Button {
                            HapticEngine.notification(.warning)
                            withAnimation(.spring(response: 0.32, dampingFraction: 0.82)) {
                                isLocked = true
                                controlsVisible = false
                            }
                            cancelAutoHide()
                        } label: {
                            HStack(spacing: 4) {
                                Image(systemName: "lock.open")
                                    .font(.system(size: isFullscreen ? 13 : 11, weight: .semibold))
                                if isFullscreen {
                                    Text("Khóa")
                                        .font(.caption2.weight(.bold))
                                }
                            }
                            .foregroundStyle(Color.white)
                        }
                        .buttonStyle(.glass)
                        .buttonBorderShape(pillShape)
                        .controlSize(ctrlSize)

                        // Speed Picker Menu (Native iOS 26 Glass Menu)
                        Menu {
                            ForEach(speedOptions, id: \.self) { rate in
                                Button {
                                    controller.setSpeed(rate)
                                    scheduleAutoHide()
                                } label: {
                                    HStack {
                                        Text(rate == 1.0 ? "Bình thường (1.0x)" : "\(String(format: "%g", Double(rate)))x")
                                        if controller.currentSpeed == rate {
                                            Image(systemName: "checkmark")
                                        }
                                    }
                                }
                            }
                        } label: {
                            HStack(spacing: 3) {
                                if isFullscreen {
                                    Image(systemName: "speedometer")
                                        .font(.caption2.weight(.bold))
                                }
                                Text("\(String(format: "%g", Double(controller.currentSpeed)))x")
                                    .font(.caption2.weight(.bold).monospacedDigit())
                            }
                            .foregroundStyle(Color.white)
                        }
                        .buttonStyle(.glass)
                        .buttonBorderShape(.capsule)
                        .controlSize(ctrlSize)

                        // Quality Picker Menu in Fullscreen
                        if isFullscreen && variants.count > 1 {
                            Menu {
                                ForEach(variants) { variant in
                                    Button {
                                        onSelectVariant(variant)
                                        scheduleAutoHide()
                                    } label: {
                                        HStack {
                                            Text(variant.displayLabel)
                                            if activeVariant?.url == variant.url {
                                                Image(systemName: "checkmark")
                                            }
                                        }
                                    }
                                }
                            } label: {
                                Text(activeVariant?.shortTag ?? "HD")
                                    .font(.caption2.weight(.heavy))
                                    .foregroundStyle(Color.white)
                            }
                            .buttonStyle(.glassProminent)
                            .buttonBorderShape(.capsule)
                            .controlSize(ctrlSize)
                            .tint(store.accentColor)
                        }

                        // Fullscreen Toggle
                        Button {
                            HapticEngine.impact(.light)
                            onToggleFullscreen()
                        } label: {
                            HStack(spacing: 4) {
                                Image(systemName: isFullscreen ? "arrow.down.right.and.arrow.up.left" : "viewfinder")
                                    .font(.system(size: isFullscreen ? 13 : 11, weight: .bold))
                                if isFullscreen {
                                    Text("Thu nhỏ")
                                        .font(.caption2.weight(.bold))
                                }
                            }
                            .foregroundStyle(Color.white)
                        }
                        .buttonStyle(.glass)
                        .buttonBorderShape(pillShape)
                        .controlSize(ctrlSize)
                    }
                }
            }
        }
    }

    // MARK: - Interactive Scrubber (Offset-based, Zero Overlap)

    private var scrubberTrack: some View {
        GeometryReader { scrubGeo in
            let width = max(scrubGeo.size.width, 1)
            let thumbSize: CGFloat = isScrubbing ? 16 : 12
            let thumbX = width * progressRatio
            let clampedThumbOffset = min(max(0, thumbX - thumbSize / 2), max(0, width - thumbSize))

            ZStack(alignment: .leading) {
                Capsule()
                    .fill(Color.white.opacity(0.28))
                    .frame(height: isScrubbing ? 6 : 4)

                Capsule()
                    .fill(store.accentColor)
                    .frame(width: thumbX, height: isScrubbing ? 6 : 4)

                Circle()
                    .fill(Color.white)
                    .frame(width: thumbSize, height: thumbSize)
                    .shadow(color: Color.black.opacity(0.45), radius: 3)
                    .offset(x: clampedThumbOffset)
                    .animation(.spring(response: 0.22, dampingFraction: 0.78), value: isScrubbing)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .overlay(alignment: .topLeading) {
                if isScrubbing {
                    Text(TimeFormatterHelper.formatPlaybackTime(scrubTime))
                        .font(.caption2.weight(.heavy).monospacedDigit())
                        .foregroundStyle(Color.white)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(store.accentColor.opacity(0.92), in: Capsule())
                        .offset(
                            x: min(max(0, thumbX - 28), max(0, width - 58)),
                            y: -30
                        )
                        .allowsHitTesting(false)
                }
            }
            .contentShape(Rectangle())
            .highPriorityGesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        guard controller.duration > 0 else { return }
                        if !isScrubbing {
                            isScrubbing = true
                            cancelAutoHide()
                        }
                        let ratio = min(1.0, max(0.0, value.location.x / width))
                        scrubTime = ratio * controller.duration
                    }
                    .onEnded { _ in
                        if isScrubbing {
                            controller.seek(to: scrubTime)
                            isScrubbing = false
                            scheduleAutoHide()
                        }
                    }
            )
        }
        .frame(height: 24)
    }

    // MARK: - Controls Visibility & Double-Tap Helpers

    private func toggleControls() {
        withAnimation(.easeInOut(duration: 0.22)) {
            controlsVisible.toggle()
        }
        if controlsVisible {
            scheduleAutoHide()
        } else {
            cancelAutoHide()
        }
    }

    private func scheduleAutoHide() {
        cancelAutoHide()
        guard controller.isPlaying, !isScrubbing, !isLocked else { return }
        hideControlsTask = Task {
            try? await Task.sleep(for: .seconds(4.0))
            guard !Task.isCancelled else { return }
            if controller.isPlaying && !isScrubbing && !isLocked {
                withAnimation(.easeInOut(duration: 0.26)) {
                    controlsVisible = false
                }
            }
        }
    }

    private func cancelAutoHide() {
        hideControlsTask?.cancel()
        hideControlsTask = nil
    }

    private func triggerDoubleTapSeek(_ side: SeekSide) {
        controller.seekBy(side == .backward ? -10 : 10)
        seekRippleID = UUID()
        withAnimation(.spring(response: 0.28, dampingFraction: 0.7)) {
            seekRippleSide = side
        }
        let currentID = seekRippleID
        Task {
            try? await Task.sleep(for: .milliseconds(560))
            if seekRippleID == currentID {
                withAnimation(.easeOut(duration: 0.24)) {
                    seekRippleSide = nil
                }
            }
        }
    }
}
