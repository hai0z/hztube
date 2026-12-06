import SwiftUI

struct MovieDetailView: View {
    let movie: Movie
    let namespace: Namespace.ID
    let onSelectMovie: (MovieDestination) -> Void
    let onSelectTag: (TagDestination) -> Void

    @Environment(AppStore.self) private var store

    @State private var playerController = VideoPlayerController()
    @State private var detail: MovieDetail?
    @State private var isLoading = true
    @State private var activeStreamURL: String?
    @State private var savedResumeTime: Double?
    @State private var showResumeBanner = false
    @State private var isFullscreen = false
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

    private var is4K: Bool {
        activeVariant?.is4K == true || (detail?.title ?? movie.title).localizedCaseInsensitiveContains("4k")
    }

    var body: some View {
        VStack(spacing: 0) {
            // 1. Embedded 16:9 Liquid Glass Video Player
            ZStack {
                Color.black

                if activeStreamURL != nil {
                    LiquidGlassVideoPlayer(
                        controller: playerController,
                        title: detail?.title ?? movie.title,
                        code: detail?.code ?? movie.code,
                        activeVariant: activeVariant,
                        variants: detail?.video.variants ?? [],
                        onSelectVariant: { selectVariant($0) },
                        showResumeBanner: showResumeBanner,
                        savedResumeTime: savedResumeTime,
                        onRestartFromBeginning: {
                            playerController.restartFromBeginning()
                            withAnimation { showResumeBanner = false }
                        },
                        onDismissResumeBanner: {
                            withAnimation { showResumeBanner = false }
                        },
                        isFullscreen: false,
                        onToggleFullscreen: { toggleFullscreen(true) }
                    )
                } else if isLoading {
                    VStack(spacing: 12) {
                        ProgressView()
                            .tint(store.accentColor)
                            .scaleEffect(1.15)
                        Text("Đang kết nối luồng chiếu...")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.white.opacity(0.75))
                    }
                } else {
                    VStack(spacing: 10) {
                        Image(systemName: "exclamationmark.circle")
                            .font(.largeTitle)
                            .foregroundStyle(store.accentColor)
                        Text("Không thể giải mã luồng video")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.white.opacity(0.85))
                    }
                }
            }
            .aspectRatio(16 / 9, contentMode: .fit)
            .frame(maxWidth: .infinity)
            .overlay(alignment: .bottom) {
                Divider()
            }

            // 2. Scrollable Apple TV Metadata & Related Feed
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    if isLoading && detail == nil {
                        VStack(spacing: 12) {
                            ProgressView()
                                .tint(store.accentColor)
                            Text("Đang tải thông tin phim...")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 36)
                    } else if let detail {
                        // Badges + Title
                        VStack(alignment: .leading, spacing: 10) {
                            FlowLayout(horizontalSpacing: 6, verticalSpacing: 6) {
                                MetadataChip(text: "ORIGINAL", tint: store.accentColor, filled: true)

                                if let code = detail.code, !code.isEmpty {
                                    MetadataChip(text: code, tint: Color(hex: "#00B4D8"), filled: true)
                                }

                                MetadataChip(text: qualityBadgeTag)

                                if is4K {
                                    MetadataChip(text: "HDR")
                                }

                                if detail.isVietsub {
                                    MetadataChip(text: "VIETSUB", tint: AppDesign.vietsubGold, filled: true)
                                }

                                MetadataChip(text: "18+")

                                if let views = detail.views, !views.isEmpty {
                                    HStack(spacing: 4) {
                                        Image(systemName: "eye")
                                            .font(.caption2)
                                        Text(views)
                                            .font(.caption2.weight(.semibold))
                                    }
                                    .foregroundStyle(.secondary)
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 4)
                                    .background(Color(.tertiarySystemFill), in: Capsule())
                                }
                            }

                            Text(detail.title)
                                .font(.title3.weight(.bold))
                                .foregroundStyle(.primary)
                                .fixedSize(horizontal: false, vertical: true)
                        }

                        // Liquid Glass Action Row (Favorite + Native ShareLink)
                        GlassEffectContainer(spacing: 12) {
                            HStack(spacing: 12) {
                                if isFavorite {
                                    Button {
                                        withAnimation(.spring(response: 0.35, dampingFraction: 0.72)) {
                                            _ = store.toggleFavorite(activeMovie)
                                        }
                                    } label: {
                                        Label("Đã lưu", systemImage: "heart.fill")
                                            .font(.subheadline.weight(.bold))
                                            .symbolEffect(.bounce, value: isFavorite)
                                            .frame(maxWidth: .infinity)
                                            .padding(.vertical, 5)
                                    }
                                    .buttonStyle(.glassProminent)
                                    .tint(store.accentColor)
                                } else {
                                    Button {
                                        withAnimation(.spring(response: 0.35, dampingFraction: 0.72)) {
                                            _ = store.toggleFavorite(activeMovie)
                                        }
                                    } label: {
                                        Label("Yêu thích", systemImage: "heart")
                                            .font(.subheadline.weight(.semibold))
                                            .frame(maxWidth: .infinity)
                                            .padding(.vertical, 5)
                                    }
                                    .buttonStyle(.glass)
                                }

                                if let shareURL = URL(string: detail.url) {
                                    ShareLink(
                                        item: shareURL,
                                        subject: Text(detail.title),
                                        message: Text("\(detail.title) — Xem tại: \(detail.url)")
                                    ) {
                                        Label("Chia sẻ", systemImage: "square.and.arrow.up")
                                            .font(.subheadline.weight(.semibold))
                                            .frame(maxWidth: .infinity)
                                            .padding(.vertical, 5)
                                    }
                                    .buttonStyle(.glass)
                                }
                            }
                        }

                        // Native SwiftUI Menu Quality Picker
                        if !detail.video.variants.isEmpty {
                            HStack {
                                Label("Chất lượng phát", systemImage: "sparkles")
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(.primary)

                                Spacer()

                                Picker(
                                    "Chất lượng",
                                    selection: Binding(
                                        get: { activeStreamURL ?? detail.video.variants.first?.url ?? "" },
                                        set: { newURL in
                                            if let target = detail.video.variants.first(where: { $0.url == newURL }) {
                                                selectVariant(target)
                                            }
                                        }
                                    )
                                ) {
                                    ForEach(detail.video.variants) { variant in
                                        Text(variant.displayLabel).tag(variant.url)
                                    }
                                }
                                .pickerStyle(.menu)
                                .tint(store.accentColor)
                            }
                            .padding(.horizontal, 16)
                            .padding(.vertical, 10)
                            .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 16, style: .continuous)
                                    .strokeBorder(Color.primary.opacity(0.06), lineWidth: 0.75)
                            )
                        }

                        // Overview Card
                        if !detail.fullDescription.isEmpty {
                            VStack(alignment: .leading, spacing: 8) {
                                Text("TỔNG QUAN NỘI DUNG")
                                    .font(.caption2.weight(.heavy))
                                    .tracking(0.8)
                                    .foregroundStyle(.secondary)

                                Text(detail.fullDescription)
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                                    .lineSpacing(4)
                                    .lineLimit(isDescriptionExpanded ? nil : 4)

                                if detail.fullDescription.count > 160 {
                                    Button(isDescriptionExpanded ? "Thu gọn" : "Xem thêm") {
                                        withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                                            isDescriptionExpanded.toggle()
                                        }
                                    }
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(store.accentColor)
                                }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(16)
                            .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 18, style: .continuous)
                                    .strokeBorder(Color.primary.opacity(0.06), lineWidth: 0.75)
                            )
                        }

                        // Actors & Related Tags
                        if !detail.tags.isEmpty {
                            VStack(alignment: .leading, spacing: 10) {
                                Text("DIỄN VIÊN & THẺ LIÊN QUAN")
                                    .font(.caption2.weight(.heavy))
                                    .tracking(0.8)
                                    .foregroundStyle(.secondary)

                                ScrollView(.horizontal) {
                                    GlassEffectContainer(spacing: 8) {
                                        HStack(spacing: 8) {
                                            ForEach(detail.tags) { tag in
                                                Button {
                                                    HapticEngine.selection()
                                                    onSelectTag(TagDestination(name: tag.name, slug: tag.name))
                                                } label: {
                                                    HStack(spacing: 3) {
                                                        Text("#")
                                                            .font(.caption.weight(.black))
                                                            .foregroundStyle(store.accentColor)
                                                        Text(tag.name)
                                                            .font(.caption.weight(.semibold))
                                                            .foregroundStyle(.primary)
                                                    }
                                                    .padding(.horizontal, 13)
                                                    .padding(.vertical, 8)
                                                    .glassEffect(.regular.interactive(), in: Capsule())
                                                }
                                                .buttonStyle(.plain)
                                            }
                                        }
                                        .padding(.vertical, 3)
                                    }
                                }
                                .scrollIndicators(.hidden)
                            }
                        }

                        // Related Movies Grid
                        if !detail.related.isEmpty {
                            VStack(alignment: .leading, spacing: 14) {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("Đề Xuất Tương Tự")
                                        .font(.title3.weight(.bold))
                                    Text("Có thể bạn cũng thích")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }

                                LazyVGrid(columns: gridColumns, spacing: 16) {
                                    ForEach(detail.related) { relatedMovie in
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
                    }
                }
                .padding(AppDesign.horizontalPadding)
                .padding(.bottom, 40)
            }
            .scrollIndicators(.hidden)
            .scrollEdgeEffectStyle(.soft, for: .bottom)
        }
        .background(Color(.systemGroupedBackground))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .principal) {
                BrandWordmarkView(badgeText: nil, fontSize: 19)
            }
            ToolbarItem(placement: .topBarTrailing) {
                IncognitoToolbarButton(showLabel: false)
            }
        }
        .fullScreenCover(isPresented: $isFullscreen, onDismiss: {
            OrientationController.lockPortrait()
        }) {
            ZStack {
                Color.black.ignoresSafeArea()
                LiquidGlassVideoPlayer(
                    controller: playerController,
                    title: detail?.title ?? movie.title,
                    code: detail?.code ?? movie.code,
                    activeVariant: activeVariant,
                    variants: detail?.video.variants ?? [],
                    onSelectVariant: { selectVariant($0) },
                    showResumeBanner: showResumeBanner,
                    savedResumeTime: savedResumeTime,
                    onRestartFromBeginning: {
                        playerController.restartFromBeginning()
                        withAnimation { showResumeBanner = false }
                    },
                    onDismissResumeBanner: {
                        withAnimation { showResumeBanner = false }
                    },
                    isFullscreen: true,
                    onToggleFullscreen: { toggleFullscreen(false) }
                )
            }
            .statusBarHidden(true)
            .persistentSystemOverlays(.hidden)
            .onAppear {
                OrientationController.lockLandscape()
            }
        }
        .task(id: movie.url) {
            await loadDetail()
        }
        .onDisappear {
            if !isFullscreen {
                OrientationController.lockPortrait()
                playerController.pauseAndSave()
            }
        }
    }

    // MARK: - Detail Loading & Stream Handling

    private func loadDetail() async {
        isLoading = true

        // Configure progress persistence handler
        playerController.setProgressHandler { current, total in
            store.saveWatchProgress(movie: activeMovie, currentTime: current, duration: total)
        }

        do {
            let fetched = try await JavHDzService.shared.getMovieDetail(movieURL: movie.url, quality: "best")
            detail = fetched

            let movieRecord = fetched.toMovie()
            store.addToHistory(movieRecord)

            // Check saved Continue Watching resume point
            let progress = store.watchProgress(for: fetched.url) ?? store.watchProgress(for: movie.url)
            var resumePoint: Double?
            if let progress, progress.currentTime >= 3, (progress.duration <= 0 || progress.currentTime < progress.duration * 0.95) {
                resumePoint = progress.currentTime
                savedResumeTime = progress.currentTime
                withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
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
                    resumeTime: resumePoint
                )
            }
        } catch {
            // Leave activeStreamURL nil to show error state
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
            resumeTime: resumeAt
        )
    }

    private func toggleFullscreen(_ enter: Bool) {
        if enter {
            isFullscreen = true
        } else {
            OrientationController.lockPortrait()
            isFullscreen = false
        }
    }

    private func scheduleResumeBannerDismiss() {
        Task {
            try? await Task.sleep(for: .seconds(5.5))
            if !Task.isCancelled {
                withAnimation(.easeOut(duration: 0.25)) {
                    showResumeBanner = false
                }
            }
        }
    }
}

// MARK: - Metadata Chip

private struct MetadataChip: View {
    let text: String
    var tint: Color? = nil
    var filled: Bool = false

    var body: some View {
        Text(text)
            .font(.system(size: 10, weight: .heavy, design: .rounded))
            .tracking(0.5)
            .foregroundStyle(filled ? (tint ?? Color.primary) : Color.primary)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(
                filled ? (tint ?? Color.primary).opacity(0.16) : Color(.tertiarySystemFill),
                in: RoundedRectangle(cornerRadius: 7, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .strokeBorder(
                        filled ? (tint ?? Color.primary).opacity(0.45) : Color.primary.opacity(0.12),
                        lineWidth: 0.75
                    )
            )
    }
}
