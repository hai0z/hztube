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
                            Divider()
                                .padding(.leading, AppDesign.horizontalPadding)
                            continueWatchingShelf
                        }

                        // 4. Top Trending Shelf
                        if !trendingMovies.isEmpty {
                            Divider()
                                .padding(.leading, AppDesign.horizontalPadding)
                            trendingShelf
                        }

                        // 5. Main 2-Column Category Grid
                        if !gridMovies.isEmpty {
                            Divider()
                                .padding(.leading, AppDesign.horizontalPadding)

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
                ToolbarItem(placement: .topBarTrailing) {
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

    // MARK: - Minimal Apple Borderless Category Strip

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
                LazyHStack(spacing: 14) {
                    ForEach(Array(trendingMovies.enumerated()), id: \.element.id) { index, movie in
                        let tid = "home-trending-\(movie.url)"
                        MovieCardView(
                            movie: movie,
                            transitionID: tid,
                            namespace: zoomNamespace,
                            rank: index + 1,
                            fixedWidth: 226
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
                .fill(Color(uiColor: .secondarySystemBackground))
                .frame(height: 300)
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

            // Load trending shelf asynchronously in background so it NEVER stalls initial paint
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
            // Fast 4.5s parallel fallback on cold launch if current domain is unreachable/blocked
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

// MARK: - Authentic Apple TV Frameless Continue Watching Card

private struct ContinueWatchingCardView: View {
    let item: WatchProgress
    let destination: MovieDestination
    let namespace: Namespace.ID
    let onOpen: () -> Void
    let onDismiss: () -> Void

    @Environment(AppStore.self) private var store
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            ZStack {
                Color(uiColor: .secondarySystemFill)
                    .frame(width: 246, height: 138)
                    .overlay {
                        CachedAsyncImage(urlString: item.movie.thumbnail, contentMode: .fill, maxPixelSize: 520)
                    }
                    .clipped()

                LinearGradient(
                    colors: [Color.clear, Color.black.opacity(0.68)],
                    startPoint: .center,
                    endPoint: .bottom
                )
                .allowsHitTesting(false)

                VStack {
                    HStack {
                        Spacer()
                        Button(action: onDismiss) {
                            Image(systemName: "xmark")
                                .font(.system(size: 10, weight: .bold))
                                .foregroundStyle(Color.white)
                                .frame(width: 24, height: 24)
                                .background(Color.black.opacity(0.54), in: Circle())
                                .overlay(
                                    Circle()
                                        .stroke(Color.white.opacity(0.20), lineWidth: 0.5)
                                )
                                .contentShape(Circle())
                        }
                        .buttonStyle(.plain)
                    }

                    Spacer()

                    HStack(spacing: 5) {
                        HStack(spacing: 4) {
                            Image(systemName: "play.fill")
                                .font(.system(size: 8.5, weight: .bold))
                            Text(item.remainingText)
                                .font(.system(size: 10, weight: .bold))
                        }
                        .foregroundStyle(Color.white)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3.5)
                        .background(Color.black.opacity(0.62), in: Capsule())

                        Spacer()
                    }
                    .padding(.bottom, 6)
                    .allowsHitTesting(false)
                }
                .padding(.horizontal, 9)
                .padding(.top, 8)
                .padding(.bottom, 4)

                VStack {
                    Spacer()
                    LightweightProgressBar(progress: item.clampedProgress, tint: store.accentColor, height: 3)
                }
            }
            .frame(width: 246, height: 138)
            .clipShape(RoundedRectangle(cornerRadius: AppDesign.cardCornerRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: AppDesign.cardCornerRadius, style: .continuous)
                    .stroke(
                        colorScheme == .dark ? Color.white.opacity(0.10) : Color.black.opacity(0.08),
                        lineWidth: 0.5
                    )
            )

            VStack(alignment: .leading, spacing: 2) {
                Text(item.movie.title)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.primary)
                    .lineLimit(1)

                if let code = item.movie.code, !code.isEmpty {
                    Text(code)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
            .padding(.horizontal, 2)
            .frame(width: 246, alignment: .leading)
        }
        .contentShape(RoundedRectangle(cornerRadius: AppDesign.cardCornerRadius, style: .continuous))
        .onTapGesture {
            HapticEngine.selection()
            onOpen()
        }
        .matchedTransitionSource(id: destination.transitionID, in: namespace)
    }
}
