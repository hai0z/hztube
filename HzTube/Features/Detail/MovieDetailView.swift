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

    private var metadataSummaryLine: String {
        var parts: [String] = []
        if let code = detail?.code ?? movie.code, !code.isEmpty {
            parts.append(code)
        }
        parts.append(qualityBadgeTag)
        if is4K { parts.append("HDR") }
        if detail?.isVietsub ?? movie.isVietsub { parts.append("Vietsub") }
        parts.append("18+")
        if let views = detail?.views, !views.isEmpty {
            parts.append("\(views) lượt xem")
        }
        return parts.joined(separator: " · ")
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
                    VStack(spacing: 10) {
                        ProgressView()
                            .tint(Color.white)
                        Text("Đang kết nối luồng video…")
                            .font(.caption.weight(.medium))
                            .foregroundStyle(Color.white.opacity(0.75))
                    }
                } else {
                    VStack(spacing: 8) {
                        Image(systemName: "exclamationmark.circle")
                            .font(.title)
                            .foregroundStyle(store.accentColor)
                        Text("Không thể giải mã luồng video")
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(Color.white.opacity(0.85))
                    }
                }
            }
            .aspectRatio(16 / 9, contentMode: .fit)
            .frame(maxWidth: .infinity)

            // 2. Clean Apple TV Scrollable Metadata & Related Feed
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    if isLoading && detail == nil {
                        HStack(spacing: 10) {
                            ProgressView()
                            Text("Đang tải thông tin phim…")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 32)
                    } else if let detail {
                        // Title & Clean Apple Metadata Line
                        VStack(alignment: .leading, spacing: 6) {
                            Text(metadataSummaryLine)
                                .font(.caption.weight(.semibold).monospacedDigit())
                                .foregroundStyle(store.accentColor)

                            Text(detail.title)
                                .font(.title3.weight(.bold))
                                .foregroundStyle(.primary)
                                .fixedSize(horizontal: false, vertical: true)
                        }

                        // Liquid Glass Action Row (Favorite + Native ShareLink)
                        GlassEffectContainer(spacing: 10) {
                            HStack(spacing: 10) {
                                if isFavorite {
                                    Button {
                                        withAnimation(.snappy) {
                                            _ = store.toggleFavorite(activeMovie)
                                        }
                                    } label: {
                                        Label("Đã lưu", systemImage: "heart.fill")
                                            .font(.subheadline.weight(.semibold))
                                            .symbolEffect(.bounce, value: isFavorite)
                                            .frame(maxWidth: .infinity)
                                            .padding(.vertical, 4)
                                    }
                                    .buttonStyle(.glassProminent)
                                    .tint(store.accentColor)
                                } else {
                                    Button {
                                        withAnimation(.snappy) {
                                            _ = store.toggleFavorite(activeMovie)
                                        }
                                    } label: {
                                        Label("Yêu thích", systemImage: "heart")
                                            .font(.subheadline.weight(.medium))
                                            .frame(maxWidth: .infinity)
                                            .padding(.vertical, 4)
                                    }
                                    .buttonStyle(.glass)
                                }

                                if let shareURL = URL(string: detail.url) {
                                    ShareLink(
                                        item: shareURL,
                                        subject: Text(detail.title),
                                        message: Text("\(detail.title) — \(detail.url)")
                                    ) {
                                        Label("Chia sẻ", systemImage: "square.and.arrow.up")
                                            .font(.subheadline.weight(.medium))
                                            .frame(maxWidth: .infinity)
                                            .padding(.vertical, 4)
                                    }
                                    .buttonStyle(.glass)
                                }
                            }
                        }

                        // Native Apple Grouped Card: Quality Picker + Description
                        if !detail.video.variants.isEmpty || !detail.fullDescription.isEmpty {
                            VStack(alignment: .leading, spacing: 0) {
                                if !detail.video.variants.isEmpty {
                                    HStack {
                                        Label("Chất lượng", systemImage: "sparkles")
                                            .font(.subheadline.weight(.medium))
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
                                    .padding(.horizontal, 14)
                                    .padding(.vertical, 10)
                                }

                                if !detail.video.variants.isEmpty && !detail.fullDescription.isEmpty {
                                    Divider()
                                        .padding(.leading, 14)
                                }

                                if !detail.fullDescription.isEmpty {
                                    VStack(alignment: .leading, spacing: 6) {
                                        Text("Nội dung")
                                            .font(.caption.weight(.semibold))
                                            .foregroundStyle(.secondary)

                                        Text(detail.fullDescription)
                                            .font(.footnote)
                                            .foregroundStyle(.secondary)
                                            .lineSpacing(3)
                                            .lineLimit(isDescriptionExpanded ? nil : 4)

                                        if detail.fullDescription.count > 160 {
                                            Button(isDescriptionExpanded ? "Thu gọn" : "Xem thêm") {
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
                                }
                            }
                            .background(Color(uiColor: .secondarySystemGroupedBackground))
                            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 18, style: .continuous)
                                    .stroke(
                                        colorScheme == .dark ? Color.white.opacity(0.08) : Color.black.opacity(0.06),
                                        lineWidth: 0.5
                                    )
                            )
                        }

                        // Actors & Related Tags
                        if !detail.tags.isEmpty {
                            VStack(alignment: .leading, spacing: 10) {
                                Text("Diễn viên & Thẻ")
                                    .font(.headline)

                                ScrollView(.horizontal) {
                                    HStack(spacing: 8) {
                                        ForEach(detail.tags) { tag in
                                            Button {
                                                HapticEngine.selection()
                                                onSelectTag(TagDestination(name: tag.name, slug: tag.name))
                                            } label: {
                                                HStack(spacing: 2.5) {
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

                        // Related Movies Grid
                        if !detail.related.isEmpty {
                            VStack(alignment: .leading, spacing: 12) {
                                Text("Đề xuất tương tự")
                                    .font(.title3.weight(.bold))

                                LazyVGrid(columns: gridColumns, spacing: 14) {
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
                .padding(.bottom, 32)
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
        store.showToast("Đã chuyển sang \(variant.displayLabel)", icon: "sparkles", tone: .accent)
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
