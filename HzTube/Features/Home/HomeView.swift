import SwiftUI

struct HomeView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.scenePhase) private var scenePhase
    @Namespace private var zoomNamespace

    @State private var path = NavigationPath()
    @State private var selectedCategory: SiteCategory = SiteCategory.allCategories[0]
    @State private var movies: [Movie] = []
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

    var body: some View {
        NavigationStack(path: $path) {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 18) {
                    // 1. Minimal Monochrome Category Filter Bar (Apple Photos / Files Style)
                    categoryFilterBar
                        .padding(.top, 4)

                    if isLoading && movies.isEmpty {
                        MovieGridSkeletonView(count: 8)
                    } else if let errorMessage, movies.isEmpty {
                        errorStateView(message: errorMessage)
                    } else {
                        // 2. Compact Continue Watching Strip (Only when non-empty)
                        if !store.continueWatching.isEmpty {
                            continueWatchingSection
                            Divider()
                                .padding(.horizontal, AppDesign.horizontalPadding)
                        }

                        // 3. Uniform 2-Column 16:9 Grid
                        if !movies.isEmpty {
                            LazyVGrid(columns: gridColumns, spacing: 18) {
                                ForEach(Array(movies.enumerated()), id: \.element.id) { index, movie in
                                    let tid = "home-\(selectedCategory.slug)-\(movie.url)"
                                    MovieCardView(
                                        movie: movie,
                                        transitionID: tid,
                                        namespace: zoomNamespace
                                    ) { dest in
                                        path.append(dest)
                                    }
                                    .onAppear {
                                        if index >= movies.count - 4 {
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
                .padding(.bottom, 28)
            }
            .scrollIndicators(.hidden)
            .scrollEdgeEffectStyle(.soft, for: .all)
            .background(CinemaAmbientBackground(theme: store.theme))
            .refreshable {
                HapticEngine.impact(.light)
                await fetchCategory(selectedCategory, page: 1, isRefresh: true)
            }
            .navigationTitle("Trang chủ")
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
            .alert("Xóa đang xem", isPresented: $showClearContinueAlert) {
                Button("Hủy", role: .cancel) {}
                Button("Xóa tất cả", role: .destructive) {
                    withAnimation(.snappy) {
                        store.clearContinueWatching()
                    }
                }
            } message: {
                Text("Bạn có chắc muốn xóa danh sách đang xem dở không?")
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

    // MARK: - Monochrome Native Category Strip

    private var categoryFilterBar: some View {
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
                            .font(.subheadline.weight(isSelected ? .semibold : .regular))
                            .foregroundStyle(
                                isSelected
                                    ? (colorScheme == .dark ? Color.black : Color.white)
                                    : Color.primary
                            )
                            .padding(.horizontal, 14)
                            .padding(.vertical, 7)
                            .background(
                                isSelected
                                    ? Color.primary
                                    : Color(uiColor: .secondarySystemFill),
                                in: Capsule()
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

    // MARK: - Compact Continue Watching Section

    private var continueWatchingSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeaderView(
                title: "Đang xem",
                actionTitle: store.continueWatching.count > 1 ? "Xóa" : nil,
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

    // MARK: - Error State

    private func errorStateView(message: String) -> some View {
        ContentUnavailableView {
            Label("Không thể tải dữ liệu", systemImage: "wifi.exclamationmark")
        } description: {
            Text(message)
        } actions: {
            Button("Thử lại") {
                Task { await fetchCategory(selectedCategory, page: 1, isRefresh: false) }
            }
            .buttonStyle(.borderedProminent)
            .buttonBorderShape(.capsule)
            .tint(store.accentColor)

            Button("Cài đặt máy chủ") {
                store.selectedTab = .settings
            }
            .buttonStyle(.bordered)
            .buttonBorderShape(.capsule)
        }
        .padding(.top, 56)
    }

    // MARK: - Data Fetching

    private func fetchCategory(_ category: SiteCategory, page: Int, isRefresh: Bool) async {
        if page == 1 && !isRefresh {
            if movies.isEmpty {
                isLoading = true
            }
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
