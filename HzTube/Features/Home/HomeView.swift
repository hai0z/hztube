import SwiftUI

struct HomeView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.colorScheme) private var colorScheme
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
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12)
    ]

    private var spotlightMovies: [Movie] {
        Array(movies.prefix(5))
    }

    private var gridMovies: [Movie] {
        movies.count > 5 ? Array(movies.dropFirst(5)) : movies
    }

    var body: some View {
        NavigationStack(path: $path) {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: AppDesign.sectionSpacing) {
                    // 1. Clean Apple Horizontal Category Filter Strip
                    categoryPillBar
                        .padding(.top, 2)

                    if isLoading && movies.isEmpty {
                        loadingStateView
                    } else if let errorMessage, movies.isEmpty {
                        errorStateView(message: errorMessage)
                    } else {
                        // 2. Spotlight Hero Carousel
                        if !spotlightMovies.isEmpty {
                            BillboardCarouselView(
                                movies: spotlightMovies,
                                tagLabel: selectedCategory.label,
                                sectionPrefix: "home-\(selectedCategory.slug)",
                                namespace: zoomNamespace
                            ) { destination in
                                path.append(destination)
                            }
                        }

                        // 3. Continue Watching Shelf
                        if !store.continueWatching.isEmpty {
                            continueWatchingShelf
                        }

                        // 4. Top Trending Shelf
                        if !trendingMovies.isEmpty {
                            trendingShelf
                        }

                        // 5. Main 2-Column Category Grid
                        if !gridMovies.isEmpty {
                            VStack(alignment: .leading, spacing: 12) {
                                SectionHeaderView(
                                    title: selectedCategory.label,
                                    subtitle: "Trang \(currentPage) / \(max(totalPages, 1))"
                                )

                                LazyVGrid(columns: gridColumns, spacing: 14) {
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
                    }
                }
                .padding(.bottom, 28)
            }
            .scrollIndicators(.hidden)
            .scrollEdgeEffectStyle(.soft, for: .all)
            .background(CinemaAmbientBackground(theme: store.theme))
            .refreshable {
                HapticEngine.impact(.light)
                await fetchCategory(selectedCategory, page: 1, isRefresh: true)
            }
            .navigationTitle("HzTube")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItemGroup(placement: .topBarTrailing) {
                    Menu {
                        Picker("Danh mục", selection: $selectedCategory) {
                            ForEach(SiteCategory.allCategories) { cat in
                                Label(cat.label, systemImage: cat.symbolName).tag(cat)
                            }
                        }
                    } label: {
                        Image(systemName: selectedCategory.slug == "video" ? "line.3.horizontal.decrease.circle" : "line.3.horizontal.decrease.circle.fill")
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
        }
    }

    // MARK: - Clean Apple Category Pills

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
                        HStack(spacing: 5) {
                            Image(systemName: category.symbolName)
                                .font(.caption.weight(.semibold))
                            Text(category.label)
                                .font(.subheadline.weight(isSelected ? .semibold : .medium))
                        }
                        .foregroundStyle(isSelected ? Color.white : Color.primary)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .background(
                            isSelected ? store.accentColor : Color(uiColor: .secondarySystemGroupedBackground),
                            in: Capsule()
                        )
                        .overlay(
                            Capsule()
                                .stroke(
                                    isSelected
                                        ? Color.clear
                                        : (colorScheme == .dark ? Color.white.opacity(0.08) : Color.black.opacity(0.06)),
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
                LazyHStack(spacing: 12) {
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

    // MARK: - Top Trending Shelf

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
                LazyHStack(spacing: 12) {
                    ForEach(Array(trendingMovies.enumerated()), id: \.element.id) { index, movie in
                        let tid = "home-trending-\(movie.url)"
                        MovieCardView(
                            movie: movie,
                            transitionID: tid,
                            namespace: zoomNamespace,
                            rank: index + 1,
                            fixedWidth: 216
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

    // MARK: - Loading & Error States

    private var loadingStateView: some View {
        VStack(spacing: 18) {
            RoundedRectangle(cornerRadius: AppDesign.spotlightCornerRadius, style: .continuous)
                .fill(Color(uiColor: .secondarySystemGroupedBackground))
                .frame(height: 318)
                .padding(.horizontal, AppDesign.horizontalPadding)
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
        .padding(.top, 44)
    }

    // MARK: - Data Fetching

    private func fetchCategory(_ category: SiteCategory, page: Int, isRefresh: Bool) async {
        if page == 1 && !isRefresh {
            isLoading = true
            errorMessage = nil
        }

        do {
            async let catTask = JavHDzService.shared.crawlCategory(path: category.path, page: page)
            async let trendingTask = fetchTrendingIfFirstPage(page)

            let (catResult, trendingResult) = try await (catTask, trendingTask)

            if page == 1 {
                movies = catResult.movies
                if let trending = trendingResult, !trending.movies.isEmpty {
                    trendingMovies = trending.movies
                }
            } else {
                let existing = Set(movies.map(\.url))
                let uniqueNew = catResult.movies.filter { !existing.contains($0.url) }
                movies.append(contentsOf: uniqueNew)
            }
            currentPage = catResult.page
            totalPages = catResult.totalPages
            errorMessage = nil
        } catch {
            if movies.isEmpty {
                errorMessage = "Không thể kết nối đến \(store.currentDomainHost). Hãy thử đổi tên miền trong Cài đặt."
            }
        }

        isLoading = false
        isLoadingMore = false
    }

    private func fetchTrendingIfFirstPage(_ page: Int) async -> CategoryPage? {
        guard page == 1 else { return nil }
        return try? await JavHDzService.shared.crawlCategory(path: "/trending/", page: 1)
    }

    private func loadMoreIfNeeded() async {
        guard !isLoading, !isLoadingMore, currentPage < totalPages else { return }
        isLoadingMore = true
        await fetchCategory(selectedCategory, page: currentPage + 1, isRefresh: false)
    }
}

// MARK: - Clean Apple Continue Watching Card

private struct ContinueWatchingCardView: View {
    let item: WatchProgress
    let destination: MovieDestination
    let namespace: Namespace.ID
    let onOpen: () -> Void
    let onDismiss: () -> Void

    @Environment(AppStore.self) private var store
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ZStack {
                Color.clear
                    .frame(width: 228, height: 128)
                    .overlay {
                        CachedAsyncImage(urlString: item.movie.thumbnail, contentMode: .fill, maxPixelSize: 480)
                    }
                    .clipped()

                LinearGradient(
                    colors: [Color.clear, Color.black.opacity(0.55)],
                    startPoint: .top,
                    endPoint: .bottom
                )

                Image(systemName: "play.fill")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(Color.white)
                    .offset(x: 1)
                    .frame(width: 40, height: 40)
                    .background(Color.black.opacity(0.56), in: Circle())
                    .overlay(
                        Circle()
                            .stroke(Color.white.opacity(0.22), lineWidth: 0.5)
                    )
                    .allowsHitTesting(false)

                VStack {
                    HStack {
                        Spacer()
                        Button(action: onDismiss) {
                            Image(systemName: "xmark")
                                .font(.system(size: 10, weight: .bold))
                                .foregroundStyle(Color.white)
                                .frame(width: 26, height: 26)
                                .background(Color.black.opacity(0.56), in: Circle())
                                .overlay(
                                    Circle()
                                        .stroke(Color.white.opacity(0.20), lineWidth: 0.5)
                                )
                                .contentShape(Circle())
                        }
                        .buttonStyle(.plain)
                    }
                    Spacer()
                }
                .padding(8)

                VStack {
                    Spacer()
                    LightweightProgressBar(progress: item.clampedProgress, tint: store.accentColor)
                }
            }
            .frame(width: 228, height: 128)
            .clipped()

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 5) {
                    Text(item.remainingText)
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(store.accentColor)
                    if let code = item.movie.code, !code.isEmpty {
                        Text("· \(code)")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }

                Text(item.movie.title)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .frame(width: 228, alignment: .leading)
        }
        .background(Color(uiColor: .secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: AppDesign.cardCornerRadius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: AppDesign.cardCornerRadius, style: .continuous)
                .stroke(
                    colorScheme == .dark ? Color.white.opacity(0.08) : Color.black.opacity(0.06),
                    lineWidth: 0.5
                )
        )
        .contentShape(RoundedRectangle(cornerRadius: AppDesign.cardCornerRadius, style: .continuous))
        .onTapGesture {
            HapticEngine.selection()
            onOpen()
        }
        .matchedTransitionSource(id: destination.transitionID, in: namespace)
    }
}
