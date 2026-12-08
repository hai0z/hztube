import SwiftUI

struct MovieDetailView: View {
    let movie: Movie
    let namespace: Namespace.ID
    let onSelectMovie: (MovieDestination) -> Void
    let onSelectTag: (TagDestination) -> Void

    @Environment(AppStore.self) private var store
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.scenePhase) private var scenePhase

    @State private var playerController = VideoPlayerController()
    @State private var detail: MovieDetail?
    @State private var isLoading = true
    @State private var activeStreamURL: String?
    @State private var savedResumeTime: Double?
    @State private var showResumeBanner = false
    @State private var isDescriptionExpanded = false

    private let gridColumns = [
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12)
    ]

    private var activeMovie: Movie {
        detail?.toMovie() ?? movie
    }

    private var isFavorite: Bool {
        store.isFavorite(activeMovie.url)
    }

    private var activeVariant: VideoVariant? {
        guard let variants = detail?.video.variants, !variants.isEmpty else { return nil }
        return variants.first(where: { $0.url == activeStreamURL }) ?? variants.first
    }

    private var qualityBadgeTag: String {
        if let v = activeVariant {
            return v.shortTag
        }
        let upper = (detail?.title ?? movie.title).uppercased()
        if upper.contains("4K") || upper.contains("2160") { return "4K" }
        if upper.contains("1080") || upper.contains("FHD") { return "1080P" }
        if upper.contains("720") { return "720P" }
        return "HD"
    }

    private var metadataLine: String {
        var parts: [String] = []
        if let code = detail?.code ?? movie.code, !code.isEmpty {
            parts.append(code.uppercased())
        }
        parts.append(qualityBadgeTag)
        if detail?.isVietsub ?? movie.isVietsub {
            parts.append("Vietsub")
        }
        if let views = detail?.views ?? movie.view, !views.isEmpty {
            parts.append("\(views) lượt xem")
        }
        return parts.joined(separator: " · ")
    }

    private var nextRelatedMovie: Movie? {
        detail?.related.first
    }

    var body: some View {
        VStack(spacing: 0) {
            // 1. Pinned 16:9 Native AVPlayerViewController
            nativePlayerSection

            // 2. Clean Below-Player Status Strip (Resume or End-of-Video)
            if playerController.hasEnded {
                playbackEndedStrip
                    .transition(.move(edge: .top).combined(with: .opacity))
            } else if showResumeBanner, let savedResumeTime {
                resumeStrip(time: savedResumeTime)
                    .transition(.move(edge: .top).combined(with: .opacity))
            }

            // 3. Clean Restrained Native iOS Detail Area
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    VStack(alignment: .leading, spacing: 5) {
                        Text(detail?.title ?? movie.title)
                            .font(.headline.weight(.semibold))
                            .foregroundStyle(.primary)
                            .fixedSize(horizontal: false, vertical: true)

                        Text(metadataLine)
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                    .padding(.horizontal, AppDesign.horizontalPadding)

                    actionBarStrip

                    if isLoading && detail == nil {
                        loadingDetailSkeleton
                    } else if let detail {
                        loadedDetailSections(detail)
                    }
                }
                .padding(.top, 14)
                .padding(.bottom, 32)
            }
            .scrollIndicators(.hidden)
            .scrollEdgeEffectStyle(.soft, for: .bottom)
        }
        .background(CinemaAmbientBackground(theme: store.theme))
        .navigationTitle(detail?.code ?? movie.code ?? "")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                IncognitoToolbarButton()
            }
        }
        .animation(.snappy, value: showResumeBanner)
        .animation(.snappy, value: playerController.hasEnded)
        .task(id: movie.url) {
            await loadDetail()
        }
        .onAppear {
            if !playerController.isInFullscreen {
                OrientationController.lockPortrait()
            }
        }
        .onChange(of: scenePhase) { _, newPhase in
            if newPhase == .background && !playerController.isPiPActive {
                playerController.saveProgressNow()
            }
        }
        .onDisappear {
            if !playerController.isInFullscreen && !playerController.isPiPActive {
                OrientationController.lockPortrait()
                playerController.pauseAndSave(deactivateSession: true)
            }
        }
    }

    // MARK: - Pinned 16:9 Native Player Stage

    private var nativePlayerSection: some View {
        ZStack {
            Color.black

            if activeStreamURL != nil {
                NativeAppleTVPlayerView(
                    controller: playerController,
                    isIncognito: store.isIncognito
                )
            } else {
                CachedAsyncImage(urlString: movie.thumbnail, contentMode: .fill, maxPixelSize: 960)
                    .opacity(0.40)
                    .clipped()
                    .allowsHitTesting(false)
            }

            if isLoading && activeStreamURL == nil {
                ProgressView()
                    .tint(Color.white)
                    .allowsHitTesting(false)
            }

            if (!isLoading && activeStreamURL == nil) || playerController.hasFailed {
                VStack(spacing: 10) {
                    Image(systemName: "exclamationmark.circle")
                        .font(.title2)
                        .foregroundStyle(Color.white.opacity(0.85))
                    Text(activeStreamURL == nil ? "Không thể giải mã luồng video" : "Không thể phát luồng video này")
                        .font(.subheadline)
                        .foregroundStyle(Color.white.opacity(0.9))
                    Button("Thử lại") {
                        if activeStreamURL == nil {
                            Task { await loadDetail() }
                        } else {
                            playerController.retryLoad()
                        }
                    }
                    .buttonStyle(.borderedProminent)
                    .buttonBorderShape(.capsule)
                    .controlSize(.small)
                    .tint(store.accentColor)
                }
                .padding(18)
                .background(Color.black.opacity(0.76), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            }
        }
        .aspectRatio(16 / 9, contentMode: .fit)
        .frame(maxWidth: .infinity)
        .clipped()
        .overlay(alignment: .bottom) {
            if colorScheme == .light {
                Divider()
            }
        }
    }

    // MARK: - Below-Player Status Strips

    private func resumeStrip(time: Double) -> some View {
        HStack(spacing: 10) {
            Text("Đang phát từ \(TimeFormatterHelper.formatPlaybackTime(time))")
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)

            Spacer(minLength: 4)

            Button("Xem từ đầu") {
                playerController.restartFromBeginning()
                withAnimation(.snappy) {
                    showResumeBanner = false
                }
            }
            .font(.caption.weight(.semibold))
            .foregroundStyle(store.accentColor)
            .buttonStyle(.plain)

            Button {
                withAnimation(.snappy) {
                    showResumeBanner = false
                }
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 10.5, weight: .semibold))
                    .foregroundStyle(.tertiary)
                    .frame(width: 24, height: 24)
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, AppDesign.horizontalPadding)
        .padding(.vertical, 8)
        .background(Color(uiColor: .secondarySystemBackground))
        .overlay(alignment: .bottom) {
            Divider()
        }
    }

    private var playbackEndedStrip: some View {
        HStack(spacing: 10) {
            Text("Đã phát xong")
                .font(.caption.weight(.medium))
                .foregroundStyle(.secondary)

            Spacer(minLength: 4)

            Button("Phát lại") {
                playerController.restartFromBeginning()
            }
            .buttonStyle(.bordered)
            .buttonBorderShape(.capsule)
            .controlSize(.mini)

            if let nextMovie = nextRelatedMovie {
                Button("Phát tiếp") {
                    HapticEngine.selection()
                    let tid = "detail-\(movie.url)-next-\(nextMovie.url)"
                    onSelectMovie(MovieDestination(movie: nextMovie, transitionID: tid))
                }
                .buttonStyle(.borderedProminent)
                .buttonBorderShape(.capsule)
                .controlSize(.mini)
                .tint(store.accentColor)
            }
        }
        .padding(.horizontal, AppDesign.horizontalPadding)
        .padding(.vertical, 8)
        .background(Color(uiColor: .secondarySystemBackground))
        .overlay(alignment: .bottom) {
            Divider()
        }
    }

    // MARK: - Clean Native Capsule Action Bar

    private var actionBarStrip: some View {
        let variants = detail?.video.variants ?? []
        let shareURL = URL(string: detail?.url ?? movie.url)

        return ScrollView(.horizontal) {
            HStack(spacing: 8) {
                Button {
                    playerController.toggleMute()
                } label: {
                    Label(
                        playerController.isMuted ? "Bật tiếng" : "Tắt tiếng",
                        systemImage: playerController.isMuted ? "speaker.slash.fill" : "speaker.wave.2.fill"
                    )
                    .font(.subheadline.weight(.medium))
                }
                .buttonStyle(.bordered)
                .buttonBorderShape(.capsule)
                .controlSize(.small)
                .tint(playerController.isMuted ? store.accentColor : Color.primary)

                if variants.count > 1 {
                    Menu {
                        ForEach(variants) { variant in
                            Button {
                                selectVariant(variant)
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
                        Label(activeVariant?.shortTag ?? qualityBadgeTag, systemImage: "slider.horizontal.3")
                            .font(.subheadline.weight(.medium))
                    }
                    .buttonStyle(.bordered)
                    .buttonBorderShape(.capsule)
                    .controlSize(.small)
                }

                Button {
                    withAnimation(.snappy) {
                        _ = store.toggleFavorite(activeMovie)
                    }
                } label: {
                    Label(isFavorite ? "Đã lưu" : "Lưu", systemImage: isFavorite ? "bookmark.fill" : "bookmark")
                        .font(.subheadline.weight(.medium))
                }
                .buttonStyle(.bordered)
                .buttonBorderShape(.capsule)
                .controlSize(.small)
                .tint(isFavorite ? store.accentColor : Color.primary)

                if activeStreamURL != nil {
                    Button {
                        playerController.restartFromBeginning()
                        withAnimation(.snappy) {
                            showResumeBanner = false
                        }
                    } label: {
                        Label("Từ đầu", systemImage: "arrow.counterclockwise")
                            .font(.subheadline.weight(.medium))
                    }
                    .buttonStyle(.bordered)
                    .buttonBorderShape(.capsule)
                    .controlSize(.small)
                }

                if let shareURL {
                    ShareLink(
                        item: shareURL,
                        subject: Text(detail?.title ?? movie.title),
                        message: Text("\(detail?.title ?? movie.title) — \(shareURL.absoluteString)")
                    ) {
                        Label("Chia sẻ", systemImage: "square.and.arrow.up")
                            .font(.subheadline.weight(.medium))
                    }
                    .buttonStyle(.bordered)
                    .buttonBorderShape(.capsule)
                    .controlSize(.small)
                }
            }
        }
        .contentMargins(.horizontal, AppDesign.horizontalPadding, for: .scrollContent)
        .scrollIndicators(.hidden)
    }

    // MARK: - Detail Sections

    private var loadingDetailSkeleton: some View {
        VStack(alignment: .leading, spacing: 18) {
            Divider()
                .padding(.horizontal, AppDesign.horizontalPadding)

            VStack(alignment: .leading, spacing: 8) {
                RoundedRectangle(cornerRadius: 4)
                    .fill(Color(uiColor: .tertiarySystemFill))
                    .frame(height: 11)
                RoundedRectangle(cornerRadius: 4)
                    .fill(Color(uiColor: .quaternarySystemFill))
                    .frame(width: 220, height: 11)
            }
            .padding(.horizontal, AppDesign.horizontalPadding)
            .redacted(reason: .placeholder)

            MovieGridSkeletonView(count: 4)
        }
    }

    @ViewBuilder
    private func loadedDetailSections(_ detail: MovieDetail) -> some View {
        if !detail.fullDescription.isEmpty {
            Divider()
                .padding(.horizontal, AppDesign.horizontalPadding)
            synopsisSection(detail)
                .padding(.horizontal, AppDesign.horizontalPadding)
        }

        if !detail.tags.isEmpty {
            Divider()
                .padding(.horizontal, AppDesign.horizontalPadding)
            tagsSection(detail.tags)
        }

        if !detail.related.isEmpty {
            Divider()
                .padding(.horizontal, AppDesign.horizontalPadding)
            relatedSection(detail.related)
                .padding(.horizontal, AppDesign.horizontalPadding)
        }
    }

    private func synopsisSection(_ detail: MovieDetail) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Giới thiệu")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.primary)

            Text(detail.fullDescription)
                .font(.footnote)
                .foregroundStyle(.secondary)
                .lineSpacing(3)
                .lineLimit(isDescriptionExpanded ? nil : 3)

            if detail.fullDescription.count > 140 {
                Button(isDescriptionExpanded ? "Thu gọn" : "Xem thêm") {
                    withAnimation(.snappy) {
                        isDescriptionExpanded.toggle()
                    }
                }
                .font(.footnote.weight(.medium))
                .foregroundStyle(store.accentColor)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func tagsSection(_ tags: [NamedLink]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Diễn viên & Thẻ")
                .font(.subheadline.weight(.semibold))
                .padding(.horizontal, AppDesign.horizontalPadding)

            ScrollView(.horizontal) {
                HStack(spacing: 8) {
                    ForEach(tags) { tag in
                        Button {
                            HapticEngine.selection()
                            onSelectTag(TagDestination(name: tag.name, slug: tag.name))
                        } label: {
                            Text(tag.name)
                                .font(.footnote.weight(.medium))
                                .foregroundStyle(.primary)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 6)
                                .background(Color(uiColor: .secondarySystemFill), in: Capsule())
                                .contentShape(Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .contentMargins(.horizontal, AppDesign.horizontalPadding, for: .scrollContent)
            .scrollIndicators(.hidden)
        }
    }

    private func relatedSection(_ related: [Movie]) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Liên quan")
                .font(.headline.weight(.semibold))

            LazyVGrid(columns: gridColumns, spacing: 18) {
                ForEach(related) { relatedMovie in
                    let tid = "detail-\(movie.url)-related-\(relatedMovie.url)"
                    MovieCardView(
                        movie: relatedMovie,
                        transitionID: tid,
                        namespace: namespace,
                        onOpen: onSelectMovie
                    )
                }
            }
        }
    }

    // MARK: - Detail Loading & Stream Handling

    private func loadDetail() async {
        isLoading = true

        playerController.setProgressHandler { current, total in
            store.saveWatchProgress(movie: activeMovie, currentTime: current, duration: total)
        }

        do {
            let fetched = try await JavHDzService.shared.getMovieDetail(movieURL: movie.url, quality: "best")
            detail = fetched

            let movieRecord = fetched.toMovie()
            store.addToHistory(movieRecord)

            let progress = store.watchProgress(for: fetched.url) ?? store.watchProgress(for: movie.url)
            var resumePoint: Double?
            if let progress, progress.currentTime >= 3, (progress.duration <= 0 || progress.currentTime < progress.duration * 0.95) {
                resumePoint = progress.currentTime
                savedResumeTime = progress.currentTime
                withAnimation(.snappy) {
                    showResumeBanner = true
                }
                scheduleResumeBannerDismiss()
            }

            if let stream = fetched.video.playlist ?? fetched.video.master {
                activeStreamURL = stream
                let origin = store.currentBaseURL
                playerController.loadStream(
                    urlString: stream,
                    referer: origin,
                    origin: origin,
                    title: fetched.title,
                    subtitle: fetched.code,
                    resumeTime: resumePoint,
                    preserveMuteState: false,
                    isIncognito: store.isIncognito
                )
            }
        } catch {
            // Leave activeStreamURL nil to show retry overlay
        }

        isLoading = false
    }

    private func selectVariant(_ variant: VideoVariant) {
        guard activeStreamURL != variant.url else { return }
        HapticEngine.selection()
        let resumeAt = playerController.currentTime >= 3 ? playerController.currentTime : nil
        activeStreamURL = variant.url
        let origin = store.currentBaseURL
        playerController.loadStream(
            urlString: variant.url,
            referer: origin,
            origin: origin,
            title: detail?.title ?? movie.title,
            subtitle: detail?.code ?? movie.code,
            resumeTime: resumeAt,
            preserveMuteState: true,
            isIncognito: store.isIncognito
        )
        store.showToast("Đã chuyển sang \(variant.displayLabel)", icon: "checkmark.circle.fill", tone: .accent)
    }

    private func scheduleResumeBannerDismiss() {
        Task {
            try? await Task.sleep(for: .seconds(6.5))
            if !Task.isCancelled {
                withAnimation(.easeOut(duration: 0.25)) {
                    showResumeBanner = false
                }
            }
        }
    }
}
