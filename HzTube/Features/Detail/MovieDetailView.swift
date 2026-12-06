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
        GridItem(.flexible(), spacing: 14),
        GridItem(.flexible(), spacing: 14)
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

    private var is4K: Bool {
        activeVariant?.is4K == true || (detail?.title ?? movie.title).localizedCaseInsensitiveContains("4k")
    }

    private var nextRelatedMovie: Movie? {
        detail?.related.first
    }

    var body: some View {
        VStack(spacing: 0) {
            // 1. Pinned Edge-to-Edge 16:9 Native Apple AVPlayerViewController
            nativePlayerSection

            // 2. Non-intrusive Status Bar directly below Player (Resume or End-of-Video Up Next)
            if playerController.hasEnded {
                playbackEndedStrip
                    .transition(.move(edge: .top).combined(with: .opacity))
            } else if showResumeBanner, let savedResumeTime {
                resumeStrip(time: savedResumeTime)
                    .transition(.move(edge: .top).combined(with: .opacity))
            }

            // 3. Scrollable Apple Editorial Detail Area (Title renders instantly — zero blank flash)
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    // Instant Header (available immediately from `movie`)
                    VStack(alignment: .leading, spacing: 9) {
                        Text(detail?.title ?? movie.title)
                            .font(.title3.weight(.bold))
                            .foregroundStyle(.primary)
                            .fixedSize(horizontal: false, vertical: true)

                        appleTechBadgesRow
                    }
                    .padding(.horizontal, AppDesign.horizontalPadding)

                    // Single-row Horizontal Liquid Glass Action Bar (zero truncation on any iPhone)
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

    // MARK: - Pinned 16:9 Native Apple Player Stage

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
                    .opacity(0.45)
                    .clipped()
                    .allowsHitTesting(false)
            }

            // Loading indicator while fetching manifest / stream URL
            if isLoading && activeStreamURL == nil {
                VStack(spacing: 10) {
                    ProgressView()
                        .tint(Color.white)
                    Text("Đang kết nối luồng video…")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(Color.white.opacity(0.86))
                }
                .allowsHitTesting(false)
            }

            // Clean Error State with One-Tap Retry
            if (!isLoading && activeStreamURL == nil) || playerController.hasFailed {
                VStack(spacing: 10) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(.title2)
                        .foregroundStyle(store.accentColor)
                    Text(activeStreamURL == nil ? "Không thể giải mã luồng video" : "Không thể phát luồng video này")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Color.white)
                    Button {
                        if activeStreamURL == nil {
                            Task { await loadDetail() }
                        } else {
                            playerController.retryLoad()
                        }
                    } label: {
                        Label("Thử lại", systemImage: "arrow.clockwise")
                            .font(.caption.weight(.bold))
                    }
                    .buttonStyle(.borderedProminent)
                    .buttonBorderShape(.capsule)
                    .controlSize(.small)
                    .tint(store.accentColor)
                }
                .padding(18)
                .background(Color.black.opacity(0.78), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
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

    // MARK: - Non-Intrusive Below-Player Status Strips

    private func resumeStrip(time: Double) -> some View {
        HStack(spacing: 10) {
            Image(systemName: "clock.arrow.trianglehead.counterclockwise.rotate.90")
                .font(.caption.weight(.semibold))
                .foregroundStyle(store.accentColor)

            Text("Đang phát tiếp từ \(TimeFormatterHelper.formatPlaybackTime(time))")
                .font(.caption.weight(.medium))
                .foregroundStyle(.primary)
                .lineLimit(1)

            Spacer(minLength: 4)

            Button {
                playerController.restartFromBeginning()
                withAnimation(.snappy) {
                    showResumeBanner = false
                }
            } label: {
                Text("Xem từ đầu")
                    .font(.caption2.weight(.semibold))
            }
            .buttonStyle(.bordered)
            .buttonBorderShape(.capsule)
            .controlSize(.mini)
            .tint(store.accentColor)

            Button {
                withAnimation(.snappy) {
                    showResumeBanner = false
                }
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.secondary)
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
            Image(systemName: "checkmark.circle.fill")
                .font(.caption.weight(.semibold))
                .foregroundStyle(AppDesign.successGreen)

            Text("Đã phát xong")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.primary)

            Spacer(minLength: 4)

            Button {
                playerController.restartFromBeginning()
            } label: {
                Label("Phát lại", systemImage: "arrow.counterclockwise")
                    .font(.caption2.weight(.semibold))
            }
            .buttonStyle(.bordered)
            .buttonBorderShape(.capsule)
            .controlSize(.mini)

            if let nextMovie = nextRelatedMovie {
                Button {
                    HapticEngine.selection()
                    let tid = "detail-\(movie.url)-next-\(nextMovie.url)"
                    onSelectMovie(MovieDestination(movie: nextMovie, transitionID: tid))
                } label: {
                    Label("Phát tiếp", systemImage: "forward.end.fill")
                        .font(.caption2.weight(.semibold))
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

    // MARK: - Technical Badges & Horizontal Liquid Glass Action Strip

    private var appleTechBadgesRow: some View {
        let codeText = detail?.code ?? movie.code
        let vietsub = detail?.isVietsub ?? movie.isVietsub
        let viewsText = detail?.views ?? movie.view

        return HStack(spacing: 6) {
            if let codeText, !codeText.isEmpty {
                Text(codeText)
                    .font(.caption2.weight(.bold).monospacedDigit())
                    .foregroundStyle(store.accentColor)
            }

            appleMiniTag(qualityBadgeTag)

            if is4K {
                appleMiniTag("HDR")
            }

            if vietsub {
                appleMiniTag("VIETSUB")
            }

            appleMiniTag("18+")

            if let viewsText, !viewsText.isEmpty {
                Text("· \(viewsText)")
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Spacer(minLength: 0)
        }
    }

    private func appleMiniTag(_ label: String) -> some View {
        Text(label)
            .font(.system(size: 9.5, weight: .bold))
            .foregroundStyle(.secondary)
            .padding(.horizontal, 5)
            .padding(.vertical, 2)
            .overlay(
                RoundedRectangle(cornerRadius: 4, style: .continuous)
                    .stroke(Color.secondary.opacity(0.45), lineWidth: 0.75)
            )
    }

    private var actionBarStrip: some View {
        let variants = detail?.video.variants ?? []
        let shareURL = URL(string: detail?.url ?? movie.url)

        return ScrollView(.horizontal) {
            GlassEffectContainer(spacing: 8) {
                HStack(spacing: 8) {
                    // 1. Instant 1-Tap Sound Toggle (Synced 2-way with AVPlayerViewController's Auto-Mute)
                    if playerController.isMuted {
                        Button {
                            playerController.toggleMute()
                        } label: {
                            Label("Bật tiếng", systemImage: "speaker.slash.fill")
                                .font(.subheadline.weight(.semibold))
                                .padding(.vertical, 2)
                        }
                        .buttonStyle(.glassProminent)
                        .buttonBorderShape(.capsule)
                        .tint(store.accentColor)
                    } else {
                        Button {
                            playerController.toggleMute()
                        } label: {
                            Label("Tắt tiếng", systemImage: "speaker.wave.2.fill")
                                .font(.subheadline.weight(.medium))
                                .padding(.vertical, 2)
                        }
                        .buttonStyle(.glass)
                        .buttonBorderShape(.capsule)
                    }

                    // 2. Quality Switcher Menu (Preserves mute & playback speed seamlessly)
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
                            Label(activeVariant?.shortTag ?? qualityBadgeTag, systemImage: "sparkles.tv")
                                .font(.subheadline.weight(.medium))
                                .padding(.vertical, 2)
                        }
                        .buttonStyle(.glass)
                        .buttonBorderShape(.capsule)
                    }

                    // 3. Watchlist / Favorite Toggle
                    Button {
                        withAnimation(.snappy) {
                            _ = store.toggleFavorite(activeMovie)
                        }
                    } label: {
                        Label(isFavorite ? "Đã lưu" : "Danh sách", systemImage: isFavorite ? "checkmark" : "plus")
                            .font(.subheadline.weight(.medium))
                            .symbolEffect(.bounce, value: isFavorite)
                            .padding(.vertical, 2)
                    }
                    .buttonStyle(.glass)
                    .buttonBorderShape(.capsule)
                    .tint(isFavorite ? store.accentColor : nil)

                    // 4. Restart from Beginning
                    if activeStreamURL != nil {
                        Button {
                            playerController.restartFromBeginning()
                            withAnimation(.snappy) {
                                showResumeBanner = false
                            }
                        } label: {
                            Label("Từ đầu", systemImage: "arrow.counterclockwise")
                                .font(.subheadline.weight(.medium))
                                .padding(.vertical, 2)
                        }
                        .buttonStyle(.glass)
                        .buttonBorderShape(.capsule)
                    }

                    // 5. Native Share Sheet
                    if let shareURL {
                        ShareLink(
                            item: shareURL,
                            subject: Text(detail?.title ?? movie.title),
                            message: Text("\(detail?.title ?? movie.title) — \(shareURL.absoluteString)")
                        ) {
                            Label("Chia sẻ", systemImage: "square.and.arrow.up")
                                .font(.subheadline.weight(.medium))
                                .padding(.vertical, 2)
                        }
                        .buttonStyle(.glass)
                        .buttonBorderShape(.capsule)
                    }
                }
            }
        }
        .contentMargins(.horizontal, AppDesign.horizontalPadding, for: .scrollContent)
        .scrollIndicators(.hidden)
    }

    // MARK: - Loading Skeleton & Loaded Sections

    private var loadingDetailSkeleton: some View {
        VStack(alignment: .leading, spacing: 18) {
            Divider()
                .padding(.horizontal, AppDesign.horizontalPadding)

            VStack(alignment: .leading, spacing: 8) {
                RoundedRectangle(cornerRadius: 4)
                    .fill(Color(uiColor: .tertiarySystemFill))
                    .frame(height: 12)
                RoundedRectangle(cornerRadius: 4)
                    .fill(Color(uiColor: .quaternarySystemFill))
                    .frame(width: 240, height: 12)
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
        VStack(alignment: .leading, spacing: 8) {
            Text("Giới thiệu")
                .font(.headline)
                .foregroundStyle(.primary)

            Text(detail.fullDescription)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .lineSpacing(3.5)
                .lineLimit(isDescriptionExpanded ? nil : 4)

            if detail.fullDescription.count > 160 {
                Button(isDescriptionExpanded ? "Thu gọn" : "Thêm") {
                    withAnimation(.snappy) {
                        isDescriptionExpanded.toggle()
                    }
                }
                .font(.subheadline.weight(.medium))
                .foregroundStyle(store.accentColor)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func tagsSection(_ tags: [NamedLink]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Diễn viên & Thẻ")
                .font(.headline)
                .padding(.horizontal, AppDesign.horizontalPadding)

            ScrollView(.horizontal) {
                HStack(spacing: 9) {
                    ForEach(tags) { tag in
                        let initial = String(tag.name.prefix(1)).uppercased()
                        Button {
                            HapticEngine.selection()
                            onSelectTag(TagDestination(name: tag.name, slug: tag.name))
                        } label: {
                            HStack(spacing: 8) {
                                Text(initial)
                                    .font(.caption2.weight(.heavy))
                                    .foregroundStyle(Color.white)
                                    .frame(width: 24, height: 24)
                                    .background(store.accentColor.gradient, in: Circle())

                                Text(tag.name)
                                    .font(.subheadline.weight(.medium))
                                    .foregroundStyle(.primary)

                                Image(systemName: "chevron.right")
                                    .font(.system(size: 10, weight: .bold))
                                    .foregroundStyle(.tertiary)
                            }
                            .padding(.leading, 5)
                            .padding(.trailing, 11)
                            .padding(.vertical, 5)
                            .background(Color(uiColor: .secondarySystemBackground), in: Capsule())
                            .overlay(
                                Capsule()
                                    .stroke(
                                        colorScheme == .dark ? Color.white.opacity(0.09) : Color.black.opacity(0.06),
                                        lineWidth: 0.5
                                    )
                            )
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
                .font(.title3.weight(.bold))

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
        store.showToast("Đã chuyển sang \(variant.displayLabel)", icon: "sparkles.tv", tone: .accent)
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
