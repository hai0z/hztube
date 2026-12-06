import SwiftUI

struct TagMoviesView: View {
    let tagName: String
    let tagSlug: String
    let namespace: Namespace.ID
    let onSelectMovie: (MovieDestination) -> Void

    @Environment(AppStore.self) private var store
    @Environment(\.colorScheme) private var colorScheme

    @State private var movies: [Movie] = []
    @State private var resolvedName: String = ""
    @State private var currentPage = 1
    @State private var totalPages = 1
    @State private var isLoading = true
    @State private var isLoadingMore = false

    private let gridColumns = [
        GridItem(.flexible(), spacing: 14),
        GridItem(.flexible(), spacing: 14)
    ]

    private var cleanName: String {
        let base = resolvedName.isEmpty ? tagName : resolvedName
        return base.hasPrefix("#") ? String(base.dropFirst()) : base
    }

    private var displayTitle: String {
        "#\(cleanName)"
    }

    private var initialLetter: String {
        String(cleanName.prefix(1)).uppercased()
    }

    var body: some View {
        Group {
            if isLoading && movies.isEmpty {
                ScrollView {
                    VStack(spacing: 18) {
                        Rectangle()
                            .fill(Color(uiColor: .secondarySystemBackground))
                            .frame(height: 230)
                            .redacted(reason: .placeholder)

                        MovieGridSkeletonView(count: 8)
                    }
                }
                .ignoresSafeArea(edges: .top)
            } else if movies.isEmpty {
                ContentUnavailableView(
                    "Chưa có video nào",
                    systemImage: "film.stack",
                    description: Text("Không tìm thấy video nào thuộc thẻ \(displayTitle).")
                )
            } else {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 20) {
                        // Apple Music Artist / Collection Full-Bleed Header
                        artistCollectionHeader

                        LazyVGrid(columns: gridColumns, spacing: 18) {
                            ForEach(Array(movies.enumerated()), id: \.element.id) { index, movie in
                                let tid = "tag-\(tagSlug)-\(movie.url)"
                                MovieCardView(
                                    movie: movie,
                                    transitionID: tid,
                                    namespace: namespace,
                                    onOpen: onSelectMovie
                                )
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
                    .padding(.bottom, 32)
                }
                .ignoresSafeArea(edges: .top)
                .scrollIndicators(.hidden)
                .scrollEdgeEffectStyle(.soft, for: .bottom)
                .refreshable {
                    HapticEngine.impact(.light)
                    await fetchTag(page: 1, isRefresh: true)
                }
            }
        }
        .background(CinemaAmbientBackground(theme: store.theme))
        .navigationTitle(displayTitle)
        .navigationBarTitleDisplayMode(.inline)
        .task(id: tagSlug) {
            resolvedName = tagName
            await fetchTag(page: 1, isRefresh: false)
        }
    }

    // MARK: - Apple Music Artist-Style Full-Bleed Header

    private var artistCollectionHeader: some View {
        let canvasColor = Color(uiColor: .systemBackground)

        return ZStack(alignment: .bottomLeading) {
            Color.black
                .overlay {
                    if let heroThumb = movies.first?.thumbnail {
                        CachedAsyncImage(urlString: heroThumb, contentMode: .fill, maxPixelSize: 120)
                            .blur(radius: 30)
                            .scaleEffect(1.3)
                            .saturation(1.3)
                    } else {
                        LinearGradient(
                            colors: [store.theme.primary.opacity(0.75), store.theme.bgDeep],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    }
                }
                .overlay(
                    LinearGradient(
                        stops: [
                            .init(color: Color.black.opacity(0.45), location: 0.0),
                            .init(color: Color.black.opacity(0.55), location: 0.55),
                            .init(color: canvasColor, location: 1.0)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .allowsHitTesting(false)

            HStack(alignment: .center, spacing: 14) {
                Text(initialLetter)
                    .font(.system(size: 26, weight: .heavy, design: .rounded))
                    .foregroundStyle(Color.white)
                    .frame(width: 60, height: 60)
                    .background(
                        LinearGradient(
                            colors: [store.theme.primary, store.theme.secondary],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        in: Circle()
                    )
                    .overlay(
                        Circle()
                            .stroke(Color.white.opacity(0.32), lineWidth: 1)
                    )
                    .shadow(color: store.accentColor.opacity(0.4), radius: 10, y: 4)

                VStack(alignment: .leading, spacing: 4) {
                    Text("BỘ SƯU TẬP")
                        .font(.system(size: 10, weight: .heavy))
                        .tracking(0.8)
                        .foregroundStyle(store.theme.secondary)

                    Text(cleanName)
                        .font(.title2.weight(.bold))
                        .foregroundStyle(colorScheme == .dark ? Color.white : Color.primary)
                        .lineLimit(2)

                    Text("\(movies.count)+ video · Trang \(currentPage) / \(max(totalPages, 1))")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.secondary)
                }

                Spacer(minLength: 0)
            }
            .padding(.horizontal, AppDesign.horizontalPadding)
            .padding(.bottom, 16)
            .padding(.top, 108)
        }
        .frame(minHeight: 224)
        .clipped()
    }

    // MARK: - Fetching

    private func fetchTag(page: Int, isRefresh: Bool) async {
        if page == 1 && !isRefresh && movies.isEmpty {
            isLoading = true
        }
        await JavHDzService.shared.setBaseURL(store.currentBaseURL)

        do {
            let result = try await JavHDzService.shared.crawlTag(tagSlug: tagSlug, page: page)
            try Task.checkCancellation()
            if !result.actorName.isEmpty {
                resolvedName = result.actorName
            }
            if page == 1 {
                movies = result.movies
            } else {
                let existing = Set(movies.map(\.url))
                let uniqueNew = result.movies.filter { !existing.contains($0.url) }
                movies.append(contentsOf: uniqueNew)
            }
            currentPage = result.page
            totalPages = result.totalPages
            isLoading = false
            isLoadingMore = false
        } catch is CancellationError {
            return
        } catch let urlError as URLError where urlError.code == .cancelled {
            return
        } catch {
            isLoading = false
            isLoadingMore = false
        }
    }

    private func loadMore() async {
        guard !isLoading, !isLoadingMore, currentPage < totalPages else { return }
        isLoadingMore = true
        await fetchTag(page: currentPage + 1, isRefresh: false)
    }
}
