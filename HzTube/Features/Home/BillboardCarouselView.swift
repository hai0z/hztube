import SwiftUI

struct BillboardCarouselView: View {
    let movies: [Movie]
    let tagLabel: String
    let sectionPrefix: String
    let namespace: Namespace.ID
    let onSelectMovie: (MovieDestination) -> Void

    @Environment(AppStore.self) private var store
    @State private var activeMovieID: String?
    @State private var lastAutoAdvancedID: String?
    @State private var userInteractedAt: Date = .distantPast

    var body: some View {
        if movies.isEmpty {
            EmptyView()
        } else {
            VStack(spacing: 10) {
                ScrollView(.horizontal) {
                    LazyHStack(spacing: 12) {
                        ForEach(movies) { movie in
                            let transitionID = "\(sectionPrefix)-spotlight-\(movie.url)"
                            let destination = MovieDestination(movie: movie, transitionID: transitionID)

                            AppleSpotlightCard(
                                movie: movie,
                                tagLabel: tagLabel,
                                destination: destination,
                                namespace: namespace,
                                onSelect: { onSelectMovie(destination) }
                            )
                            .containerRelativeFrame(.horizontal)
                            .id(movie.id)
                        }
                    }
                    .scrollTargetLayout()
                }
                .contentMargins(.horizontal, AppDesign.horizontalPadding, for: .scrollContent)
                .scrollIndicators(.hidden)
                .scrollTargetBehavior(.viewAligned)
                .scrollPosition(id: $activeMovieID)
                .onChange(of: activeMovieID) { _, newID in
                    if newID != lastAutoAdvancedID {
                        userInteractedAt = Date()
                    }
                }

                // Minimal Apple Page Indicators
                if movies.count > 1 {
                    HStack(spacing: 6) {
                        ForEach(movies) { movie in
                            let isActive = (activeMovieID ?? movies.first?.id) == movie.id
                            Button {
                                HapticEngine.selection()
                                userInteractedAt = Date()
                                withAnimation(.snappy) {
                                    activeMovieID = movie.id
                                }
                            } label: {
                                Capsule()
                                    .fill(isActive ? store.accentColor : Color.secondary.opacity(0.32))
                                    .frame(width: isActive ? 20 : 6, height: 6)
                                    .animation(.snappy, value: isActive)
                            }
                            .buttonStyle(.plain)
                            .padding(.vertical, 4)
                        }
                    }
                }
            }
            .onAppear {
                if activeMovieID == nil {
                    activeMovieID = movies.first?.id
                }
            }
            .onChange(of: movies.map(\.id)) { _, newIDs in
                if let first = newIDs.first, !newIDs.contains(activeMovieID ?? "") {
                    activeMovieID = first
                }
            }
            .task(id: movies.map(\.id)) {
                guard movies.count > 1 else { return }
                while !Task.isCancelled {
                    try? await Task.sleep(for: .seconds(5.0))
                    guard !Task.isCancelled else { break }
                    guard Date().timeIntervalSince(userInteractedAt) > 4.0 else { continue }
                    let currentID = activeMovieID ?? movies.first?.id
                    if let idx = movies.firstIndex(where: { $0.id == currentID }) {
                        let nextID = movies[(idx + 1) % movies.count].id
                        lastAutoAdvancedID = nextID
                        withAnimation(.spring(response: 0.5, dampingFraction: 0.86)) {
                            activeMovieID = nextID
                        }
                    }
                }
            }
        }
    }
}

// MARK: - Apple Spotlight Hero Card (Inspired by LoL Tracker SpotlightCardView)

private struct AppleSpotlightCard: View {
    let movie: Movie
    let tagLabel: String
    let destination: MovieDestination
    let namespace: Namespace.ID
    let onSelect: () -> Void

    @Environment(AppStore.self) private var store
    @Environment(\.colorScheme) private var colorScheme

    private var isFavorite: Bool {
        store.isFavorite(movie.url)
    }

    private var metadataLine: String {
        var parts: [String] = [tagLabel]
        if movie.isVietsub { parts.append("Vietsub") }
        parts.append(movie.resolutionTag)
        if let view = movie.view, !view.isEmpty {
            parts.append("\(view) lượt xem")
        }
        return parts.joined(separator: " · ")
    }

    var body: some View {
        VStack(spacing: 0) {
            // 1. Clean Unobstructed Hero Artwork bleeding smoothly into card surface
            ZStack(alignment: .top) {
                Color.clear
                    .frame(height: 205)
                    .overlay {
                        CachedAsyncImage(urlString: movie.thumbnail, contentMode: .fill, maxPixelSize: 1080)
                    }
                    .clipped()

                LinearGradient(
                    colors: [
                        Color.black.opacity(0.22),
                        Color.clear,
                        Color(uiColor: .secondarySystemGroupedBackground).opacity(0.55),
                        Color(uiColor: .secondarySystemGroupedBackground)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .frame(height: 205)

                // Lightweight Top Overlay Controls (Zero .glassEffect on scrolling hero cards)
                HStack(spacing: 8) {
                    if let code = movie.code, !code.isEmpty {
                        Text(code)
                            .font(.caption.weight(.semibold).monospacedDigit())
                            .foregroundStyle(Color.white)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(Color.black.opacity(0.56), in: Capsule())
                            .overlay(
                                Capsule()
                                    .stroke(Color.white.opacity(0.16), lineWidth: 0.5)
                            )
                    }

                    Spacer()

                    Button {
                        withAnimation(.snappy) {
                            _ = store.toggleFavorite(movie)
                        }
                    } label: {
                        Image(systemName: isFavorite ? "heart.fill" : "heart")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(isFavorite ? AppDesign.heartPink : Color.white)
                            .symbolEffect(.bounce, value: isFavorite)
                            .frame(width: 32, height: 32)
                            .background(
                                isFavorite
                                    ? AppDesign.heartPink.opacity(0.28)
                                    : Color.black.opacity(0.52),
                                in: Circle()
                            )
                            .overlay(
                                Circle()
                                    .stroke(
                                        isFavorite ? AppDesign.heartPink.opacity(0.55) : Color.white.opacity(0.18),
                                        lineWidth: 0.5
                                    )
                            )
                            .contentShape(Circle())
                    }
                    .buttonStyle(.plain)
                }
                .padding(12)
            }

            // 2. Clean Apple Surface Details & High-FPS Native Capsule Actions
            VStack(alignment: .leading, spacing: 10) {
                Text(metadataLine)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(store.accentColor)
                    .lineLimit(1)

                Text(movie.title)
                    .font(.headline)
                    .foregroundStyle(.primary)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, minHeight: 42, alignment: .topLeading)

                HStack(spacing: 10) {
                    Button {
                        HapticEngine.selection()
                        onSelect()
                    } label: {
                        Label("Xem ngay", systemImage: "play.fill")
                            .font(.subheadline.weight(.semibold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 3)
                    }
                    .buttonStyle(.borderedProminent)
                    .buttonBorderShape(.capsule)
                    .tint(store.accentColor)

                    Button {
                        HapticEngine.selection()
                        onSelect()
                    } label: {
                        Label("Chi tiết", systemImage: "info.circle")
                            .font(.subheadline.weight(.medium))
                            .padding(.vertical, 3)
                            .padding(.horizontal, 6)
                    }
                    .buttonStyle(.bordered)
                    .buttonBorderShape(.capsule)
                }
            }
            .padding(.horizontal, 14)
            .padding(.bottom, 14)
            .padding(.top, 2)
        }
        .background(Color(uiColor: .secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: AppDesign.spotlightCornerRadius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: AppDesign.spotlightCornerRadius, style: .continuous)
                .stroke(
                    colorScheme == .dark ? Color.white.opacity(0.08) : Color.black.opacity(0.06),
                    lineWidth: 0.5
                )
        )
        .contentShape(RoundedRectangle(cornerRadius: AppDesign.spotlightCornerRadius, style: .continuous))
        .onTapGesture {
            HapticEngine.selection()
            onSelect()
        }
        .matchedTransitionSource(id: destination.transitionID, in: namespace)
    }
}
