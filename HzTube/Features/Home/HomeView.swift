import SwiftUI

struct HomeView: View {
    @Environment(AppStore.self) private var store
    @Namespace private var zoomNamespace
    @Namespace private var categoryNamespace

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
                    // 1. Liquid Glass Category Strip
                    categoryPillBar
                        .padding(.top, 4)

                    if isLoading && movies.isEmpty {
                        loadingStateView
                    } else if let errorMessage, movies.isEmpty {
                        errorStateView(message: errorMessage)
                    } else {
                        // 2. Hero Spotlight Billboard Carousel
                        if !spotlightMovies.isEmpty {
                            BillboardCarouselView(
                                movies: spotlightMovies,
                                tagLabel: "CHỌN LỌC",
                                tagIcon: "sparkles",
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
                            VStack(alignment: .leading, spacing: 14) {
                                SectionHeaderView(
                                    title: selectedCategory.label,
                                    subtitle: "Trang \(currentPage) / \(max(totalPages, 1)) • Cập nhật liên tục"
                                )

                                LazyVGrid(columns: gridColumns, spacing: 16) {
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
                                            .controlSize(.regular)
                                            .padding(.vertical, 16)
                                        Spacer()
                                    }
                                }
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
                HapticEngine.impact(.light)
                await fetchCategory(selectedCategory, page: 1, isRefresh: true)
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    BrandWordmarkView(badgeText: "ORIGINAL", fontSize: 22)
                }
                ToolbarItem(placement: .topBarTrailing) {
                    IncognitoToolbarButton(showLabel: true)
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
                    withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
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

    // MARK: - Liquid Glass Category Strip

    private var categoryPillBar: some View {
        ScrollView(.horizontal) {
            GlassEffectContainer(spacing: 8) {
                HStack(spacing: 8) {
                    ForEach(SiteCategory.allCategories) { category in
                        let isSelected = selectedCategory.slug == category.slug
                        Button {
                            guard selectedCategory.slug != category.slug else { return }
                            HapticEngine.selection()
                            withAnimation(.spring(response: 0.4, dampingFraction: 0.78)) {
                                selectedCategory = category
                                currentPage = 1
                            }
                        } label: {
                            HStack(spacing: 5) {
                                Image(systemName: category.symbolName)
                                    .font(.caption.weight(.bold))
                                Text(category.label)
                                    .font(.subheadline.weight(isSelected ? .bold : .semibold))
                            }
                            .foregroundStyle(isSelected ? Color.white : Color.primary)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 9)
                            .glassEffect(
                                isSelected
                                    ? Glass.regular.tint(store.accentColor).interactive()
                                    : Glass.regular.interactive(),
                                in: Capsule()
                            )
                            .glassEffectID(category.slug, in: categoryNamespace)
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

    // MARK: - Continue Watching Shelf

    private var continueWatchingShelf: some View {
        VStack(alignment: .leading, spacing: 14) {
            SectionHeaderView(
                title: "Tiếp tục xem",
                subtitle: "Tiếp tục thưởng thức các video đang xem dở",
                icon: "play.circle.fill",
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
                                withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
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
        VStack(alignment: .leading, spacing: 14) {
            SectionHeaderView(
                title: "Top Thịnh Hành",
                subtitle: "Được xem nhiều nhất hôm nay",
                icon: "flame.fill",
                actionTitle: "Xem tất cả"
            ) {
                if let trendingCat = SiteCategory.allCategories.first(where: { $0.slug == "trending" }) {
                    HapticEngine.selection()
                    withAnimation(.spring(response: 0.4, dampingFraction: 0.78)) {
                        selectedCategory = trendingCat
                    }
                }
            }

            ScrollView(.horizontal) {
                LazyHStack(spacing: 14) {
                    ForEach(Array(trendingMovies.enumerated()), id: \.element.id) { index, movie in
                        let tid = "home-trending-\(movie.url)"
                        MovieCardView(
                            movie: movie,
                            transitionID: tid,
                            namespace: zoomNamespace,
                            rank: index + 1,
                            fixedWidth: 224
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
        VStack(spacing: 22) {
            RoundedRectangle(cornerRadius: AppDesign.billboardCornerRadius, style: .continuous)
                .fill(Color(.secondarySystemFill))
                .frame(height: 315)
                .overlay(ShimmerOverlay())
                .clipShape(RoundedRectangle(cornerRadius: AppDesign.billboardCornerRadius, style: .continuous))
                .padding(.horizontal, AppDesign.horizontalPadding)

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
        .padding(.top, 48)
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
                errorMessage = "Không thể kết nối đến \(store.currentBaseURL). Hãy thử đổi tên miền trong Cài đặt."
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

// MARK: - Continue Watching Card

private struct ContinueWatchingCardView: View {
    let item: WatchProgress
    let destination: MovieDestination
    let namespace: Namespace.ID
    let onOpen: () -> Void
    let onDismiss: () -> Void

    @Environment(AppStore.self) private var store

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ZStack {
                CachedAsyncImage(urlString: item.movie.thumbnail, contentMode: .fill)
                    .frame(width: 236, height: 134)
                    .clipped()

                LinearGradient(
                    colors: [.clear, .black.opacity(0.65)],
                    startPoint: .top,
                    endPoint: .bottom
                )

                // Center Liquid Glass Play Orb
                Image(systemName: "play.fill")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 44, height: 44)
                    .glassEffect(.clear.interactive(), in: Circle())

                // Top-Right Dismiss Pill
                VStack {
                    HStack {
                        Spacer()
                        Button(action: onDismiss) {
                            Image(systemName: "xmark")
                                .font(.system(size: 10, weight: .bold))
                                .foregroundStyle(.white)
                                .frame(width: 26, height: 26)
                                .glassEffect(.clear.interactive(), in: Circle())
                        }
                        .buttonStyle(.plain)
                    }
                    Spacer()
                }
                .padding(8)

                // Progress Track
                VStack {
                    Spacer()
                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Rectangle()
                                .fill(.white.opacity(0.28))
                            Rectangle()
                                .fill(store.accentColor)
                                .frame(width: geo.size.width * item.clampedProgress)
                        }
                    }
                    .frame(height: 3.5)
                }
            }
            .frame(width: 236, height: 134)
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .strokeBorder(Color.primary.opacity(0.1), lineWidth: 0.75)
            )
            .shadow(color: .black.opacity(0.18), radius: 10, y: 5)
            .matchedTransitionSource(id: destination.transitionID, in: namespace)

            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(item.remainingText)
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(store.accentColor)
                    if let code = item.movie.code, !code.isEmpty {
                        Text(code)
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(.secondary)
                    }
                }
                Text(item.movie.title)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
            }
            .frame(width: 236, alignment: .leading)
        }
        .contentShape(Rectangle())
        .onTapGesture {
            HapticEngine.selection()
            onOpen()
        }
    }
}
