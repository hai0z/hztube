import SwiftUI

struct MovieDetailView: View {
    let movie: Movie
    let namespace: Namespace.ID
    let onSelectMovie: (MovieDestination) -> Void
    let onSelectTag: (TagDestination) -> Void

    @Environment(AppStore.self) private var store
    @Environment(\.colorScheme) private var colorScheme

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

    var body: some View {
        VStack(spacing: 0) {
            // 1. Native Apple TV AVPlayerViewController (16:9 Edge-to-Edge)
            nativePlayerSection

            // 2. Non-intrusive Apple TV Resume Strip (never blocks player controls)
            if showResumeBanner, let savedResumeTime {
                resumeStrip(time: savedResumeTime)
                    .transition(.move(edge: .top).combined(with: .opacity))
            }

            // 3. Apple TV Editorial Detail Scroll Content
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    if isLoading && detail == nil {
                        HStack(spacing: 10) {
                            ProgressView()
                            Text("Đang tải thông tin phim…")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 36)
                    } else if let detail {
                        detailBodyContent(detail)
                    }
                }
                .padding(.horizontal, AppDesign.horizontalPadding)
                .padding(.top, 16)
                .padding(.bottom, 36)
            }
            .scrollIndicators(.hidden)
            .scrollEdgeEffectStyle(.soft, for: .bottom)
        }
        .background(CinemaAmbientBackground(theme: store.theme))
        .navigationTitle(detail?.code ?? movie.code ?? "")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                IncognitoToolbarButton()
            }
        }
        .task(id: movie.url) {
            await loadDetail()
        }
        .onDisappear {
            if !playerController.isInFullscreen && !playerController.isPiPActive {
                OrientationController.lockPortrait()
                playerController.pauseAndSave()
            }
        }
    }

    // MARK: - Native Apple TV Player Stage

    private var nativePlayerSection: some View {
        ZStack {
            Color.black

            // Keep AVPlayerViewController mounted continuously (zero flicker on quality switch or fullscreen return)
            if activeStreamURL != nil {
                NativeAppleTVPlayerView(controller: playerController)
            } else {
                // Poster backdrop while resolving HLS stream
                CachedAsyncImage(urlString: movie.thumbnail, contentMode: .fill, maxPixelSize: 960)
                    .opacity(0.45)
                    .clipped()
                    .allowsHitTesting(false)
            }

            // Loading indicator while fetching detail / resolving manifest
            if isLoading && activeStreamURL == nil {
                VStack(spacing: 10) {
                    ProgressView()
                        .tint(Color.white)
                    Text("Đang kết nối luồng video…")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(Color.white.opacity(0.85))
                }
                .allowsHitTesting(false)
            }

            // Error state with one-tap Retry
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
                .background(Color.black.opacity(0.76), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            }
        }
        .aspectRatio(16 / 9, contentMode: .fit)
        .frame(maxWidth: .infinity)
        .clipped()
    }

    // MARK: - Compact Apple TV Resume Strip (Below Player)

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
        .background(Color(uiColor: .secondarySystemGroupedBackground))
        .overlay(alignment: .bottom) {
            Divider()
        }
    }

    // MARK: - Apple TV Editorial Content Sections

    @ViewBuilder
    private func detailBodyContent(_ detail: MovieDetail) -> some View {
        // Title + Apple TV Monochrome Technical Badges
        VStack(alignment: .leading, spacing: 10) {
            Text(detail.title)
                .font(.title3.weight(.bold))
                .foregroundStyle(.primary)
                .fixedSize(horizontal: false, vertical: true)

            appleTVTechBadgesRow(detail)
        }

        // Apple TV Action Bar (Quality + Watchlist + Share)
        actionButtonsRow(detail)

        // Synopsis
        if !detail.fullDescription.isEmpty {
            synopsisSection(detail)
        }

        // Cast & Tags
        if !detail.tags.isEmpty {
            tagsSection(detail.tags)
        }

        // Related Titles (Apple TV "Related" Shelf)
        if !detail.related.isEmpty {
            relatedSection(detail.related)
        }
    }

    private func appleTVTechBadgesRow(_ detail: MovieDetail) -> some View {
        HStack(spacing: 6) {
            if let code = detail.code ?? movie.code, !code.isEmpty {
                Text(code)
                    .font(.caption2.weight(.bold).monospacedDigit())
                    .foregroundStyle(store.accentColor)
            }

            appleTVMiniTag(qualityBadgeTag)

            if is4K {
                appleTVMiniTag("HDR")
            }

            if detail.isVietsub {
                appleTVMiniTag("VIETSUB")
            }

            appleTVMiniTag("18+")

            if let views = detail.views, !views.isEmpty {
                Text("· \(views)")
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Spacer(minLength: 0)
        }
    }

    private func appleTVMiniTag(_ label: String) -> some View {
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

    private func actionButtonsRow(_ detail: MovieDetail) -> some View {
        let variants = detail.video.variants

        return GlassEffectContainer(spacing: 10) {
            HStack(spacing: 10) {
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
                            .font(.subheadline.weight(.semibold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 4)
                    }
                    .buttonStyle(.glassProminent)
                    .buttonBorderShape(.capsule)
                    .tint(store.accentColor)
                } else {
                    Button {
                        playerController.restartFromBeginning()
                    } label: {
                        Label("Từ đầu", systemImage: "arrow.counterclockwise")
                            .font(.subheadline.weight(.semibold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 4)
                    }
                    .buttonStyle(.glassProminent)
                    .buttonBorderShape(.capsule)
                    .tint(store.accentColor)
                }

                Button {
                    withAnimation(.snappy) {
                        _ = store.toggleFavorite(activeMovie)
                    }
                } label: {
                    Label(isFavorite ? "Đã lưu" : "Danh sách", systemImage: isFavorite ? "checkmark" : "plus")
                        .font(.subheadline.weight(.medium))
                        .symbolEffect(.bounce, value: isFavorite)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 4)
                }
                .buttonStyle(.glass)
                .buttonBorderShape(.capsule)
                .tint(isFavorite ? store.accentColor : nil)

                if let shareURL = URL(string: detail.url) {
                    ShareLink(
                        item: shareURL,
                        subject: Text(detail.title),
                        message: Text("\(detail.title) — \(detail.url)")
                    ) {
                        Image(systemName: "square.and.arrow.up")
                            .font(.subheadline.weight(.semibold))
                            .frame(width: 30, height: 26)
                    }
                    .buttonStyle(.glass)
                    .buttonBorderShape(.circle)
                }
            }
        }
    }

    private func synopsisSection(_ detail: MovieDetail) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Giới thiệu")
                .font(.headline)
                .foregroundStyle(.primary)

            VStack(alignment: .leading, spacing: 8) {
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
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(store.accentColor)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(14)
            .background(Color(uiColor: .secondarySystemGroupedBackground))
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(
                        colorScheme == .dark ? Color.white.opacity(0.08) : Color.black.opacity(0.06),
                        lineWidth: 0.5
                    )
            )
        }
    }

    private func tagsSection(_ tags: [NamedLink]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Diễn viên & Thẻ")
                .font(.headline)

            ScrollView(.horizontal) {
                HStack(spacing: 8) {
                    ForEach(tags) { tag in
                        Button {
                            HapticEngine.selection()
                            onSelectTag(TagDestination(name: tag.name, slug: tag.name))
                        } label: {
                            HStack(spacing: 3) {
                                Text("#")
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(store.accentColor)
                                Text(tag.name)
                                    .font(.subheadline.weight(.medium))
                                    .foregroundStyle(.primary)
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .background(Color(uiColor: .secondarySystemGroupedBackground), in: Capsule())
                            .overlay(
                                Capsule()
                                    .stroke(
                                        colorScheme == .dark ? Color.white.opacity(0.08) : Color.black.opacity(0.06),
                                        lineWidth: 0.5
                                    )
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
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
                    resumeTime: resumePoint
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
            resumeTime: resumeAt
        )
        store.showToast("Đã chuyển sang \(variant.displayLabel)", icon: "sparkles.tv", tone: .accent)
    }

    private func scheduleResumeBannerDismiss() {
        Task {
            try? await Task.sleep(for: .seconds(6.0))
            if !Task.isCancelled {
                withAnimation(.easeOut(duration: 0.25)) {
                    showResumeBanner = false
                }
            }
        }
    }
}
