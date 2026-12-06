import SwiftUI

private struct QuickGenreItem: Identifiable {
    let id: String
    let name: String
    let subtitle: String
    let symbol: String
    let color: Color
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
        QuickGenreItem(id: "uncensored", name: "Không che", subtitle: "Uncensored", symbol: "flame.fill", color: Color(hex: "FF2D55")),
        QuickGenreItem(id: "vietsub", name: "Vietsub", subtitle: "Phụ đề Việt", symbol: "captions.bubble.fill", color: Color(hex: "FF9F0A")),
        QuickGenreItem(id: "4k", name: "4K Ultra", subtitle: "Siêu sắc nét", symbol: "sparkles.tv.fill", color: Color(hex: "0A84FF")),
        QuickGenreItem(id: "beauty", name: "Beauty", subtitle: "Tuyển chọn", symbol: "heart.fill", color: Color(hex: "AF52DE"))
    ]

    private let fallbackActors = [
        "Megami Jun", "Yua Mikami", "Eimi Fukada", "Karen Kaede",
        "Arina Hashimoto", "Riri Nanatsumori", "SSIS", "MIDE", "IPX", "JUL"
    ]

    private var spotlightMovies: [Movie] {
        Array(movies.prefix(5))
    }

    private var gridMovies: [Movie] {
        movies.count > 5 ? Array(movies.dropFirst(5)) : movies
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
                    // 1. Apple Home Style 3-Tile Quick Genres
                    quickGenreSection
                        .padding(.top, 4)

                    // 2. Trending Stars & Tags Strip
                    trendingTagsSection

                    if isLoading && movies.isEmpty {
                        VStack(spacing: 18) {
                            RoundedRectangle(cornerRadius: AppDesign.spotlightCornerRadius, style: .continuous)
                                .fill(Color(uiColor: .secondarySystemBackground))
                                .frame(height: 300)
                                .padding(.horizontal, AppDesign.horizontalPadding)
                                .redacted(reason: .placeholder)

                            MovieGridSkeletonView(count: 6)
                        }
                    } else {
                        // 3. Spotlight Discovery Carousel
                        if !spotlightMovies.isEmpty {
                            BillboardCarouselView(
                                movies: spotlightMovies,
                                tagLabel: "Khám phá",
                                sectionPrefix: "explore",
                                namespace: zoomNamespace
                            ) { dest in
                                path.append(dest)
                            }
                        }

                        // 4. Random Recommended Grid
                        if !gridMovies.isEmpty {
                            VStack(alignment: .leading, spacing: 12) {
                                SectionHeaderView(
                                    title: "Đề xuất cho bạn",
                                    subtitle: "Làm mới ngẫu nhiên"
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
                .padding(.bottom, 28)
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

    // MARK: - Apple Music Browse-Style 2x2 Vivid Gradient Genre Cards

    private var quickGenreSection: some View {
        let cols = [
            GridItem(.flexible(), spacing: 11),
            GridItem(.flexible(), spacing: 11)
        ]

        return LazyVGrid(columns: cols, spacing: 11) {
            ForEach(popularGenres) { genre in
                Button {
                    HapticEngine.selection()
                    store.openSearch(with: genre.id == "4k" ? "4K" : genre.name)
                } label: {
                    ZStack(alignment: .bottomTrailing) {
                        LinearGradient(
                            colors: [genre.color, genre.color.opacity(0.68)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )

                        // Watermark Apple Music Browse SF Symbol
                        Image(systemName: genre.symbol)
                            .font(.system(size: 46, weight: .bold))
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
                                .foregroundStyle(Color.white.opacity(0.82))
                                .lineLimit(1)

                            Spacer(minLength: 0)
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                        .padding(14)
                    }
                    .frame(height: 86)
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .stroke(Color.white.opacity(0.22), lineWidth: 0.6)
                    )
                    .shadow(color: genre.color.opacity(0.28), radius: 10, y: 4)
                }
                .buttonStyle(CardPressButtonStyle())
            }
        }
        .padding(.horizontal, AppDesign.horizontalPadding)
    }

    // MARK: - Clean Trending Tags

    private var trendingTagsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeaderView(title: "Diễn viên & Thẻ thịnh hành")

            ScrollView(.horizontal) {
                HStack(spacing: 8) {
                    ForEach(displayedTags) { tag in
                        Button {
                            HapticEngine.selection()
                            path.append(TagDestination(name: tag.name, slug: tag.slug))
                        } label: {
                            Text(tag.name)
                                .font(.subheadline.weight(.medium))
                                .foregroundStyle(.primary)
                                .padding(.horizontal, 13)
                                .padding(.vertical, 7)
                                .background(Color(uiColor: .tertiarySystemFill), in: Capsule())
                                .contentShape(Capsule())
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
        if !isRefresh {
            isLoading = true
        }

        async let randomTask = JavHDzService.shared.getRandomMovies()
        async let tagsTask = JavHDzService.shared.getTrendingTags(
            forceRefresh: isRefresh,
            fallbackSaved: store.savedTrendingTags
        )

        let (randomMovies, tags) = await (randomTask, tagsTask)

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
