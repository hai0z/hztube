import SwiftUI

private enum LibrarySegment: String, CaseIterable, Identifiable {
    case continueWatching = "continue"
    case favorites = "favorites"
    case history = "history"

    var id: String { rawValue }

    var sectionTitle: String {
        switch self {
        case .continueWatching: return "Đang xem"
        case .favorites: return "Đã lưu"
        case .history: return "Lịch sử"
        }
    }

    var emptySymbol: String {
        switch self {
        case .continueWatching: return "play.circle"
        case .favorites: return "bookmark.slash"
        case .history: return "clock"
        }
    }

    var emptyTitle: String {
        switch self {
        case .continueWatching: return "Chưa có video đang xem"
        case .favorites: return "Chưa có video đã lưu"
        case .history: return "Chưa có lịch sử xem"
        }
    }

    var emptyDescription: String {
        switch self {
        case .continueWatching:
            return "Tiến trình xem sẽ tự động lưu lại để bạn mở tiếp."
        case .favorites:
            return "Các video bạn lưu sẽ hiển thị tại đây."
        case .history:
            return "Các video bạn đã mở xem sẽ hiển thị tại đây."
        }
    }
}

private enum LibraryDisplayMode: String {
    case list
    case grid
}

struct LibraryView: View {
    @Environment(AppStore.self) private var store
    @Namespace private var zoomNamespace

    @State private var path = NavigationPath()
    @State private var activeSegment: LibrarySegment = .continueWatching
    @State private var displayMode: LibraryDisplayMode = .list
    @State private var clearTarget: LibrarySegment?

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

    var body: some View {
        NavigationStack(path: $path) {
            Group {
                if displayMode == .list {
                    listLibraryContent
                } else {
                    gridLibraryContent
                }
            }
            .navigationTitle("Thư viện")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItemGroup(placement: .topBarTrailing) {
                    Button {
                        HapticEngine.selection()
                        withAnimation(.snappy) {
                            displayMode = displayMode == .list ? .grid : .list
                        }
                    } label: {
                        Image(systemName: displayMode == .list ? "square.grid.2x2" : "list.bullet")
                    }

                    if !store.continueWatching.isEmpty || !store.history.isEmpty || !store.favorites.isEmpty {
                        Menu {
                            if !store.continueWatching.isEmpty {
                                Button(role: .destructive) {
                                    HapticEngine.notification(.warning)
                                    clearTarget = .continueWatching
                                } label: {
                                    Label("Xóa đang xem (\(store.continueWatching.count))", systemImage: "play.slash")
                                }
                            }
                            if !store.history.isEmpty {
                                Button(role: .destructive) {
                                    HapticEngine.notification(.warning)
                                    clearTarget = .history
                                } label: {
                                    Label("Xóa lịch sử (\(store.history.count))", systemImage: "clock.arrow.circlepath")
                                }
                            }
                            if !store.favorites.isEmpty {
                                Button(role: .destructive) {
                                    HapticEngine.notification(.warning)
                                    clearTarget = .favorites
                                } label: {
                                    Label("Xóa đã lưu (\(store.favorites.count))", systemImage: "bookmark.slash")
                                }
                            }
                        } label: {
                            Image(systemName: "ellipsis.circle")
                        }
                    }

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
            .alert(
                clearTargetTitle,
                isPresented: Binding(
                    get: { clearTarget != nil },
                    set: { if !$0 { clearTarget = nil } }
                )
            ) {
                Button("Hủy", role: .cancel) { clearTarget = nil }
                Button("Xóa tất cả", role: .destructive) {
                    guard let target = clearTarget else { return }
                    withAnimation(.snappy) {
                        switch target {
                        case .continueWatching: store.clearContinueWatching()
                        case .favorites: store.clearFavorites()
                        case .history: store.clearHistory()
                        }
                    }
                    clearTarget = nil
                }
            } message: {
                Text("Thao tác này không thể hoàn tác. Bạn có chắc muốn tiếp tục?")
            }
        }
    }

    // MARK: - Clean Native Inset-Grouped List (LoL Tracker / Apple Files Style)

    private var listLibraryContent: some View {
        List {
            Section {
                libraryStatGrid
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
            }

            Section {
                if currentMovies.isEmpty {
                    emptySegmentCard
                        .listRowBackground(Color.clear)
                } else {
                    ForEach(currentMovies) { movie in
                        libraryRow(for: movie)
                    }
                }
            } header: {
                HStack {
                    Text(activeSegment.sectionTitle)
                    Spacer()
                    Text("\(currentMovies.count)")
                        .monospacedDigit()
                        .contentTransition(.numericText())
                }
            }
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .background(CinemaAmbientBackground(theme: store.theme, style: .grouped))
        .scrollEdgeEffectStyle(.soft, for: .all)
    }

    // MARK: - Uniform 2-Column Grid Mode

    private var gridLibraryContent: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 20) {
                libraryStatGrid
                    .padding(.horizontal, AppDesign.horizontalPadding)

                VStack(alignment: .leading, spacing: 14) {
                    SectionHeaderView(
                        title: activeSegment.sectionTitle,
                        subtitle: "\(currentMovies.count)"
                    )

                    if currentMovies.isEmpty {
                        emptySegmentCard
                            .padding(.top, 16)
                    } else {
                        LazyVGrid(columns: gridColumns, spacing: 18) {
                            ForEach(currentMovies) { movie in
                                let tid = "library-grid-\(activeSegment.rawValue)-\(movie.url)"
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
                }
            }
            .padding(.top, 8)
            .padding(.bottom, 28)
        }
        .scrollIndicators(.hidden)
        .scrollEdgeEffectStyle(.soft, for: .all)
        .background(CinemaAmbientBackground(theme: store.theme, style: .grouped))
    }

    private var emptySegmentCard: some View {
        ContentUnavailableView {
            Label(activeSegment.emptyTitle, systemImage: activeSegment.emptySymbol)
        } description: {
            Text(activeSegment.emptyDescription)
        } actions: {
            Button("Khám phá") {
                HapticEngine.selection()
                store.selectedTab = .explore
            }
            .buttonStyle(.borderedProminent)
            .buttonBorderShape(.capsule)
            .tint(store.accentColor)
        }
    }

    private var clearTargetTitle: String {
        switch clearTarget {
        case .continueWatching: return "Xóa danh sách đang xem"
        case .favorites: return "Xóa danh sách đã lưu"
        case .history: return "Xóa lịch sử xem"
        case nil: return ""
        }
    }

    // MARK: - Flat Clean Apple Reminders 2x2 Tiles (Exact LoL Tracker RadarPanelView Pattern)

    private var libraryStatGrid: some View {
        VStack(spacing: 10) {
            HStack(spacing: 10) {
                segmentTile(
                    segment: .continueWatching,
                    icon: "play.fill",
                    title: "Đang xem",
                    count: store.continueWatching.count,
                    subtitle: "Xem dở",
                    tint: store.accentColor
                )
                segmentTile(
                    segment: .favorites,
                    icon: "bookmark.fill",
                    title: "Đã lưu",
                    count: store.favorites.count,
                    subtitle: "Bộ sưu tập",
                    tint: Color(hex: "FF9F0A")
                )
            }

            HStack(spacing: 10) {
                segmentTile(
                    segment: .history,
                    icon: "clock.fill",
                    title: "Lịch sử",
                    count: store.history.count,
                    subtitle: "Gần đây",
                    tint: Color(hex: "8E8E93")
                )
                incognitoStatusTile
            }
        }
    }

    private func segmentTile(
        segment: LibrarySegment,
        icon: String,
        title: String,
        count: Int,
        subtitle: String,
        tint: Color
    ) -> some View {
        let selected = activeSegment == segment
        return Button {
            HapticEngine.selection()
            withAnimation(.spring(response: 0.28, dampingFraction: 0.84)) {
                activeSegment = segment
            }
        } label: {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .center) {
                    Image(systemName: icon)
                        .font(.system(size: 13.5, weight: .bold))
                        .foregroundStyle(selected ? tint : Color.white)
                        .frame(width: 30, height: 30)
                        .background(selected ? Color.white : tint)
                        .clipShape(Circle())

                    Spacer()

                    Text("\(count)")
                        .font(.system(size: 26, weight: .bold, design: .rounded).monospacedDigit())
                        .foregroundStyle(selected ? Color.white : Color.primary)
                        .contentTransition(.numericText())
                        .animation(.snappy, value: count)
                }

                VStack(alignment: .leading, spacing: 1) {
                    Text(title)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(selected ? Color.white : Color.primary)
                        .lineLimit(1)

                    Text(subtitle)
                        .font(.caption)
                        .foregroundStyle(selected ? Color.white.opacity(0.82) : Color.secondary)
                        .lineLimit(1)
                }
            }
            .padding(13)
            .frame(maxWidth: .infinity, minHeight: 96, alignment: .leading)
            .background(selected ? tint : Color(uiColor: .secondarySystemGroupedBackground))
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    private var incognitoStatusTile: some View {
        let active = store.isIncognito
        return Button {
            withAnimation(.spring(response: 0.28, dampingFraction: 0.84)) {
                store.toggleIncognito()
            }
        } label: {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .center) {
                    Image(systemName: active ? "eye.slash.fill" : "eyeglasses")
                        .font(.system(size: 13.5, weight: .bold))
                        .foregroundStyle(active ? AppDesign.incognitoPurple : Color.white)
                        .frame(width: 30, height: 30)
                        .background(active ? Color.white : AppDesign.incognitoPurple)
                        .clipShape(Circle())

                    Spacer()

                    Text(active ? "BẬT" : "TẮT")
                        .font(.system(size: 15, weight: .bold, design: .rounded))
                        .foregroundStyle(active ? Color.white : Color.secondary)
                }

                VStack(alignment: .leading, spacing: 1) {
                    Text("Ẩn danh")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(active ? Color.white : Color.primary)
                        .lineLimit(1)

                    Text(active ? "Không lưu lịch sử" : "Chạm để bật")
                        .font(.caption)
                        .foregroundStyle(active ? Color.white.opacity(0.82) : Color.secondary)
                        .lineLimit(1)
                }
            }
            .padding(13)
            .frame(maxWidth: .infinity, minHeight: 96, alignment: .leading)
            .background(active ? AppDesign.incognitoPurple : Color(uiColor: .secondarySystemGroupedBackground))
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    // MARK: - Clean Native Row (Zero Noisy Background Poster Smear)

    private func libraryRow(for movie: Movie) -> some View {
        let tid = "library-\(activeSegment.rawValue)-\(movie.url)"
        let destination = MovieDestination(movie: movie, transitionID: tid)
        let progress = store.watchProgress(for: movie.url)
        let isFav = store.isFavorite(movie.url)

        return Button {
            HapticEngine.selection()
            path.append(destination)
        } label: {
            HStack(spacing: 12) {
                ZStack(alignment: .bottom) {
                    Color(uiColor: .tertiarySystemFill)
                        .frame(width: 96, height: 54)
                        .overlay {
                            CachedAsyncImage(urlString: movie.thumbnail, contentMode: .fill, maxPixelSize: 320)
                        }
                        .clipped()

                    if let progress {
                        LightweightProgressBar(progress: progress.clampedProgress, tint: store.accentColor, height: 2.5)
                    }
                }
                .frame(width: 96, height: 54)
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))

                VStack(alignment: .leading, spacing: 3) {
                    Text(movie.title)
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.primary)
                        .lineLimit(2)

                    HStack(spacing: 5) {
                        if let code = movie.code, !code.isEmpty {
                            Text(code.uppercased())
                                .font(.caption2.weight(.medium).monospacedDigit())
                                .foregroundStyle(.secondary)
                        }
                        if let progress {
                            Text("· \(progress.remainingText)")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        } else if let view = movie.view, !view.isEmpty {
                            Text("· \(view)")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .lineLimit(1)
                }

                Spacer(minLength: 4)

                Image(systemName: "chevron.right")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.tertiary)
            }
            .padding(.vertical, 2)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .matchedTransitionSource(id: tid, in: zoomNamespace)
        .swipeActions(edge: .leading, allowsFullSwipe: true) {
            Button {
                withAnimation(.snappy) {
                    _ = store.toggleFavorite(movie)
                }
            } label: {
                Label(isFav ? "Bỏ lưu" : "Lưu", systemImage: isFav ? "bookmark.slash.fill" : "bookmark.fill")
            }
            .tint(store.accentColor)
        }
        .swipeActions(edge: .trailing, allowsFullSwipe: true) {
            Button(role: .destructive) {
                withAnimation(.snappy) {
                    switch activeSegment {
                    case .continueWatching:
                        store.removeContinueWatching(movieURL: movie.url)
                    case .favorites:
                        _ = store.toggleFavorite(movie)
                    case .history:
                        store.removeFromHistory(movieURL: movie.url)
                    }
                }
            } label: {
                Label("Xóa", systemImage: "trash")
            }
        }
    }
}
