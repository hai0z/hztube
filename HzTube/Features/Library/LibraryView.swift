import SwiftUI

private enum LibrarySegment: String, CaseIterable, Identifiable {
    case continueWatching = "continue"
    case favorites = "favorites"
    case history = "history"

    var id: String { rawValue }

    var sectionTitle: String {
        switch self {
        case .continueWatching: return "Đang xem dở"
        case .favorites: return "Phim yêu thích"
        case .history: return "Lịch sử đã xem"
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
            return "Tiến trình xem sẽ tự động lưu lại để bạn xem tiếp bất cứ lúc nào."
        case .favorites:
            return "Chạm biểu tượng + trên phim để lưu vào bộ sưu tập cá nhân."
        case .history:
            return "Các video bạn đã mở xem sẽ hiển thị tại đây."
        }
    }
}

private enum LibraryDisplayMode: String {
    case grid
    case list
}

struct LibraryView: View {
    @Environment(AppStore.self) private var store
    @Namespace private var zoomNamespace

    @State private var path = NavigationPath()
    @State private var activeSegment: LibrarySegment = .continueWatching
    @State private var displayMode: LibraryDisplayMode = .grid
    @State private var clearTarget: LibrarySegment?

    private let gridColumns = [
        GridItem(.flexible(), spacing: 14),
        GridItem(.flexible(), spacing: 14)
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
                if displayMode == .grid {
                    gridLibraryContent
                } else {
                    listLibraryContent
                }
            }
            .navigationTitle("Thư viện")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItemGroup(placement: .topBarTrailing) {
                    Button {
                        HapticEngine.selection()
                        withAnimation(.snappy) {
                            displayMode = displayMode == .grid ? .list : .grid
                        }
                    } label: {
                        Image(systemName: displayMode == .grid ? "list.bullet" : "square.grid.2x2")
                    }
                    .accessibilityLabel(displayMode == .grid ? "Chuyển sang danh sách" : "Chuyển sang lưới")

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
                                    Label("Xóa yêu thích (\(store.favorites.count))", systemImage: "heart.slash")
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

    // MARK: - Infuse 8 Style Poster Grid Mode

    private var gridLibraryContent: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 22) {
                libraryStatGrid
                    .padding(.horizontal, AppDesign.horizontalPadding)

                VStack(alignment: .leading, spacing: 14) {
                    SectionHeaderView(
                        title: activeSegment.sectionTitle,
                        subtitle: "\(currentMovies.count) video"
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
            .padding(.bottom, 32)
        }
        .scrollIndicators(.hidden)
        .scrollEdgeEffectStyle(.soft, for: .all)
        .background(CinemaAmbientBackground(theme: store.theme))
    }

    // MARK: - Native Inset-Grouped List Mode (Dual Swipe Actions)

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

    private var emptySegmentCard: some View {
        ContentUnavailableView {
            Label(activeSegment.emptyTitle, systemImage: activeSegment.emptySymbol)
        } description: {
            Text(activeSegment.emptyDescription)
        } actions: {
            Button {
                HapticEngine.selection()
                store.selectedTab = .explore
            } label: {
                Label("Khám phá ngay", systemImage: "safari")
            }
            .buttonStyle(.glassProminent)
            .tint(store.accentColor)
        }
    }

    private var clearTargetTitle: String {
        switch clearTarget {
        case .continueWatching: return "Xóa danh sách đang xem"
        case .favorites: return "Xóa danh sách yêu thích"
        case .history: return "Xóa lịch sử đã xem"
        case nil: return ""
        }
    }

    // MARK: - 2x2 Apple Reminders Stat Tiles

    private var libraryStatGrid: some View {
        VStack(spacing: 11) {
            HStack(spacing: 11) {
                segmentTile(
                    segment: .continueWatching,
                    icon: "play.fill",
                    title: "Đang xem",
                    count: store.continueWatching.count,
                    subtitle: "Video xem dở",
                    tint: store.accentColor
                )
                segmentTile(
                    segment: .favorites,
                    icon: "heart.fill",
                    title: "Yêu thích",
                    count: store.favorites.count,
                    subtitle: "Bộ sưu tập",
                    tint: AppDesign.heartPink
                )
            }

            HStack(spacing: 11) {
                segmentTile(
                    segment: .history,
                    icon: "clock.fill",
                    title: "Lịch sử",
                    count: store.history.count,
                    subtitle: "Xem gần đây",
                    tint: AppDesign.vietsubGold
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
            withAnimation(.spring(response: 0.3, dampingFraction: 0.82)) {
                activeSegment = segment
            }
        } label: {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .center) {
                    Image(systemName: icon)
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(selected ? tint : Color.white)
                        .frame(width: 32, height: 32)
                        .background(selected ? Color.white : tint)
                        .clipShape(Circle())

                    Spacer()

                    Text("\(count)")
                        .font(.system(size: 28, weight: .bold, design: .rounded).monospacedDigit())
                        .foregroundStyle(selected ? Color.white : Color.primary)
                        .contentTransition(.numericText())
                        .animation(.snappy, value: count)
                }

                VStack(alignment: .leading, spacing: 2) {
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
            .padding(14)
            .frame(maxWidth: .infinity, minHeight: 102, alignment: .leading)
            .background(
                selected
                    ? AnyShapeStyle(tint.gradient)
                    : AnyShapeStyle(Color(uiColor: .secondarySystemGroupedBackground))
            )
            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
            .shadow(color: selected ? tint.opacity(0.28) : Color.clear, radius: 10, y: 4)
        }
        .buttonStyle(.plain)
    }

    private var incognitoStatusTile: some View {
        let active = store.isIncognito
        return Button {
            withAnimation(.spring(response: 0.3, dampingFraction: 0.82)) {
                store.toggleIncognito()
            }
        } label: {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .center) {
                    Image(systemName: active ? "eye.slash.fill" : "eyeglasses")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(active ? AppDesign.incognitoPurple : Color.white)
                        .frame(width: 32, height: 32)
                        .background(active ? Color.white : AppDesign.incognitoPurple)
                        .clipShape(Circle())
                        .symbolEffect(.bounce, value: active)

                    Spacer()

                    Text(active ? "BẬT" : "TẮT")
                        .font(.system(size: 16, weight: .bold, design: .rounded))
                        .foregroundStyle(active ? Color.white : Color.secondary)
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text("Ẩn danh")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(active ? Color.white : Color.primary)
                        .lineLimit(1)

                    Text(active ? "Không lưu lịch sử" : "Chạm để bật nhanh")
                        .font(.caption)
                        .foregroundStyle(active ? Color.white.opacity(0.82) : Color.secondary)
                        .lineLimit(1)
                }
            }
            .padding(14)
            .frame(maxWidth: .infinity, minHeight: 102, alignment: .leading)
            .background(
                active
                    ? AnyShapeStyle(AppDesign.incognitoPurple.gradient)
                    : AnyShapeStyle(Color(uiColor: .secondarySystemGroupedBackground))
            )
            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
            .shadow(color: active ? AppDesign.incognitoPurple.opacity(0.28) : Color.clear, radius: 10, y: 4)
        }
        .buttonStyle(.plain)
    }

    // MARK: - Apple Native Media Row with Faded Trailing Poster + Dual Swipe Actions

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
                    Color.clear
                        .frame(width: 96, height: 54)
                        .overlay {
                            CachedAsyncImage(urlString: movie.thumbnail, contentMode: .fill, maxPixelSize: 320)
                        }
                        .clipped()

                    if let progress {
                        LightweightProgressBar(progress: progress.clampedProgress, tint: store.accentColor)
                    }
                }
                .frame(width: 96, height: 54)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .stroke(Color.white.opacity(0.10), lineWidth: 0.5)
                )

                VStack(alignment: .leading, spacing: 4) {
                    Text(movie.title)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.primary)
                        .lineLimit(2)

                    HStack(spacing: 6) {
                        if let code = movie.code, !code.isEmpty {
                            Text(code.uppercased())
                                .font(.caption2.weight(.semibold).monospacedDigit())
                                .foregroundStyle(store.accentColor)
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
            .padding(.vertical, 3)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .matchedTransitionSource(id: tid, in: zoomNamespace)
        .listRowBackground(
            ZStack(alignment: .trailing) {
                Color(uiColor: .secondarySystemGroupedBackground)
                if let thumb = movie.thumbnail, !thumb.isEmpty {
                    Color.clear
                        .frame(width: 180)
                        .overlay {
                            CachedAsyncImage(urlString: thumb, contentMode: .fill, maxPixelSize: 320)
                                .opacity(0.18)
                        }
                        .clipped()
                        .overlay(
                            LinearGradient(
                                stops: [
                                    .init(color: Color(uiColor: .secondarySystemGroupedBackground), location: 0.0),
                                    .init(color: Color(uiColor: .secondarySystemGroupedBackground).opacity(0.55), location: 0.42),
                                    .init(color: Color.clear, location: 0.90)
                                ],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                }
            }
        )
        .swipeActions(edge: .leading, allowsFullSwipe: true) {
            Button {
                withAnimation(.snappy) {
                    _ = store.toggleFavorite(movie)
                }
            } label: {
                Label(isFav ? "Bỏ thích" : "Yêu thích", systemImage: isFav ? "heart.slash.fill" : "heart.fill")
            }
            .tint(AppDesign.heartPink)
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
        .contextMenu {
            Button {
                path.append(destination)
            } label: {
                Label("Xem ngay", systemImage: "play.fill")
            }

            Button {
                _ = store.toggleFavorite(movie)
            } label: {
                Label(isFav ? "Bỏ yêu thích" : "Lưu yêu thích", systemImage: isFav ? "heart.slash" : "heart.fill")
            }

            if let shareURL = URL(string: movie.url) {
                ShareLink(item: shareURL, subject: Text(movie.title)) {
                    Label("Chia sẻ", systemImage: "square.and.arrow.up")
                }
            }
        }
    }
}
