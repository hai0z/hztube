import SwiftUI

private struct SearchBrowseTile: Identifiable {
    let id: String
    let title: String
    let query: String
    let symbol: String
    let startColor: Color
    let endColor: Color
}

struct SearchView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.colorScheme) private var colorScheme
    @Namespace private var zoomNamespace

    @State private var path = NavigationPath()
    @State private var query = ""
    @State private var activeKeyword = ""
    @State private var movies: [Movie] = []
    @State private var trendingTags: [TrendingTag] = []
    @State private var hasSearched = false
    @State private var isLoading = false
    @State private var isLoadingMore = false
    @State private var isLoadingTags = true
    @State private var currentPage = 1
    @State private var totalPages = 1

    private let popularCodes = ["SSIS", "SONE", "MIDV", "IPX", "STARS", "MIDE", "JUL", "PRED"]

    private let browseTiles: [SearchBrowseTile] = [
        SearchBrowseTile(id: "uncensored", title: "Không che", query: "Không che", symbol: "flame.fill", startColor: Color(hex: "FF2D55"), endColor: Color(hex: "A80F38")),
        SearchBrowseTile(id: "vietsub", title: "Vietsub", query: "Vietsub", symbol: "captions.bubble.fill", startColor: Color(hex: "FF9F0A"), endColor: Color(hex: "C95C00")),
        SearchBrowseTile(id: "4k", title: "4K Ultra", query: "4K", symbol: "sparkles.tv.fill", startColor: Color(hex: "0A84FF"), endColor: Color(hex: "3B28CC")),
        SearchBrowseTile(id: "beauty", title: "Beauty", query: "Beauty", symbol: "heart.fill", startColor: Color(hex: "EC4899"), endColor: Color(hex: "8B5CF6")),
        SearchBrowseTile(id: "censored", title: "Censored", query: "Censored", symbol: "checkmark.seal.fill", startColor: Color(hex: "30D158"), endColor: Color(hex: "148040")),
        SearchBrowseTile(id: "amateur", title: "Amateur", query: "Amateur", symbol: "video.fill", startColor: Color(hex: "5E5CE6"), endColor: Color(hex: "2B2899"))
    ]

    private let gridColumns = [
        GridItem(.flexible(), spacing: 14),
        GridItem(.flexible(), spacing: 14)
    ]

    var body: some View {
        NavigationStack(path: $path) {
            Group {
                if !hasSearched {
                    visualDiscoveryHub
                } else if isLoading && movies.isEmpty {
                    ScrollView {
                        MovieGridSkeletonView(count: 8)
                            .padding(.top, 12)
                    }
                    .background(CinemaAmbientBackground(theme: store.theme))
                } else if movies.isEmpty {
                    ContentUnavailableView {
                        Label("Không tìm thấy kết quả", systemImage: "magnifyingglass")
                    } description: {
                        Text("Không có video nào khớp với \"\(activeKeyword)\". Hãy thử mã phim (VD: SSIS-088) hoặc tên diễn viên khác.")
                    } actions: {
                        Button {
                            resetSearch()
                        } label: {
                            Label("Thử từ khóa khác", systemImage: "arrow.counterclockwise")
                        }
                        .buttonStyle(.glassProminent)
                        .tint(store.accentColor)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(CinemaAmbientBackground(theme: store.theme))
                } else {
                    searchResultsGrid
                }
            }
            .navigationTitle("Tìm kiếm")
            .navigationBarTitleDisplayMode(.large)
            .searchable(
                text: $query,
                placement: .automatic,
                prompt: "Tìm mã phim, diễn viên, thể loại…"
            )
            .onSubmit(of: .search) {
                Task { await executeSearch(query) }
            }
            .onChange(of: query) { _, newValue in
                if newValue.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && hasSearched {
                    hasSearched = false
                    movies = []
                    activeKeyword = ""
                }
            }
            .onAppear {
                consumePendingQueryIfNeeded()
            }
            .onChange(of: store.pendingSearchQuery) { _, _ in
                consumePendingQueryIfNeeded()
            }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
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
                await loadTrendingTags(force: false)
            }
        }
    }

    // MARK: - Apple TV / Apple Music Visual Search Browse Hub

    private var visualDiscoveryHub: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 24) {
                // 1. Recent Searches (Quick Chips)
                if !store.recentSearches.isEmpty {
                    VStack(alignment: .leading, spacing: 10) {
                        SectionHeaderView(
                            title: "Gần đây",
                            actionTitle: "Xóa tất cả",
                            actionDestructive: true
                        ) {
                            withAnimation(.snappy) {
                                store.clearRecentSearches()
                            }
                        }

                        ScrollView(.horizontal) {
                            HStack(spacing: 8) {
                                ForEach(store.recentSearches, id: \.self) { term in
                                    HStack(spacing: 6) {
                                        Button {
                                            Task { await executeSearch(term) }
                                        } label: {
                                            HStack(spacing: 5) {
                                                Image(systemName: "clock")
                                                    .font(.caption2)
                                                    .foregroundStyle(.secondary)
                                                Text(term)
                                                    .font(.subheadline.weight(.medium))
                                                    .foregroundStyle(.primary)
                                            }
                                        }
                                        .buttonStyle(.plain)

                                        Button {
                                            withAnimation(.snappy) {
                                                store.removeRecentSearch(term)
                                            }
                                        } label: {
                                            Image(systemName: "xmark")
                                                .font(.system(size: 9.5, weight: .bold))
                                                .foregroundStyle(.tertiary)
                                        }
                                        .buttonStyle(.plain)
                                    }
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 8)
                                    .background(Color(uiColor: .secondarySystemBackground), in: Capsule())
                                }
                            }
                            .padding(.horizontal, AppDesign.horizontalPadding)
                        }
                        .scrollIndicators(.hidden)
                    }
                }

                // 2. Popular Studio Codes
                VStack(alignment: .leading, spacing: 10) {
                    SectionHeaderView(title: "Mã hãng phổ biến")

                    ScrollView(.horizontal) {
                        HStack(spacing: 8) {
                            ForEach(popularCodes, id: \.self) { code in
                                Button {
                                    Task { await executeSearch(code) }
                                } label: {
                                    Text(code)
                                        .font(.system(.subheadline, design: .monospaced, weight: .bold))
                                        .foregroundStyle(store.accentColor)
                                        .padding(.horizontal, 14)
                                        .padding(.vertical, 8)
                                        .background(store.accentColor.opacity(0.14), in: Capsule())
                                        .overlay(
                                            Capsule()
                                                .stroke(store.accentColor.opacity(0.26), lineWidth: 0.6)
                                        )
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.horizontal, AppDesign.horizontalPadding)
                    }
                    .scrollIndicators(.hidden)
                }

                // 3. Apple TV / Apple Music 2x3 Visual Browse Category Cards
                VStack(alignment: .leading, spacing: 12) {
                    SectionHeaderView(title: "Duyệt theo chủ đề")

                    let tileCols = [
                        GridItem(.flexible(), spacing: 11),
                        GridItem(.flexible(), spacing: 11)
                    ]

                    LazyVGrid(columns: tileCols, spacing: 11) {
                        ForEach(browseTiles) { tile in
                            Button {
                                Task { await executeSearch(tile.query) }
                            } label: {
                                ZStack(alignment: .bottomTrailing) {
                                    LinearGradient(
                                        colors: [tile.startColor, tile.endColor],
                                        startPoint: .topLeading,
                                        endPoint: .bottomTrailing
                                    )

                                    Image(systemName: tile.symbol)
                                        .font(.system(size: 42, weight: .bold))
                                        .foregroundStyle(Color.white.opacity(0.22))
                                        .rotationEffect(.degrees(-12))
                                        .offset(x: 7, y: 8)
                                        .allowsHitTesting(false)

                                    Text(tile.title)
                                        .font(.headline.weight(.bold))
                                        .foregroundStyle(Color.white)
                                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                                        .padding(14)
                                }
                                .frame(height: 76)
                                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                                        .stroke(Color.white.opacity(0.20), lineWidth: 0.6)
                                )
                            }
                            .buttonStyle(CardPressButtonStyle())
                        }
                    }
                    .padding(.horizontal, AppDesign.horizontalPadding)
                }

                // 4. Trending Tags & Actors
                VStack(alignment: .leading, spacing: 12) {
                    SectionHeaderView(
                        title: "Từ khóa nổi bật",
                        actionTitle: "Làm mới"
                    ) {
                        Task { await loadTrendingTags(force: true) }
                    }

                    if isLoadingTags && trendingTags.isEmpty {
                        HStack(spacing: 10) {
                            ProgressView()
                                .controlSize(.small)
                            Text("Đang tải từ khóa nổi bật…")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                        .padding(.horizontal, AppDesign.horizontalPadding)
                    } else if trendingTags.isEmpty {
                        Button {
                            Task { await loadTrendingTags(force: true) }
                        } label: {
                            Label("Không tải được từ khóa. Chạm để thử lại", systemImage: "arrow.clockwise")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                        .padding(.horizontal, AppDesign.horizontalPadding)
                    } else {
                        FlowLayout(horizontalSpacing: 8, verticalSpacing: 8) {
                            ForEach(trendingTags) { item in
                                Button {
                                    Task { await executeSearch(item.name) }
                                } label: {
                                    HStack(spacing: 4) {
                                        Text("#")
                                            .font(.caption.weight(.bold))
                                            .foregroundStyle(store.accentColor)
                                        Text(item.name)
                                            .font(.subheadline.weight(.medium))
                                            .foregroundStyle(.primary)
                                    }
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 7)
                                    .background(Color(uiColor: .secondarySystemBackground), in: Capsule())
                                    .overlay(
                                        Capsule()
                                            .stroke(
                                                colorScheme == .dark ? Color.white.opacity(0.08) : Color.black.opacity(0.06),
                                                lineWidth: 0.5
                                            )
                                    )
                                }
                                .buttonStyle(.plain)
                                .contextMenu {
                                    Button {
                                        Task { await executeSearch(item.name) }
                                    } label: {
                                        Label("Tìm kiếm \"\(item.name)\"", systemImage: "magnifyingglass")
                                    }
                                    Button {
                                        path.append(TagDestination(name: item.name, slug: item.slug))
                                    } label: {
                                        Label("Xem bộ sưu tập #\(item.name)", systemImage: "tag")
                                    }
                                }
                            }
                        }
                        .padding(.horizontal, AppDesign.horizontalPadding)
                    }
                }
            }
            .padding(.top, 8)
            .padding(.bottom, 32)
        }
        .scrollIndicators(.hidden)
        .scrollEdgeEffectStyle(.soft, for: .all)
        .background(CinemaAmbientBackground(theme: store.theme))
        .refreshable {
            await loadTrendingTags(force: true)
        }
    }

    // MARK: - Search Results Grid

    private var searchResultsGrid: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 14) {
                HStack {
                    Text("Tìm thấy \(Text("\(movies.count)+").fontWeight(.bold).foregroundStyle(store.accentColor)) video cho \"\(activeKeyword)\"")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    Spacer()
                }
                .padding(.horizontal, AppDesign.horizontalPadding)

                LazyVGrid(columns: gridColumns, spacing: 18) {
                    ForEach(Array(movies.enumerated()), id: \.element.id) { index, movie in
                        let tid = "search-\(activeKeyword)-\(movie.url)"
                        MovieCardView(
                            movie: movie,
                            transitionID: tid,
                            namespace: zoomNamespace
                        ) { dest in
                            path.append(dest)
                        }
                        .onAppear {
                            if index >= movies.count - 4 {
                                Task { await loadMore() }
                            }
                        }
                    }
                }
                .padding(.horizontal, AppDesign.horizontalPadding)

                if isLoadingMore {
                    HStack {
                        Spacer()
                        ProgressView()
                            .padding(.vertical, 14)
                        Spacer()
                    }
                }
            }
            .padding(.top, 6)
            .padding(.bottom, 32)
        }
        .scrollIndicators(.hidden)
        .scrollEdgeEffectStyle(.soft, for: .all)
        .background(CinemaAmbientBackground(theme: store.theme))
        .refreshable {
            await executeSearch(activeKeyword)
        }
    }

    // MARK: - Actions & Fetching

    private func consumePendingQueryIfNeeded() {
        guard let pending = store.pendingSearchQuery, !pending.isEmpty else { return }
        store.pendingSearchQuery = nil
        query = pending
        Task { await executeSearch(pending) }
    }

    private func resetSearch() {
        HapticEngine.selection()
        query = ""
        activeKeyword = ""
        hasSearched = false
        movies = []
        currentPage = 1
        totalPages = 1
    }

    private func loadTrendingTags(force: Bool) async {
        isLoadingTags = true
        if force {
            HapticEngine.impact(.light)
        }
        await JavHDzService.shared.setBaseURL(store.currentBaseURL)
        let tags = await JavHDzService.shared.getTrendingTags(
            forceRefresh: force,
            fallbackSaved: store.savedTrendingTags
        )
        guard !Task.isCancelled else { return }
        if !tags.isEmpty {
            trendingTags = tags
            store.saveTrendingTags(tags)
        }
        isLoadingTags = false
    }

    private func executeSearch(_ term: String) async {
        let cleaned = term.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty else { return }
        HapticEngine.selection()

        query = cleaned
        activeKeyword = cleaned
        hasSearched = true
        isLoading = true
        movies = []
        currentPage = 1
        totalPages = 1

        store.addRecentSearch(cleaned)
        await JavHDzService.shared.setBaseURL(store.currentBaseURL)

        do {
            let result = try await JavHDzService.shared.searchMovies(keyword: cleaned, page: 1)
            try Task.checkCancellation()
            movies = result.movies
            currentPage = result.page
            totalPages = result.totalPages
        } catch is CancellationError {
            return
        } catch let urlError as URLError where urlError.code == .cancelled {
            return
        } catch {
            movies = []
        }

        isLoading = false
    }

    private func loadMore() async {
        guard !isLoading, !isLoadingMore, currentPage < totalPages, !activeKeyword.isEmpty else { return }
        isLoadingMore = true
        do {
            let result = try await JavHDzService.shared.searchMovies(keyword: activeKeyword, page: currentPage + 1)
            try Task.checkCancellation()
            let existing = Set(movies.map(\.url))
            let added = result.movies.filter { !existing.contains($0.url) }
            movies.append(contentsOf: added)
            currentPage = result.page
            totalPages = result.totalPages
        } catch {
            // Keep existing results
        }
        isLoadingMore = false
    }
}
