import SwiftUI

struct SearchView: View {
    @Environment(AppStore.self) private var store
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

    private let popularCodes = ["SSIS", "MIDE", "IPX", "STARS", "JUL", "MIDV", "PRED"]
    private let popularTopics = ["Không che", "Vietsub", "4K", "Beauty"]
    private let gridColumns = [
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12)
    ]

    var body: some View {
        NavigationStack(path: $path) {
            Group {
                if !hasSearched {
                    discoveryHubView
                } else if isLoading && movies.isEmpty {
                    ScrollView {
                        MovieGridSkeletonView(count: 8)
                            .padding(.top, 14)
                    }
                } else if movies.isEmpty {
                    ContentUnavailableView {
                        Label("Không tìm thấy kết quả", systemImage: "magnifyingglass")
                    } description: {
                        Text("Không có video nào khớp với \"\(activeKeyword)\". Hãy thử tìm theo mã phim (VD: SSIS-088) hoặc tên diễn viên khác.")
                    } actions: {
                        Button {
                            resetSearch()
                        } label: {
                            Label("Thử từ khóa khác", systemImage: "arrow.counterclockwise")
                        }
                        .buttonStyle(.glassProminent)
                        .tint(store.accentColor)
                    }
                } else {
                    searchResultsGrid
                }
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Tìm kiếm")
            .navigationBarTitleDisplayMode(.large)
            .searchable(
                text: $query,
                placement: .automatic,
                prompt: "Tìm theo mã phim, diễn viên..."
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
                    IncognitoToolbarButton(showLabel: false)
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

    // MARK: - Discovery & Recent Searches Hub

    private var discoveryHubView: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                // Recent Searches
                if !store.recentSearches.isEmpty {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            Label("Tìm kiếm gần đây", systemImage: "clock")
                                .font(.headline)
                                .foregroundStyle(.primary)
                            Spacer()
                            Button("Xóa lịch sử") {
                                withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                                    store.clearRecentSearches()
                                }
                            }
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(store.accentColor)
                        }

                        FlowLayout(horizontalSpacing: 8, verticalSpacing: 8) {
                            ForEach(store.recentSearches, id: \.self) { term in
                                Button {
                                    Task { await executeSearch(term) }
                                } label: {
                                    HStack(spacing: 5) {
                                        Image(systemName: "clock.arrow.circlepath")
                                            .font(.caption2.weight(.semibold))
                                            .foregroundStyle(.secondary)
                                        Text(term)
                                            .font(.subheadline.weight(.medium))
                                            .foregroundStyle(.primary)
                                    }
                                    .padding(.horizontal, 13)
                                    .padding(.vertical, 8)
                                    .glassEffect(.regular.interactive(), in: Capsule())
                                }
                                .buttonStyle(.plain)
                                .contextMenu {
                                    Button(role: .destructive) {
                                        store.removeRecentSearch(term)
                                    } label: {
                                        Label("Xóa từ khóa này", systemImage: "trash")
                                    }
                                }
                            }
                        }
                    }
                }

                // Hot Trending Tags
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        HStack(spacing: 6) {
                            Image(systemName: "flame.fill")
                                .foregroundStyle(store.accentColor)
                            Text("Từ khóa nổi bật")
                                .font(.headline)
                            Text("HOT")
                                .font(.system(size: 9.5, weight: .black, design: .rounded))
                                .foregroundStyle(store.accentColor)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2.5)
                                .background(store.accentColor.opacity(0.16), in: Capsule())
                        }
                        Spacer()
                        Button {
                            Task { await loadTrendingTags(force: true) }
                        } label: {
                            Label("Làm mới", systemImage: "arrow.clockwise")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(store.accentColor)
                        }
                        .disabled(isLoadingTags)
                    }

                    if isLoadingTags && trendingTags.isEmpty {
                        HStack(spacing: 10) {
                            ProgressView()
                                .controlSize(.small)
                            Text("Đang tải từ khóa nổi bật...")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                        .padding(.vertical, 6)
                    } else if trendingTags.isEmpty {
                        Button {
                            Task { await loadTrendingTags(force: true) }
                        } label: {
                            HStack(spacing: 8) {
                                Image(systemName: "icloud.slash")
                                Text("Chưa thể tải từ khóa trực tuyến. Chạm để thử lại")
                                    .font(.footnote.weight(.medium))
                            }
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .glassEffect(.regular.interactive(), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                        }
                        .buttonStyle(.plain)
                    } else {
                        FlowLayout(horizontalSpacing: 8, verticalSpacing: 8) {
                            ForEach(trendingTags) { item in
                                Button {
                                    Task { await executeSearch(item.name) }
                                } label: {
                                    HStack(spacing: 3) {
                                        Text("#")
                                            .font(.subheadline.weight(.heavy))
                                            .foregroundStyle(store.accentColor)
                                        Text(item.name)
                                            .font(.subheadline.weight(.medium))
                                            .foregroundStyle(.primary)
                                    }
                                    .padding(.horizontal, 13)
                                    .padding(.vertical, 8)
                                    .glassEffect(.regular.interactive(), in: Capsule())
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
                                        Label("Xem bộ sưu tập thẻ #\(item.name)", systemImage: "tag.fill")
                                    }
                                }
                            }
                        }
                    }
                }

                // Studio Codes
                VStack(alignment: .leading, spacing: 12) {
                    Label("Mã Hãng Phim Phổ Biến", systemImage: "film")
                        .font(.headline)
                        .foregroundStyle(.primary)

                    FlowLayout(horizontalSpacing: 8, verticalSpacing: 8) {
                        ForEach(popularCodes, id: \.self) { code in
                            Button {
                                Task { await executeSearch(code) }
                            } label: {
                                Text(code)
                                    .font(.subheadline.weight(.heavy))
                                    .tracking(0.5)
                                    .foregroundStyle(store.accentColor)
                                    .padding(.horizontal, 14)
                                    .padding(.vertical, 8)
                                    .glassEffect(.regular.interactive(), in: Capsule())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                // Popular Topics
                VStack(alignment: .leading, spacing: 12) {
                    Label("Chủ Đề & Thể Loại HOT", systemImage: "sparkles")
                        .font(.headline)
                        .foregroundStyle(.primary)

                    FlowLayout(horizontalSpacing: 8, verticalSpacing: 8) {
                        ForEach(popularTopics, id: \.self) { topic in
                            Button {
                                Task { await executeSearch(topic) }
                            } label: {
                                Text("#\(topic)")
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(.primary)
                                    .padding(.horizontal, 14)
                                    .padding(.vertical, 8)
                                    .glassEffect(.regular.interactive(), in: Capsule())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
            .padding(.horizontal, AppDesign.horizontalPadding)
            .padding(.top, 8)
            .padding(.bottom, 32)
        }
        .scrollIndicators(.hidden)
        .scrollEdgeEffectStyle(.soft, for: .all)
        .refreshable {
            await loadTrendingTags(force: true)
        }
    }

    // MARK: - Search Results Grid

    private var searchResultsGrid: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 14) {
                Text("Tìm thấy \(Text("\(movies.count)+").fontWeight(.bold).foregroundStyle(store.accentColor)) phim cho \"\(activeKeyword)\"")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, AppDesign.horizontalPadding)

                LazyVGrid(columns: gridColumns, spacing: 16) {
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
                            .padding(.vertical, 16)
                        Spacer()
                    }
                }
            }
            .padding(.top, 6)
            .padding(.bottom, 32)
        }
        .scrollIndicators(.hidden)
        .scrollEdgeEffectStyle(.soft, for: .all)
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
        let tags = await JavHDzService.shared.getTrendingTags(
            forceRefresh: force,
            fallbackSaved: store.savedTrendingTags
        )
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

        do {
            let result = try await JavHDzService.shared.searchMovies(keyword: cleaned, page: 1)
            movies = result.movies
            currentPage = result.page
            totalPages = result.totalPages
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
