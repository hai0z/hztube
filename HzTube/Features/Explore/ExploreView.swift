import SwiftUI

private struct QuickGenreItem: Identifiable {
    let id: String
    let name: String
    let query: String
    let subtitle: String
    let symbol: String
    let startColor: Color
    let endColor: Color
}

struct ExploreView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.colorScheme) private var colorScheme
    @Namespace private var zoomNamespace

    @State private var path = NavigationPath()
    @State private var movies: [Movie] = []
    @State private var trendingTags: [TrendingTag] = []
    @State private var isLoading = true
    @State private var isRefreshing = false
    @State private var shuffleCounter = 0

    private let gridColumns = [
        GridItem(.flexible(), spacing: 14),
        GridItem(.flexible(), spacing: 14)
    ]

    private let popularGenres: [QuickGenreItem] = [
        QuickGenreItem(
            id: "uncensored",
            name: "Không che",
            query: "Không che",
            subtitle: "Uncensored",
            symbol: "flame.fill",
            startColor: Color(hex: "FF2D55"),
            endColor: Color(hex: "A80F38")
        ),
        QuickGenreItem(
            id: "vietsub",
            name: "Vietsub",
            query: "Vietsub",
            subtitle: "Phụ đề Việt",
            symbol: "captions.bubble.fill",
            startColor: Color(hex: "FF9F0A"),
            endColor: Color(hex: "C95C00")
        ),
        QuickGenreItem(
            id: "4k",
            name: "4K Ultra",
            query: "4K",
            subtitle: "Siêu sắc nét",
            symbol: "sparkles.tv.fill",
            startColor: Color(hex: "0A84FF"),
            endColor: Color(hex: "3B28CC")
        ),
        QuickGenreItem(
            id: "beauty",
            name: "Beauty",
            query: "Beauty",
            subtitle: "Tuyển chọn",
            symbol: "heart.fill",
            startColor: Color(hex: "EC4899"),
            endColor: Color(hex: "8B5CF6")
        )
    ]

    private let fallbackActors = [
        "Megami Jun", "Yua Mikami", "Eimi Fukada", "Karen Kaede",
        "Arina Hashimoto", "Riri Nanatsumori", "SSIS", "MIDE", "IPX", "JUL"
    ]

    private var spotlightMovies: [Movie] {
        Array(movies.prefix(5))
    }

    private var quickRailMovies: [Movie] {
        guard movies.count > 5 else { return [] }
        return Array(movies.dropFirst(5).prefix(6))
    }

    private var gridMovies: [Movie] {
        if movies.count > 11 {
            return Array(movies.dropFirst(11))
        }
        return movies.count > 5 ? Array(movies.dropFirst(5)) : movies
    }

    private var displayedTags: [TrendingTag] {
        if !trendingTags.isEmpty {
            return trendingTags
        }
        return fallbackActors.map { TrendingTag(name: $0, slug: $0, url: nil) }
    }

    var body: some View {
        NavigationStack(path: $path) {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: AppDesign.sectionSpacing) {
                    if isLoading && movies.isEmpty {
                        loadingSkeleton
                    } else {
                        // 1. Spotlight Discovery Carousel (Apple TV+ Cinema Cards)
                        if !spotlightMovies.isEmpty {
                            BillboardCarouselView(
                                movies: spotlightMovies,
                                tagLabel: "Khám phá",
                                sectionPrefix: "explore",
                                namespace: zoomNamespace,
                                style: .card
                            ) { dest in
                                path.append(dest)
                            }
                            .padding(.top, 4)
                        }

                        // 2. Apple Music Browse-Style 2x2 Vivid Collections
                        VStack(alignment: .leading, spacing: 12) {
                            SectionHeaderView(title: "Bộ sưu tập nổi bật")
                            quickGenreSection
                        }

                        // 3. Cast & Stars Horizontal Monogram Cards
                        trendingStarsSection

                        // 4. Horizontal Quick Curated Reel
                        if !quickRailMovies.isEmpty {
                            VStack(alignment: .leading, spacing: 12) {
                                SectionHeaderView(
                                    title: "Tuyển chọn ngẫu nhiên",
                                    subtitle: "Lướt ngang xem nhanh",
                                    actionTitle: "Đổi mới"
                                ) {
                                    shuffleCounter += 1
                                    Task { await refreshDiscovery() }
                                }

                                ScrollView(.horizontal) {
                                    LazyHStack(spacing: 14) {
                                        ForEach(quickRailMovies) { movie in
                                            let tid = "explore-rail-\(movie.url)"
                                            MovieCardView(
                                                movie: movie,
                                                transitionID: tid,
                                                namespace: zoomNamespace,
                                                fixedWidth: 236
                                            ) { dest in
                                                path.append(dest)
                                            }
                                        }
                                    }
                                    .padding(.horizontal, AppDesign.horizontalPadding)
                                }
                                .scrollIndicators(.hidden)
                            }
                        }

                        // 5. Full Discovery Wall
                        if !gridMovies.isEmpty {
                            VStack(alignment: .leading, spacing: 14) {
                                SectionHeaderView(
                                    title: "Đề xuất cho bạn",
                                    subtitle: "Kéo xuống hoặc bấm xúc xắc để làm mới"
                                )

                                LazyVGrid(columns: gridColumns, spacing: 18) {
                                    ForEach(gridMovies) { movie in
                                        let tid = "explore-grid-\(movie.url)"
                                        MovieCardView(
                                            movie: movie,
                                            transitionID: tid,
                                            namespace: zoomNamespace
                                        ) { dest in
                                            path.append(dest)
                                        }
                                    }
                                }
                                .padding(.horizontal, AppDesign.horizontalPadding)
                            }
                        }
                    }
                }
                .padding(.bottom, 32)
            }
            .scrollIndicators(.hidden)
            .scrollEdgeEffectStyle(.soft, for: .all)
            .background(CinemaAmbientBackground(theme: store.theme))
            .refreshable {
                await refreshDiscovery()
            }
            .navigationTitle("Khám phá")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItemGroup(placement: .topBarTrailing) {
                    Button {
                        shuffleCounter += 1
                        Task { await refreshDiscovery() }
                    } label: {
                        Label("Đổi mới", systemImage: "dice")
                            .symbolEffect(.bounce, value: shuffleCounter)
                    }
                    .disabled(isRefreshing)

                    IncognitoToolbarButton()
                }
            }
            .navigationDestination(for: MovieDestination.self) { dest in
                MovieDetailView(
                    movie: dest.movie,
                    namespace: zoomNamespace,
                    onSelectMovie: { nextDest in path.append(nextDest) },
                    onSelectTag: { tagDest in path.append(tagDest) }
                )
                .navigationTransition(.zoom(sourceID: dest.transitionID, in: zoomNamespace))
            }
            .navigationDestination(for: TagDestination.self) { tagDest in
                TagMoviesView(
                    tagName: tagDest.name,
                    tagSlug: tagDest.slug,
                    namespace: zoomNamespace,
                    onSelectMovie: { movieDest in path.append(movieDest) }
                )
            }
            .task(id: store.currentBaseURL) {
                await fetchExploreData(isRefresh: false)
            }
        }
    }

    // MARK: - Loading Skeleton

    private var loadingSkeleton: some View {
        VStack(spacing: 20) {
            RoundedRectangle(cornerRadius: AppDesign.spotlightCornerRadius, style: .continuous)
                .fill(Color(uiColor: .secondarySystemBackground))
                .frame(height: 310)
                .padding(.horizontal, AppDesign.horizontalPadding)
                .redacted(reason: .placeholder)

            MovieGridSkeletonView(count: 6)
        }
        .padding(.top, 4)
    }

    // MARK: - Apple Music Browse 2x2 Collections

    private var quickGenreSection: some View {
        let cols = [
            GridItem(.flexible(), spacing: 11),
            GridItem(.flexible(), spacing: 11)
        ]

        return LazyVGrid(columns: cols, spacing: 11) {
            ForEach(popularGenres) { genre in
                Button {
                    HapticEngine.selection()
                    store.openSearch(with: genre.query)
                } label: {
                    ZStack(alignment: .bottomTrailing) {
                        LinearGradient(
                            colors: [genre.startColor, genre.endColor],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )

                        Image(systemName: genre.symbol)
                            .font(.system(size: 48, weight: .bold))
                            .foregroundStyle(Color.white.opacity(0.20))
                            .rotationEffect(.degrees(-12))
                            .offset(x: 8, y: 10)
                            .allowsHitTesting(false)

                        VStack(alignment: .leading, spacing: 2) {
                            Text(genre.name)
                                .font(.headline.weight(.bold))
                                .foregroundStyle(Color.white)
                                .lineLimit(1)

                            Text(genre.subtitle)
                                .font(.caption.weight(.medium))
                                .foregroundStyle(Color.white.opacity(0.84))
                                .lineLimit(1)

                            Spacer(minLength: 0)
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                        .padding(14)
                    }
                    .frame(height: 88)
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .stroke(Color.white.opacity(0.22), lineWidth: 0.6)
                    )
                    .shadow(color: genre.startColor.opacity(0.26), radius: 10, y: 4)
                }
                .buttonStyle(CardPressButtonStyle())
            }
        }
        .padding(.horizontal, AppDesign.horizontalPadding)
    }

    // MARK: - Apple TV+ Cast & Stars Monogram Strip

    private var trendingStarsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeaderView(
                title: "Diễn viên & Thẻ nổi bật",
                subtitle: "Chạm để mở bộ sưu tập"
            )

            ScrollView(.horizontal) {
                HStack(spacing: 10) {
                    ForEach(displayedTags) { tag in
                        let initial = String(tag.name.prefix(1)).uppercased()
                        Button {
                            HapticEngine.selection()
                            path.append(TagDestination(name: tag.name, slug: tag.slug))
                        } label: {
                            HStack(spacing: 9) {
                                Text(initial)
                                    .font(.caption.weight(.heavy))
                                    .foregroundStyle(Color.white)
                                    .frame(width: 28, height: 28)
                                    .background(store.accentColor.gradient, in: Circle())

                                Text(tag.name)
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(.primary)
                                    .lineLimit(1)

                                Image(systemName: "chevron.right")
                                    .font(.caption2.weight(.bold))
                                    .foregroundStyle(.tertiary)
                            }
                            .padding(.leading, 6)
                            .padding(.trailing, 12)
                            .padding(.vertical, 6)
                            .background(Color(uiColor: .secondarySystemBackground), in: Capsule())
                            .overlay(
                                Capsule()
                                    .stroke(
                                        colorScheme == .dark ? Color.white.opacity(0.09) : Color.black.opacity(0.06),
                                        lineWidth: 0.5
                                    )
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, AppDesign.horizontalPadding)
            }
            .scrollIndicators(.hidden)
        }
    }

    // MARK: - Data Loading

    private func refreshDiscovery() async {
        HapticEngine.impact(.light)
        isRefreshing = true
        await fetchExploreData(isRefresh: true)
        isRefreshing = false
    }

    private func fetchExploreData(isRefresh: Bool) async {
        if !isRefresh && movies.isEmpty {
            isLoading = true
        }

        await JavHDzService.shared.setBaseURL(store.currentBaseURL)

        async let randomTask = JavHDzService.shared.getRandomMovies()
        async let tagsTask = JavHDzService.shared.getTrendingTags(
            forceRefresh: isRefresh,
            fallbackSaved: store.savedTrendingTags
        )

        let (randomMovies, tags) = await (randomTask, tagsTask)
        guard !Task.isCancelled else { return }

        if !tags.isEmpty {
            trendingTags = tags
            store.saveTrendingTags(tags)
        }

        if !randomMovies.isEmpty {
            movies = randomMovies
        } else if let trending = try? await JavHDzService.shared.crawlCategory(path: "/trending/", page: 1), !trending.movies.isEmpty {
            movies = trending.movies
        } else if let latest = try? await JavHDzService.shared.crawlCategory(path: "/video/", page: 1) {
            movies = latest.movies
        }

        isLoading = false
    }
}
