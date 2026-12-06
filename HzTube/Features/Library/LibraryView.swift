import SwiftUI

private enum LibrarySegment: String, CaseIterable, Identifiable {
    case continueWatching = "continue"
    case favorites = "favorites"
    case history = "history"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .continueWatching: return "Đang xem"
        case .favorites: return "Yêu thích"
        case .history: return "Đã xem"
        }
    }

    var symbol: String {
        switch self {
        case .continueWatching: return "play.circle.fill"
        case .favorites: return "heart.fill"
        case .history: return "clock.fill"
        }
    }

    var emptySymbol: String {
        switch self {
        case .continueWatching: return "play.circle"
        case .favorites: return "heart.slash"
        case .history: return "clock"
        }
    }

    var emptyTitle: String {
        switch self {
        case .continueWatching: return "Chưa có phim đang xem dở"
        case .favorites: return "Chưa có phim yêu thích"
        case .history: return "Chưa có lịch sử phát"
        }
    }

    var emptyDescription: String {
        switch self {
        case .continueWatching:
            return "Khi bạn xem bất kỳ video nào, tiến trình phát sẽ được tự động ghi nhớ tại đây để bạn xem tiếp bất cứ lúc nào."
        case .favorites:
            return "Nhấn nút 'Yêu thích' khi xem bất kỳ video nào để thêm vào bộ sưu tập cá nhân của bạn."
        case .history:
            return "Các bộ phim bạn đã xem sẽ được tự động lưu lại tại đây để tiếp tục theo dõi thuận tiện."
        }
    }
}

struct LibraryView: View {
    @Environment(AppStore.self) private var store
    @Namespace private var zoomNamespace
    @Namespace private var segmentNamespace

    @State private var path = NavigationPath()
    @State private var activeSegment: LibrarySegment = .continueWatching
    @State private var showClearAlert = false

    private let gridColumns = [
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12)
    ]

    private var currentMovies: [Movie] {
        switch activeSegment {
        case .continueWatching:
            return store.continueWatching.map(\.movie)
        case .favorites:
            return store.favorites
        case .history:
            return store.history
        }
    }

    private func count(for segment: LibrarySegment) -> Int {
        switch segment {
        case .continueWatching: return store.continueWatching.count
        case .favorites: return store.favorites.count
        case .history: return store.history.count
        }
    }

    private var statusSummary: String {
        switch activeSegment {
        case .continueWatching: return "Đang có \(store.continueWatching.count) video xem dở"
        case .favorites: return "Đang lưu \(store.favorites.count) video yêu thích"
        case .history: return "Đã xem \(store.history.count) video gần đây"
        }
    }

    var body: some View {
        NavigationStack(path: $path) {
            VStack(spacing: 0) {
                // Liquid Glass Morphing Segmented Switcher
                liquidGlassSegmentControl
                    .padding(.horizontal, AppDesign.horizontalPadding)
                    .padding(.top, 6)
                    .padding(.bottom, 12)

                if currentMovies.isEmpty {
                    ContentUnavailableView {
                        Label(activeSegment.emptyTitle, systemImage: activeSegment.emptySymbol)
                    } description: {
                        Text(activeSegment.emptyDescription)
                    } actions: {
                        Button {
                            HapticEngine.selection()
                            store.selectedTab = .explore
                        } label: {
                            Label("Khám phá phim ngay", systemImage: "safari.fill")
                        }
                        .buttonStyle(.glassProminent)
                        .tint(store.accentColor)
                    }
                    .frame(maxHeight: .infinity)
                } else {
                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: 14) {
                            // Sub-bar: Status & Clear Action
                            HStack {
                                Text(statusSummary)
                                    .font(.footnote.weight(.semibold))
                                    .foregroundStyle(.secondary)

                                Spacer()

                                if activeSegment != .favorites {
                                    Button {
                                        HapticEngine.notification(.warning)
                                        showClearAlert = true
                                    } label: {
                                        Label(
                                            activeSegment == .continueWatching ? "Xóa danh sách" : "Xóa lịch sử",
                                            systemImage: "trash"
                                        )
                                        .font(.caption.weight(.bold))
                                        .foregroundStyle(store.accentColor)
                                        .padding(.horizontal, 11)
                                        .padding(.vertical, 6)
                                        .glassEffect(.regular.interactive(), in: Capsule())
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                            .padding(.horizontal, AppDesign.horizontalPadding)

                            LazyVGrid(columns: gridColumns, spacing: 16) {
                                ForEach(currentMovies) { movie in
                                    let tid = "library-\(activeSegment.rawValue)-\(movie.url)"
                                    MovieCardView(
                                        movie: movie,
                                        transitionID: tid,
                                        namespace: zoomNamespace
                                    ) { dest in
                                        path.append(dest)
                                    }
                                }
                            }
                            .padding(.horizontal, AppDesign.horizontalPadding)
                        }
                        .padding(.top, 4)
                        .padding(.bottom, 32)
                    }
                    .scrollIndicators(.hidden)
                    .scrollEdgeEffectStyle(.soft, for: .all)
                }
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Thư viện")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    IncognitoToolbarButton(showLabel: true)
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
            .alert(
                activeSegment == .continueWatching ? "Xóa tiến trình xem" : "Xóa lịch sử xem",
                isPresented: $showClearAlert
            ) {
                Button("Hủy", role: .cancel) {}
                Button("Xóa tất cả", role: .destructive) {
                    withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                        if activeSegment == .continueWatching {
                            store.clearContinueWatching()
                        } else {
                            store.clearHistory()
                        }
                    }
                }
            } message: {
                Text(
                    activeSegment == .continueWatching
                        ? "Bạn có chắc chắn muốn xóa toàn bộ danh sách đang xem dở không?"
                        : "Bạn có chắc chắn muốn xóa toàn bộ lịch sử xem không?"
                )
            }
        }
    }

    // MARK: - Liquid Glass Segment Control

    private var liquidGlassSegmentControl: some View {
        GlassEffectContainer(spacing: 6) {
            HStack(spacing: 6) {
                ForEach(LibrarySegment.allCases) { segment in
                    let isSelected = activeSegment == segment
                    let itemCount = count(for: segment)

                    Button {
                        guard activeSegment != segment else { return }
                        HapticEngine.selection()
                        withAnimation(.spring(response: 0.38, dampingFraction: 0.78)) {
                            activeSegment = segment
                        }
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: segment.symbol)
                                .font(.caption.weight(.bold))
                            Text(segment.title)
                                .font(.caption.weight(isSelected ? .bold : .semibold))
                                .lineLimit(1)
                            Text("\(itemCount)")
                                .font(.system(size: 10, weight: .heavy, design: .rounded))
                                .contentTransition(.numericText())
                                .padding(.horizontal, 5.5)
                                .padding(.vertical, 1.5)
                                .background(
                                    isSelected ? Color.white.opacity(0.24) : store.accentColor.opacity(0.16),
                                    in: Capsule()
                                )
                                .foregroundStyle(isSelected ? Color.white : store.accentColor)
                        }
                        .foregroundStyle(isSelected ? Color.white : Color.primary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .padding(.horizontal, 6)
                        .glassEffect(
                            isSelected
                                ? Glass.regular.tint(store.accentColor).interactive()
                                : Glass.regular.interactive(),
                            in: Capsule()
                        )
                        .glassEffectID(segment.rawValue, in: segmentNamespace)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}
