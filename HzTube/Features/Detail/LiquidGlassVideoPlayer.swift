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
        if isPlaying {
            player.pause()
        } else {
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
        if isPlaying {
            player.rate = rate
        }
    }

    func seek(to seconds: Double) {
        let clamped = max(0, duration > 0 ? min(seconds, duration) : seconds)
        let target = CMTime(seconds: clamped, preferredTimescale: 600)
        currentTime = clamped
        player.seek(to: target, toleranceBefore: .zero, toleranceAfter: .zero)
    }

    func seekBy(_ delta: Double) {
        HapticEngine.impact(.medium)
        seek(to: currentTime + delta)
    }

    func restartFromBeginning() {
        HapticEngine.selection()
        pendingSeekTime = nil
        seek(to: 0)
        player.playImmediately(atRate: currentSpeed)
    }

    func pauseAndSave() {
        if currentTime >= 2 {
            onProgressCallback?(currentTime, duration)
        }
        player.pause()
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
        GeometryReader { geo in
            ZStack {
                Color.black

                // 1. Native Hardware AVPlayerLayer Surface
                AVPlayerSurfaceView(controller: controller, isFillMode: controller.isFillMode)
                    .ignoresSafeArea(edges: isFullscreen ? .all : [])

                // 2. Gesture Layer (Single-tap controls toggle + Double-tap ±10s seek)
                if !isLocked {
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

                // 3. Double-Tap Liquid Glass Seek Ripple
                if let side = seekRippleSide {
                    HStack {
                        if side == .forward { Spacer() }
                        VStack(spacing: 4) {
                            Image(systemName: side == .backward ? "gobackward.10" : "goforward.10")
                                .font(.system(size: isFullscreen ? 30 : 22, weight: .bold))
                            Text(side == .backward ? "-10s" : "+10s")
                                .font(.caption.weight(.heavy))
                        }
                        .foregroundStyle(.white)
                        .frame(width: isFullscreen ? 94 : 74, height: isFullscreen ? 94 : 74)
                        .glassEffect(.clear, in: Circle())
                        .padding(.horizontal, isFullscreen ? 64 : 26)
                        if side == .backward { Spacer() }
                    }
                    .id(seekRippleID)
                    .transition(.scale(scale: 0.72).combined(with: .opacity))
                    .allowsHitTesting(false)
                }

                // 4. Locked Screen Floating Glass Pill
                if isLocked {
                    VStack {
                        Spacer()
                        Button {
                            HapticEngine.notification(.warning)
                            withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                                isLocked = false
                                controlsVisible = true
                            }
                            scheduleAutoHide()
                        } label: {
                            HStack(spacing: 7) {
                                Image(systemName: "lock.fill")
                                    .font(.caption.weight(.bold))
                                Text(isFullscreen ? "Màn hình đã khóa • Chạm để mở khóa" : "Đã khóa • Mở")
                                    .font(.caption.weight(.bold))
                            }
                            .foregroundStyle(.white)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 10)
                            .glassEffect(.regular.interactive(), in: Capsule())
                        }
                        .buttonStyle(.plain)
                        .padding(.bottom, isFullscreen ? 28 : 14)
                    }
                }

                // 5. Liquid Glass HUD Overlay
                if !isLocked && controlsVisible {
                    hudOverlay(in: geo.size)
                        .transition(.opacity.animation(.easeInOut(duration: 0.22)))
                }

                // 6. Failure Overlay
                if controller.hasFailed {
                    VStack(spacing: 10) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .font(.largeTitle)
                            .foregroundStyle(store.accentColor)
                        Text("Không thể phát luồng video này")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.white)
                    }
                    .padding(20)
                    .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                }
            }
        }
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

    // MARK: - HUD Overlay

    private func hudOverlay(in containerSize: CGSize) -> some View {
        ZStack {
            // Subtle Top & Bottom Scrim Gradients
            VStack(spacing: 0) {
                LinearGradient(
                    colors: [.black.opacity(0.72), .black.opacity(0.22), .clear],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .frame(height: isFullscreen ? 104 : 58)

                Spacer()

                LinearGradient(
                    colors: [.clear, .black.opacity(0.32), .black.opacity(0.84)],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .frame(height: isFullscreen ? 136 : 74)
            }
            .allowsHitTesting(false)

            VStack(spacing: 0) {
                // TOP BAR
                topBar

                Spacer(minLength: 4)

                // CENTER PLAYBACK TRIO
                centerPlaybackTrio

                Spacer(minLength: 4)

                // RESUME BANNER
                if showResumeBanner, let savedResumeTime {
                    resumeBanner(time: savedResumeTime)
                        .padding(.bottom, 6)
                }

                // BOTTOM SCRUBBER & ACTIONS
                bottomBar(containerWidth: containerSize.width)
            }
            .padding(.horizontal, isFullscreen ? 26 : 12)
            .padding(.top, isFullscreen ? 16 : 8)
            .padding(.bottom, isFullscreen ? 18 : 8)
        }
    }

    // MARK: - Top Control Bar

    private var topBar: some View {
        HStack(spacing: 10) {
            if isFullscreen {
                Button {
                    HapticEngine.impact(.light)
                    onToggleFullscreen()
                } label: {
                    Image(systemName: "chevron.backward")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 38, height: 38)
                        .glassEffect(.clear.interactive(), in: Circle())
                }
                .buttonStyle(.plain)
            }

            HStack(spacing: 8) {
                if let code, !code.isEmpty {
                    Text(code)
                        .font(.system(size: isFullscreen ? 11 : 10, weight: .heavy, design: .rounded))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3.5)
                        .glassEffect(.clear.tint(store.accentColor.opacity(0.55)), in: Capsule())
                }

                Text(title ?? "Đang phát video")
                    .font(isFullscreen ? .subheadline.weight(.bold) : .caption.weight(.bold))
                    .foregroundStyle(.white)
                    .lineLimit(1)
            }

            Spacer(minLength: 8)

            GlassEffectContainer(spacing: 8) {
                HStack(spacing: 8) {
                    // AirPlay Button
                    AirPlayRoutePickerView()
                        .frame(width: isFullscreen ? 36 : 30, height: isFullscreen ? 36 : 30)
                        .glassEffect(.clear.interactive(), in: Circle())

                    // Picture-in-Picture
                    if controller.isPiPPossible {
                        Button {
                            controller.togglePiP()
                            scheduleAutoHide()
                        } label: {
                            Image(systemName: controller.isPiPActive ? "pip.exit" : "pip.enter")
                                .font(.system(size: isFullscreen ? 15 : 13, weight: .semibold))
                                .foregroundStyle(.white)
                                .frame(width: isFullscreen ? 36 : 30, height: isFullscreen ? 36 : 30)
                                .glassEffect(.clear.interactive(), in: Circle())
                        }
                        .buttonStyle(.plain)
                    }

                    // Aspect Fit / Fill
                    Button {
                        controller.toggleFillMode()
                        scheduleAutoHide()
                    } label: {
                        Image(systemName: controller.isFillMode ? "arrow.down.right.and.arrow.up.left" : "arrow.up.left.and.arrow.down.right")
                            .font(.system(size: isFullscreen ? 15 : 12, weight: .semibold))
                            .foregroundStyle(.white)
                            .frame(width: isFullscreen ? 36 : 30, height: isFullscreen ? 36 : 30)
                            .glassEffect(.clear.interactive(), in: Circle())
                    }
                    .buttonStyle(.plain)

                    // Mute Toggle
                    Button {
                        controller.toggleMute()
                        scheduleAutoHide()
                    } label: {
                        Image(systemName: controller.isMuted ? "speaker.slash.fill" : "speaker.wave.2.fill")
                            .font(.system(size: isFullscreen ? 15 : 13, weight: .semibold))
                            .foregroundStyle(.white)
                            .frame(width: isFullscreen ? 36 : 30, height: isFullscreen ? 36 : 30)
                            .glassEffect(.clear.interactive(), in: Circle())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    // MARK: - Center Liquid Glass Playback Trio

    private var centerPlaybackTrio: some View {
        GlassEffectContainer(spacing: isFullscreen ? 32 : 20) {
            HStack(spacing: isFullscreen ? 32 : 20) {
                Button {
                    controller.seekBy(-10)
                    scheduleAutoHide()
                } label: {
                    Image(systemName: "gobackward.10")
                        .font(.system(size: isFullscreen ? 24 : 18, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(width: isFullscreen ? 56 : 42, height: isFullscreen ? 56 : 42)
                        .glassEffect(.clear.interactive(), in: Circle())
                }
                .buttonStyle(.plain)

                Button {
                    controller.togglePlay()
                    scheduleAutoHide()
                } label: {
                    Group {
                        if controller.isBuffering {
                            ProgressView()
                                .tint(.white)
                                .scaleEffect(isFullscreen ? 1.25 : 0.95)
                        } else {
                            Image(systemName: controller.isPlaying ? "pause.fill" : "play.fill")
                                .font(.system(size: isFullscreen ? 32 : 23, weight: .bold))
                                .foregroundStyle(.white)
                                .contentTransition(.symbolEffect(.replace))
                                .offset(x: controller.isPlaying ? 0 : 2)
                        }
                    }
                    .frame(width: isFullscreen ? 74 : 54, height: isFullscreen ? 74 : 54)
                    .glassEffect(.regular.tint(.black.opacity(0.25)).interactive(), in: Circle())
                }
                .buttonStyle(.plain)

                Button {
                    controller.seekBy(10)
                    scheduleAutoHide()
                } label: {
                    Image(systemName: "goforward.10")
                        .font(.system(size: isFullscreen ? 24 : 18, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(width: isFullscreen ? 56 : 42, height: isFullscreen ? 56 : 42)
                        .glassEffect(.clear.interactive(), in: Circle())
                }
                .buttonStyle(.plain)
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
                .foregroundStyle(.white)

            Button {
                onRestartFromBeginning()
            } label: {
                Text("Xem từ đầu")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3.5)
                    .background(store.accentColor, in: Capsule())
            }
            .buttonStyle(.plain)

            Button {
                onDismissResumeBanner()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(.white.opacity(0.75))
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 7)
        .glassEffect(.regular, in: Capsule())
        .transition(.move(edge: .bottom).combined(with: .opacity))
    }

    // MARK: - Bottom Bar & Scrubber

    private func bottomBar(containerWidth: CGFloat) -> some View {
        VStack(spacing: isFullscreen ? 10 : 6) {
            // Touch-enabled Interactive Scrubber
            GeometryReader { scrubGeo in
                let width = max(scrubGeo.size.width, 1)
                let thumbX = width * progressRatio

                ZStack(alignment: .leading) {
                    // Floating Time Pill while scrubbing
                    if isScrubbing {
                        Text(TimeFormatterHelper.formatPlaybackTime(scrubTime))
                            .font(.caption2.weight(.heavy).monospacedDigit())
                            .foregroundStyle(.white)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 4)
                            .glassEffect(.regular.tint(store.accentColor.opacity(0.5)), in: Capsule())
                            .position(
                                x: min(max(36, thumbX), width - 36),
                                y: -16
                            )
                    }

                    Capsule()
                        .fill(Color.white.opacity(0.28))
                        .frame(height: isScrubbing ? 6 : 4)

                    Capsule()
                        .fill(store.accentColor)
                        .frame(width: thumbX, height: isScrubbing ? 6 : 4)

                    Circle()
                        .fill(Color.white)
                        .frame(width: isScrubbing ? 16 : 12, height: isScrubbing ? 16 : 12)
                        .shadow(color: .black.opacity(0.4), radius: 3)
                        .position(x: thumbX, y: scrubGeo.size.height / 2)
                        .animation(.spring(response: 0.25, dampingFraction: 0.75), value: isScrubbing)
                }
                .contentShape(Rectangle())
                .gesture(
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
            .frame(height: 22)

            // Time & Bottom Action Cluster
            HStack(spacing: 10) {
                HStack(spacing: 4) {
                    Text(TimeFormatterHelper.formatPlaybackTime(displayedTime))
                        .font(.caption2.weight(.semibold).monospacedDigit())
                        .foregroundStyle(.white)

                    Text("/")
                        .font(.caption2)
                        .foregroundStyle(.white.opacity(0.55))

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
                        .foregroundStyle(.white.opacity(0.88))
                    }
                    .buttonStyle(.plain)
                }

                Spacer(minLength: 8)

                GlassEffectContainer(spacing: 8) {
                    HStack(spacing: 8) {
                        // Lock Screen
                        Button {
                            HapticEngine.notification(.warning)
                            withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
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
                            .foregroundStyle(.white)
                            .padding(.horizontal, isFullscreen ? 11 : 8)
                            .padding(.vertical, 6)
                            .glassEffect(.clear.interactive(), in: Capsule())
                        }
                        .buttonStyle(.plain)

                        // Speed Picker Menu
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
                            HStack(spacing: 4) {
                                if isFullscreen {
                                    Image(systemName: "speedometer")
                                        .font(.caption2.weight(.bold))
                                }
                                Text("\(String(format: "%g", Double(controller.currentSpeed)))x")
                                    .font(.caption2.weight(.bold).monospacedDigit())
                            }
                            .foregroundStyle(.white)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .glassEffect(.clear.interactive(), in: Capsule())
                        }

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
                                    .foregroundStyle(.white)
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 6)
                                    .glassEffect(.clear.tint(store.accentColor.opacity(0.45)).interactive(), in: Capsule())
                            }
                        }

                        // Fullscreen Toggle
                        Button {
                            HapticEngine.impact(.light)
                            onToggleFullscreen()
                        } label: {
                            HStack(spacing: 4) {
                                Image(systemName: isFullscreen ? "arrow.down.right.and.arrow.up.left" : "viewfinder")
                                    .font(.system(size: isFullscreen ? 13 : 12, weight: .bold))
                                if isFullscreen {
                                    Text("Thu nhỏ")
                                        .font(.caption2.weight(.bold))
                                }
                            }
                            .foregroundStyle(.white)
                            .padding(.horizontal, isFullscreen ? 11 : 8)
                            .padding(.vertical, 6)
                            .glassEffect(.clear.interactive(), in: Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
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
            try? await Task.sleep(for: .seconds(3.8))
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
