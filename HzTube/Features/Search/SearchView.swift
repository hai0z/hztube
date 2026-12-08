import SwiftUI

private struct QuickSearchTopic: Identifiable {
    let id: String
    let title: String
    let query: String
    let symbol: String
}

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

    private let popularCodes = ["SSIS", "SONE", "MIDV", "IPX", "STARS", "MIDE", "JUL", "PRED"]

    private let quickTopics: [QuickSearchTopic] = [
        QuickSearchTopic(id: "uncensored", title: "Không che", query: "Không che", symbol: "film"),
        QuickSearchTopic(id: "vietsub", title: "Vietsub", query: "Vietsub", symbol: "captions.bubble"),
        QuickSearchTopic(id: "4k", title: "Chất lượng 4K", query: "4K", symbol: "4k.tv"),
        QuickSearchTopic(id: "censored", title: "Censored phổ biến", query: "Censored", symbol: "sparkles.tv")
    ]

    private let gridColumns = [
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12)
    ]

    var body: some View {
        NavigationStack(path: $path) {
            Group {
                if !hasSearched {
                    nativeInsetSearchHub
                } else if isLoading && movies.isEmpty {
                    ScrollView {
                        MovieGridSkeletonView(count: 8)
                            .padding(.top, 8)
                    }
                    .background(CinemaAmbientBackground(theme: store.theme))
                } else if movies.isEmpty {
                    ContentUnavailableView {
                        Label("Không tìm thấy kết quả", systemImage: "magnifyingglass")
                    } description: {
                        Text("Không có video nào khớp với \"\(activeKeyword)\".")
                    } actions: {
                        Button("Xóa bộ lọc") {
                            resetSearch()
                        }
                        .buttonStyle(.borderedProminent)
                        .buttonBorderShape(.capsule)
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
                prompt: "Mã phim, diễn viên, từ khóa…"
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

    // MARK: - Clean Native iOS Inset-Grouped Hub (Files / LoL Tracker Style)

    private var nativeInsetSearchHub: some View {
        List {
            if !store.recentSearches.isEmpty {
                Section {
                    ForEach(store.recentSearches, id: \.self) { term in
                        Button {
                            Task { await executeSearch(term) }
                        } label: {
                            HStack(spacing: 10) {
                                Image(systemName: "clock")
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                                Text(term)
                                    .foregroundStyle(.primary)
                                Spacer()
                                Image(systemName: "arrow.up.left")
                                    .font(.caption)
                                    .foregroundStyle(.tertiary)
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .swipeActions(edge: .trailing) {
                            Button(role: .destructive) {
                                store.removeRecentSearch(term)
                            } label: {
                                Label("Xóa", systemImage: "trash")
                            }
                        }
                    }
                } header: {
                    HStack {
                        Text("Gần đây")
                        Spacer()
                        Button("Xóa") {
                            withAnimation(.snappy) {
                                store.clearRecentSearches()
                            }
                        }
                        .font(.caption.weight(.medium))
                        .textCase(nil)
                        .foregroundStyle(store.accentColor)
                    }
                }
            }

            Section("Danh mục nhanh") {
                ForEach(quickTopics) { topic in
                    Button {
                        Task { await executeSearch(topic.query) }
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: topic.symbol)
                                .font(.subheadline)
                                .foregroundStyle(store.accentColor)
                                .frame(width: 24)
                            Text(topic.title)
                                .foregroundStyle(.primary)
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.tertiary)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }

            Section("Mã hãng phổ biến") {
                FlowLayout(horizontalSpacing: 8, verticalSpacing: 8) {
                    ForEach(popularCodes, id: \.self) { code in
                        Button {
                            Task { await executeSearch(code) }
                        } label: {
                            Text(code)
                                .font(.system(.caption, design: .monospaced, weight: .semibold))
                                .foregroundStyle(.primary)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 6)
                                .background(Color(uiColor: .tertiarySystemFill), in: Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.vertical, 4)
            }

            Section {
                if isLoadingTags && trendingTags.isEmpty {
                    HStack(spacing: 10) {
                        ProgressView()
                            .controlSize(.small)
                        Text("Đang tải từ khóa…")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                } else if trendingTags.isEmpty {
                    Button {
                        Task { await loadTrendingTags(force: true) }
                    } label: {
                        Label("Tải lại từ khóa nổi bật", systemImage: "arrow.clockwise")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                } else {
                    FlowLayout(horizontalSpacing: 8, verticalSpacing: 8) {
                        ForEach(trendingTags) { item in
                            Button {
                                Task { await executeSearch(item.name) }
                            } label: {
                                Text(item.name)
                                    .font(.subheadline)
                                    .foregroundStyle(.primary)
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 6)
                                    .background(Color(uiColor: .tertiarySystemFill), in: Capsule())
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
                                    Label("Mở thẻ \(item.name)", systemImage: "tag")
                                }
                            }
                        }
                    }
                    .padding(.vertical, 4)
                }
            } header: {
                HStack {
                    Text("Từ khóa nổi bật")
                    Spacer()
                    Button("Làm mới") {
                        Task { await loadTrendingTags(force: true) }
                    }
                    .font(.caption.weight(.medium))
                    .textCase(nil)
                    .foregroundStyle(store.accentColor)
                    .disabled(isLoadingTags)
                }
            }
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .background(CinemaAmbientBackground(theme: store.theme, style: .grouped))
        .scrollEdgeEffectStyle(.soft, for: .all)
        .refreshable {
            await loadTrendingTags(force: true)
        }
    }

    // MARK: - Uniform 2-Column Search Results Grid

    private var searchResultsGrid: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 14) {
                Text("\(movies.count)+ kết quả cho \"\(activeKeyword)\"")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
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
            .padding(.top, 4)
            .padding(.bottom, 28)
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
