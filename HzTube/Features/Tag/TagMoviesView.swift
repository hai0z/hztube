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

    private var displayTitle: String {
        let base = resolvedName.isEmpty ? tagName : resolvedName
        return base.hasPrefix("#") ? base : "#\(base)"
    }

    var body: some View {
        Group {
            if isLoading && movies.isEmpty {
                ScrollView {
                    MovieGridSkeletonView(count: 8)
                        .padding(.top, 16)
                }
            } else if movies.isEmpty {
                ContentUnavailableView(
                    "Chưa có video nào",
                    systemImage: "film.stack",
                    description: Text("Không tìm thấy video nào thuộc thẻ \(displayTitle).")
                )
            } else {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 16) {
                        HStack(spacing: 8) {
                            Image(systemName: "tag.fill")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(store.accentColor)
                            Text("Trang \(currentPage) / \(max(totalPages, 1)) • \(movies.count) video")
                                .font(.footnote.weight(.medium))
                                .foregroundStyle(.secondary)
                        }
                        .padding(.horizontal, AppDesign.horizontalPadding)

                        LazyVGrid(columns: gridColumns, spacing: 16) {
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
                                    .padding(.vertical, 16)
                                Spacer()
                            }
                        }
                    }
                    .padding(.vertical, 12)
                }
                .scrollIndicators(.hidden)
                .scrollEdgeEffectStyle(.soft, for: .all)
                .refreshable {
                    HapticEngine.impact(.light)
                    await fetchTag(page: 1, isRefresh: true)
                }
            }
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle(displayTitle)
        .navigationBarTitleDisplayMode(.large)
        .task(id: tagSlug) {
            resolvedName = tagName
            await fetchTag(page: 1, isRefresh: false)
        }
    }

    private func fetchTag(page: Int, isRefresh: Bool) async {
        if page == 1 && !isRefresh {
            isLoading = true
        }
        do {
            let result = try await JavHDzService.shared.crawlTag(tagSlug: tagSlug, page: page)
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
        } catch {
            // Keep existing items if any
        }
        isLoading = false
        isLoadingMore = false
    }

    private func loadMore() async {
        guard !isLoading, !isLoadingMore, currentPage < totalPages else { return }
        isLoadingMore = true
        await fetchTag(page: currentPage + 1, isRefresh: false)
    }
}
