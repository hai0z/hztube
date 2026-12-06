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

                            AppleEditorialHeroCard(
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
                                Circle()
                                    .fill(isActive ? Color.primary : Color.secondary.opacity(0.28))
                                    .frame(width: 6, height: 6)
                            }
                            .buttonStyle(.plain)
                            .padding(.vertical, 2)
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
                    try? await Task.sleep(for: .seconds(5.5))
                    guard !Task.isCancelled else { break }
                    guard Date().timeIntervalSince(userInteractedAt) > 4.5 else { continue }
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

// MARK: - Apple Native 16:9 Editorial Hero Card (Natural Aspect Ratio, Sharp Artwork, Zero Crop)

private struct AppleEditorialHeroCard: View {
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
        var parts: [String] = []
        if let code = movie.code, !code.isEmpty {
            parts.append(code.uppercased())
        }
        parts.append(movie.resolutionTag)
        if movie.isVietsub { parts.append("Vietsub") }
        if let view = movie.view, !view.isEmpty {
            parts.append("\(view) lượt xem")
        }
        return parts.joined(separator: " · ")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // 1. Pristine Natural 16:9 Landscape Artwork (zero cropped faces, razor sharp)
            Color(uiColor: .tertiarySystemFill)
                .aspectRatio(16 / 9, contentMode: .fit)
                .overlay {
                    CachedAsyncImage(urlString: movie.thumbnail, contentMode: .fill, maxPixelSize: 1080)
                }
                .clipped()

            // 2. Clean Apple Editorial Footer (SF Pro Hierarchy + Native Capsule Actions)
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 6) {
                    Text(tagLabel.uppercased())
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(store.accentColor)

                    if !metadataLine.isEmpty {
                        Text("· \(metadataLine)")
                            .font(.caption2.weight(.medium).monospacedDigit())
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }

                Text(movie.title)
                    .font(.headline)
                    .foregroundStyle(.primary)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, minHeight: 40, alignment: .topLeading)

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
                        withAnimation(.snappy) {
                            _ = store.toggleFavorite(movie)
                        }
                    } label: {
                        Image(systemName: isFavorite ? "checkmark" : "plus")
                            .font(.subheadline.weight(.semibold))
                            .symbolEffect(.bounce, value: isFavorite)
                            .frame(width: 24, height: 24)
                    }
                    .buttonStyle(.bordered)
                    .buttonBorderShape(.circle)
                    .tint(isFavorite ? store.accentColor : Color.primary)
                }
                .padding(.top, 2)
            }
            .padding(14)
        }
        .background(Color(uiColor: .secondarySystemBackground))
        .clipShape(RoundedRectangle(cornerRadius: AppDesign.spotlightCornerRadius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: AppDesign.spotlightCornerRadius, style: .continuous)
                .stroke(
                    colorScheme == .dark ? Color.white.opacity(0.08) : Color.black.opacity(0.06),
                    lineWidth: 0.5
                )
        )
        .shadow(
            color: Color.black.opacity(colorScheme == .dark ? 0.28 : 0.08),
            radius: 12,
            y: 5
        )
        .contentShape(RoundedRectangle(cornerRadius: AppDesign.spotlightCornerRadius, style: .continuous))
        .onTapGesture {
            HapticEngine.selection()
            onSelect()
        }
        .matchedTransitionSource(id: destination.transitionID, in: namespace)
    }
}
