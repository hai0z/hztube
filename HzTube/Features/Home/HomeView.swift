import SwiftUI

struct HomeView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.scenePhase) private var scenePhase
    @Namespace private var zoomNamespace

    @State private var path = NavigationPath()
    @State private var selectedCategory: SiteCategory = SiteCategory.allCategories[0]
    @State private var movies: [Movie] = []
    @State private var trendingMovies: [Movie] = []
    @State private var currentPage = 1
    @State private var totalPages = 1
    @State private var isLoading = true
    @State private var isLoadingMore = false
    @State private var errorMessage: String?
    @State private var showClearContinueAlert = false

    private let gridColumns = [
        GridItem(.flexible(), spacing: 14),
        GridItem(.flexible(), spacing: 14)
    ]

    private var spotlightMovies: [Movie] {
        Array(movies.prefix(5))
    }

    private var remainderMovies: [Movie] {
        movies.count > 5 ? Array(movies.dropFirst(5)) : movies
    }

    private var editorsPickMovie: Movie? {
        remainderMovies.count > 4 ? remainderMovies.first : nil
    }

    private var gridMovies: [Movie] {
        if editorsPickMovie != nil {
            return Array(remainderMovies.dropFirst())
        }
        return remainderMovies
    }

    var body: some View {
        NavigationStack(path: $path) {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: AppDesign.sectionSpacing) {
                    if isLoading && movies.isEmpty {
                        loadingStateView
                    } else if let errorMessage, movies.isEmpty {
                        errorStateView(message: errorMessage)
                    } else {
                        // 1. Apple TV+ Full-Bleed Premiere Carousel (Bleeds Behind Transparent Nav Bar)
                        if !spotlightMovies.isEmpty {
                            BillboardCarouselView(
                                movies: spotlightMovies,
                                tagLabel: selectedCategory.label,
                                sectionPrefix: "home-\(selectedCategory.slug)",
                                namespace: zoomNamespace,
                                style: .fullBleed
                            ) { destination in
                                path.append(destination)
                            }
                        }

                        // 2. Clean Apple Channel / Category Selector
                        categoryPillBar

                        // 3. Up Next / Continue Watching Shelf
                        if !store.continueWatching.isEmpty {
                            continueWatchingShelf
                        }

                        // 4. Apple TV+ Top Charts Shelf (Big Stylized Numerals)
                        if !trendingMovies.isEmpty {
                            trendingShelf
                        }

                        // 5. Editor's Pick Wide Feature Story (Breaks Grid Monotony)
                        if let pick = editorsPickMovie {
                            editorsPickSection(pick)
                        }

                        // 6. Main 2-Column Cinema Grid with Infinite Scroll
                        if !gridMovies.isEmpty {
                            mainCatalogGrid
                        }
                    }
                }
                .padding(.bottom, 32)
            }
            .ignoresSafeArea(edges: .top)
            .scrollIndicators(.hidden)
            .scrollEdgeEffectStyle(.soft, for: .bottom)
            .background(CinemaAmbientBackground(theme: store.theme))
            .refreshable {
                HapticEngine.impact(.light)
                await fetchCategory(selectedCategory, page: 1, isRefresh: true)
            }
            .navigationTitle("HzTube")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    HStack(spacing: 6) {
                        Image(systemName: "play.fill")
                            .font(.caption.weight(.black))
                            .foregroundStyle(store.accentColor)
                        Text("HzTube")
                            .font(.headline.weight(.bold))
                            .foregroundStyle(.primary)
                    }
                }

                ToolbarItemGroup(placement: .topBarTrailing) {
                    Menu {
                        Picker("Danh mục", selection: $selectedCategory) {
                            ForEach(SiteCategory.allCategories) { cat in
                                Label(cat.label, systemImage: cat.symbolName).tag(cat)
                            }
                        }
                    } label: {
                        Image(systemName: selectedCategory.slug == "video" ? "line.3.horizontal.decrease" : "line.3.horizontal.decrease.circle.fill")
                    }

                    IncognitoToolbarButton()
                }
            }
            .navigationDestination(for: MovieDestination.self) { destination in
                MovieDetailView(
                    movie: destination.movie,
                    namespace: zoomNamespace,
                    onSelectMovie: { nextDest in path.append(nextDest) },
                    onSelectTag: { tagDest in path.append(tagDest) }
                )
                .navigationTransition(.zoom(sourceID: destination.transitionID, in: zoomNamespace))
            }
            .navigationDestination(for: TagDestination.self) { tagDest in
                TagMoviesView(
                    tagName: tagDest.name,
                    tagSlug: tagDest.slug,
                    namespace: zoomNamespace,
                    onSelectMovie: { movieDest in path.append(movieDest) }
                )
            }
            .alert("Xóa tiếp tục xem", isPresented: $showClearContinueAlert) {
                Button("Hủy", role: .cancel) {}
                Button("Xóa tất cả", role: .destructive) {
                    withAnimation(.snappy) {
                        store.clearContinueWatching()
                    }
                }
            } message: {
                Text("Bạn có chắc muốn xóa tất cả phim trong danh sách Tiếp tục xem không?")
            }
            .task(id: "\(selectedCategory.slug)-\(store.currentBaseURL)") {
                await fetchCategory(selectedCategory, page: 1, isRefresh: false)
            }
            .onChange(of: scenePhase) { _, newPhase in
                if newPhase == .active && movies.isEmpty && !isLoading && errorMessage != nil {
                    Task {
                        await fetchCategory(selectedCategory, page: 1, isRefresh: false)
                    }
                }
            }
        }
    }

    // MARK: - Category Selector

    private var categoryPillBar: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 8) {
                ForEach(SiteCategory.allCategories) { category in
                    let isSelected = selectedCategory.slug == category.slug
                    Button {
                        guard selectedCategory.slug != category.slug else { return }
                        HapticEngine.selection()
                        withAnimation(.snappy) {
                            selectedCategory = category
                            currentPage = 1
                        }
                    } label: {
                        Text(category.label)
                            .font(.subheadline.weight(isSelected ? .semibold : .medium))
                            .foregroundStyle(isSelected ? Color.white : Color.primary)
                            .padding(.horizontal, 15)
                            .padding(.vertical, 8)
                            .background(
                                isSelected
                                    ? AnyShapeStyle(store.accentColor.gradient)
                                    : AnyShapeStyle(Color(uiColor: .secondarySystemFill)),
                                in: Capsule()
                            )
                            .shadow(
                                color: isSelected ? store.accentColor.opacity(0.32) : Color.clear,
                                radius: 8,
                                y: 3
                            )
                            .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, AppDesign.horizontalPadding)
        }
        .scrollIndicators(.hidden)
    }

    // MARK: - Continue Watching Shelf

    private var continueWatchingShelf: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeaderView(
                title: "Tiếp tục xem",
                actionTitle: store.continueWatching.count > 1 ? "Xóa tất cả" : nil,
                actionDestructive: true
            ) {
                showClearContinueAlert = true
            }

            ScrollView(.horizontal) {
                LazyHStack(spacing: 14) {
                    ForEach(store.continueWatching) { item in
                        let tid = "home-continue-\(item.movie.url)"
                        let destination = MovieDestination(movie: item.movie, transitionID: tid)

                        ContinueWatchingCardView(
                            item: item,
                            destination: destination,
                            namespace: zoomNamespace,
                            onOpen: { path.append(destination) },
                            onDismiss: {
                                withAnimation(.snappy) {
                                    store.removeContinueWatching(movieURL: item.movie.url)
                                }
                            }
                        )
                    }
                }
                .padding(.horizontal, AppDesign.horizontalPadding)
            }
            .scrollIndicators(.hidden)
        }
    }

    // MARK: - Top Charts Shelf

    private var trendingShelf: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeaderView(
                title: "Top Thịnh Hành",
                subtitle: "Xem nhiều nhất hôm nay",
                actionTitle: "Xem tất cả"
            ) {
                if let trendingCat = SiteCategory.allCategories.first(where: { $0.slug == "trending" }) {
                    HapticEngine.selection()
                    withAnimation(.snappy) {
                        selectedCategory = trendingCat
                    }
                }
            }

            ScrollView(.horizontal) {
                LazyHStack(spacing: 14) {
                    ForEach(Array(trendingMovies.prefix(10).enumerated()), id: \.element.id) { index, movie in
                        let tid = "home-trending-\(movie.url)"
                        MovieCardView(
                            movie: movie,
                            transitionID: tid,
                            namespace: zoomNamespace,
                            rank: index + 1,
                            fixedWidth: 228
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

    // MARK: - Editor's Pick Wide Story Card

    private func editorsPickSection(_ movie: Movie) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeaderView(
                title: "Tiêu điểm chọn lọc",
                subtitle: "Đề xuất nổi bật trong \(selectedCategory.label)"
            )

            EditorialSpotlightCard(
                movie: movie,
                eyebrow: "Đề xuất biên tập",
                transitionID: "home-pick-\(selectedCategory.slug)-\(movie.url)",
                namespace: zoomNamespace
            ) { dest in
                path.append(dest)
            }
            .padding(.horizontal, AppDesign.horizontalPadding)
        }
    }

    // MARK: - Main 2-Column Cinema Grid

    private var mainCatalogGrid: some View {
        VStack(alignment: .leading, spacing: 14) {
            SectionHeaderView(
                title: selectedCategory.label,
                subtitle: "Trang \(currentPage) / \(max(totalPages, 1))"
            )

            LazyVGrid(columns: gridColumns, spacing: 18) {
                ForEach(Array(gridMovies.enumerated()), id: \.element.id) { index, movie in
                    let tid = "home-grid-\(selectedCategory.slug)-\(movie.url)"
                    MovieCardView(
                        movie: movie,
                        transitionID: tid,
                        namespace: zoomNamespace
                    ) { dest in
                        path.append(dest)
                    }
                    .onAppear {
                        if index >= gridMovies.count - 4 {
                            Task { await loadMoreIfNeeded() }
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
    }

    // MARK: - Loading & Error States

    private var loadingStateView: some View {
        VStack(spacing: 20) {
            Rectangle()
                .fill(Color(uiColor: .secondarySystemBackground))
                .frame(height: 430)
                .redacted(reason: .placeholder)

            MovieGridSkeletonView(count: 6)
        }
    }

    private func errorStateView(message: String) -> some View {
        ContentUnavailableView {
            Label("Không thể tải dữ liệu", systemImage: "wifi.exclamationmark")
        } description: {
            Text(message)
        } actions: {
            Button("Thử lại") {
                Task { await fetchCategory(selectedCategory, page: 1, isRefresh: false) }
            }
            .buttonStyle(.glassProminent)
            .tint(store.accentColor)

            Button("Cài đặt máy chủ") {
                store.selectedTab = .settings
            }
            .buttonStyle(.glass)
        }
        .padding(.top, 140)
    }

    // MARK: - Data Fetching (Cold-Start Resilient + Non-Blocking Trending)

    private func fetchCategory(_ category: SiteCategory, page: Int, isRefresh: Bool) async {
        if page == 1 && !isRefresh && movies.isEmpty {
            isLoading = true
            errorMessage = nil
        }

        await JavHDzService.shared.setBaseURL(store.currentBaseURL)

        do {
            let catResult = try await JavHDzService.shared.crawlCategory(path: category.path, page: page)
            try Task.checkCancellation()

            if page == 1 {
                movies = catResult.movies
            } else {
                let existing = Set(movies.map(\.url))
                let uniqueNew = catResult.movies.filter { !existing.contains($0.url) }
                movies.append(contentsOf: uniqueNew)
            }
            currentPage = catResult.page
            totalPages = catResult.totalPages
            errorMessage = nil
            isLoading = false
            isLoadingMore = false

            if page == 1 && (trendingMovies.isEmpty || isRefresh) {
                Task {
                    if let trending = try? await JavHDzService.shared.crawlCategory(path: "/trending/", page: 1),
                       !trending.movies.isEmpty {
                        trendingMovies = trending.movies
                    }
                }
            }
        } catch is CancellationError {
            return
        } catch let urlError as URLError where urlError.code == .cancelled {
            return
        } catch {
            if page == 1 && movies.isEmpty {
                if let best = await JavHDzService.shared.quickFallbackDomain(excluding: store.currentBaseURL) {
                    store.applyCustomDomain(best.url)
                    await JavHDzService.shared.setBaseURL(best.url)
                    if let retryResult = try? await JavHDzService.shared.crawlCategory(path: category.path, page: 1),
                       !retryResult.movies.isEmpty {
                        movies = retryResult.movies
                        currentPage = retryResult.page
                        totalPages = retryResult.totalPages
                        errorMessage = nil
                        isLoading = false
                        isLoadingMore = false
                        return
                    }
                }
                errorMessage = "Không thể kết nối đến \(store.currentDomainHost). Hãy thử đổi tên miền trong Cài đặt."
            }
            isLoading = false
            isLoadingMore = false
        }
    }

    private func loadMoreIfNeeded() async {
        guard !isLoading, !isLoadingMore, currentPage < totalPages else { return }
        isLoadingMore = true
        await fetchCategory(selectedCategory, page: currentPage + 1, isRefresh: false)
    }
}
