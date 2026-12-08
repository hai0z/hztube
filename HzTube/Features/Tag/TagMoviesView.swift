import SwiftUI

struct TagMoviesView: View {
    let tagName: String
    let tagSlug: String
    let namespace: Namespace.ID
    let onSelectMovie: (MovieDestination) -> Void

    @Environment(AppStore.self) private var store

    @State private var movies: [Movie] = []
    @State private var resolvedName: String = ""
    @State private var currentPage = 1
    @State private var totalPages = 1
    @State private var isLoading = true
    @State private var isLoadingMore = false

    private let gridColumns = [
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12)
    ]

    private var cleanTitle: String {
        let base = resolvedName.isEmpty ? tagName : resolvedName
        return base.hasPrefix("#") ? String(base.dropFirst()) : base
    }

    var body: some View {
        Group {
            if isLoading && movies.isEmpty {
                ScrollView {
                    MovieGridSkeletonView(count: 8)
                        .padding(.top, 8)
                }
            } else if movies.isEmpty {
                ContentUnavailableView(
                    "Chưa có video nào",
                    systemImage: "film.stack",
                    description: Text("Không tìm thấy video thuộc \"\(cleanTitle)\".")
                )
            } else {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 14) {
                        Text("\(movies.count)+ video · Trang \(currentPage) / \(max(totalPages, 1))")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, AppDesign.horizontalPadding)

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
                    .padding(.top, 4)
                    .padding(.bottom, 28)
                }
                .scrollIndicators(.hidden)
                .scrollEdgeEffectStyle(.soft, for: .all)
                .refreshable {
                    HapticEngine.impact(.light)
                    await fetchTag(page: 1, isRefresh: true)
                }
            }
        }
        .background(CinemaAmbientBackground(theme: store.theme))
        .navigationTitle(cleanTitle)
        .navigationBarTitleDisplayMode(.large)
        .task(id: tagSlug) {
            resolvedName = tagName
            await fetchTag(page: 1, isRefresh: false)
        }
    }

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
