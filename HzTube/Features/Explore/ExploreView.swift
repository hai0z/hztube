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
    @Namespace private var zoomNamespace

    @State private var path = NavigationPath()
    @State private var movies: [Movie] = []
    @State private var trendingTags: [TrendingTag] = []
    @State private var isLoading = true
    @State private var isRefreshing = false
    @State private var shuffleCounter = 0

    private let gridColumns = [
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12)
    ]

    private let popularGenres: [QuickGenreItem] = [
        QuickGenreItem(id: "uncensored", name: "Không che", subtitle: "Uncensored", symbol: "flame.fill", color: Color(hex: "#FF2E74")),
        QuickGenreItem(id: "censored", name: "Censored", subtitle: "Phổ biến", symbol: "checkmark.shield.fill", color: Color(hex: "#00B4D8")),
        QuickGenreItem(id: "beauty", name: "Beauty", subtitle: "Gái xinh", symbol: "heart.fill", color: Color(hex: "#FFB800"))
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
                    // 1. Quick Genre Glass Cards
                    quickGenreSection
                        .padding(.top, 6)

                    // 2. Hot Stars & Trending Tags
                    trendingTagsSection

                    if isLoading && movies.isEmpty {
                        VStack(spacing: 22) {
                            RoundedRectangle(cornerRadius: AppDesign.billboardCornerRadius, style: .continuous)
                                .fill(Color(.secondarySystemFill))
                                .frame(height: 315)
                                .overlay(ShimmerOverlay())
                                .clipShape(RoundedRectangle(cornerRadius: AppDesign.billboardCornerRadius, style: .continuous))
                                .padding(.horizontal, AppDesign.horizontalPadding)

                            MovieGridSkeletonView(count: 6)
                        }
                    } else {
                        // 3. Spotlight Billboard Carousel
                        if !spotlightMovies.isEmpty {
                            BillboardCarouselView(
                                movies: spotlightMovies,
                                tagLabel: "KHÁM PHÁ",
                                tagIcon: "safari.fill",
                                sectionPrefix: "explore",
                                namespace: zoomNamespace
                            ) { dest in
                                path.append(dest)
                            }
                        }

                        // 4. Recommended Random Grid
                        if !gridMovies.isEmpty {
                            VStack(alignment: .leading, spacing: 14) {
                                SectionHeaderView(
                                    title: "Bộ Sưu Tập Đề Xuất",
                                    subtitle: "Được làm mới ngẫu nhiên cho bạn",
                                    icon: "sparkles"
                                )

                                LazyVGrid(columns: gridColumns, spacing: 16) {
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
            .background(Color(.systemGroupedBackground))
            .refreshable {
                await refreshDiscovery()
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    BrandWordmarkView(badgeText: "KHÁM PHÁ", fontSize: 22)
                }

                ToolbarItemGroup(placement: .topBarTrailing) {
                    IncognitoToolbarButton(showLabel: false)

                    Button {
                        shuffleCounter += 1
                        Task { await refreshDiscovery() }
                    } label: {
                        Label("Đổi mới", systemImage: "dice.fill")
                            .font(.subheadline.weight(.semibold))
                            .symbolEffect(.bounce, value: shuffleCounter)
                    }
                    .tint(store.accentColor)
                    .disabled(isRefreshing)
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

    // MARK: - Quick Genre Cards

    private var quickGenreSection: some View {
        GlassEffectContainer(spacing: 12) {
            HStack(spacing: 10) {
                ForEach(popularGenres) { genre in
                    Button {
                        HapticEngine.selection()
                        store.openSearch(with: genre.name)
                    } label: {
                        VStack(spacing: 6) {
                            Image(systemName: genre.symbol)
                                .font(.system(size: 18, weight: .semibold))
                                .foregroundStyle(genre.color)
                                .frame(width: 40, height: 40)
                                .background(genre.color.opacity(0.16), in: Circle())

                            Text(genre.name)
                                .font(.footnote.weight(.bold))
                                .foregroundStyle(.primary)
                                .lineLimit(1)

                            Text(genre.subtitle)
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 13)
                        .padding(.horizontal, 6)
                        .glassEffect(.regular.interactive(), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, AppDesign.horizontalPadding)
        }
    }

    // MARK: - Trending Stars & Tags

    private var trendingTagsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeaderView(
                title: "Diễn viên & Thẻ thịnh hành",
                icon: "person.2.wave.2.fill"
            )

            ScrollView(.horizontal) {
                GlassEffectContainer(spacing: 8) {
                    HStack(spacing: 8) {
                        ForEach(displayedTags) { tag in
                            Button {
                                HapticEngine.selection()
                                path.append(TagDestination(name: tag.name, slug: tag.slug))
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
                    .padding(.horizontal, AppDesign.horizontalPadding)
                    .padding(.vertical, 4)
                }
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
