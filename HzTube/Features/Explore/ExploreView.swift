import SwiftUI

struct ExploreView: View {
    @Environment(AppStore.self) private var store
    @Namespace private var zoomNamespace

    @State private var path = NavigationPath()
    @State private var movies: [Movie] = []
    @State private var trendingTags: [TrendingTag] = []
    @State private var isLoading = true
    @State private var isRefreshing = false

    private let gridColumns = [
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12)
    ]

    private let fallbackActors = [
        "Megami Jun", "Yua Mikami", "Eimi Fukada", "Karen Kaede",
        "Arina Hashimoto", "Riri Nanatsumori", "SSIS", "MIDE", "IPX", "JUL"
    ]

    private var displayedTags: [TrendingTag] {
        if !trendingTags.isEmpty {
            return trendingTags
        }
        return fallbackActors.map { TrendingTag(name: $0, slug: $0, url: nil) }
    }

    var body: some View {
        NavigationStack(path: $path) {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 18) {
                    // 1. Calm Neutral Tag & Actor Pills
                    tagsStrip
                        .padding(.top, 4)

                    // 2. Uniform 2-Column 16:9 Random Grid
                    if isLoading && movies.isEmpty {
                        MovieGridSkeletonView(count: 8)
                    } else if !movies.isEmpty {
                        LazyVGrid(columns: gridColumns, spacing: 18) {
                            ForEach(movies) { movie in
                                let tid = "explore-\(movie.url)"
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
                        Task { await refreshDiscovery() }
                    } label: {
                        Image(systemName: "arrow.clockwise")
                    }
                    .disabled(isRefreshing)
                    .accessibilityLabel("Làm mới ngẫu nhiên")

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

    // MARK: - Neutral Apple Tag Strip

    private var tagsStrip: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 8) {
                ForEach(displayedTags) { tag in
                    Button {
                        HapticEngine.selection()
                        path.append(TagDestination(name: tag.name, slug: tag.slug))
                    } label: {
                        Text(tag.name)
                            .font(.subheadline)
                            .foregroundStyle(.primary)
                            .padding(.horizontal, 13)
                            .padding(.vertical, 7)
                            .background(Color(uiColor: .secondarySystemFill), in: Capsule())
                            .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, AppDesign.horizontalPadding)
        }
        .scrollIndicators(.hidden)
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
