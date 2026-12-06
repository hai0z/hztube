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

                            AppleTVHeroCard(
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

                // Minimal Apple TV Page Dots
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
                                    .fill(isActive ? Color.primary : Color.secondary.opacity(0.32))
                                    .frame(width: isActive ? 7 : 6, height: isActive ? 7 : 6)
                                    .animation(.snappy, value: isActive)
                            }
                            .buttonStyle(.plain)
                            .padding(.vertical, 3)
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

// MARK: - Apple TV Full-Bleed Cinematic Hero Card (Zero .glassEffect for 120Hz scrolling)

private struct AppleTVHeroCard: View {
    let movie: Movie
    let tagLabel: String
    let destination: MovieDestination
    let namespace: Namespace.ID
    let onSelect: () -> Void

    @Environment(AppStore.self) private var store

    private var isFavorite: Bool {
        store.isFavorite(movie.url)
    }

    private var eyebrowLine: String {
        var parts: [String] = [tagLabel.uppercased()]
        if let code = movie.code, !code.isEmpty {
            parts.append(code.uppercased())
        }
        parts.append(movie.resolutionTag)
        if movie.isVietsub { parts.append("VIETSUB") }
        return parts.joined(separator: " · ")
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            // 1. Cinematic Full-Bleed Hero Poster
            Color.black
                .frame(height: 365)
                .overlay {
                    CachedAsyncImage(urlString: movie.thumbnail, contentMode: .fill, maxPixelSize: 1080)
                }
                .clipped()

            // 2. Authentic Apple TV Deep Cinematic Scrim
            LinearGradient(
                stops: [
                    .init(color: Color.black.opacity(0.08), location: 0.0),
                    .init(color: Color.clear, location: 0.34),
                    .init(color: Color.black.opacity(0.55), location: 0.64),
                    .init(color: Color.black.opacity(0.92), location: 1.0)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .frame(height: 365)
            .allowsHitTesting(false)

            // 3. Centered-Bottom Apple TV Editorial Typography & Signature Actions
            VStack(spacing: 10) {
                Text(eyebrowLine)
                    .font(.caption2.weight(.bold).monospacedDigit())
                    .tracking(0.8)
                    .foregroundStyle(Color.white.opacity(0.78))
                    .lineLimit(1)

                Text(movie.title)
                    .font(.title3.weight(.bold))
                    .foregroundStyle(Color.white)
                    .lineLimit(2)
                    .multilineTextAlignment(.center)
                    .shadow(color: Color.black.opacity(0.45), radius: 6, y: 2)

                if let view = movie.view, !view.isEmpty {
                    Text("\(view) lượt xem")
                        .font(.caption)
                        .foregroundStyle(Color.white.opacity(0.68))
                        .lineLimit(1)
                }

                HStack(spacing: 10) {
                    // Apple TV Signature High-Contrast White Play Pill
                    Button {
                        HapticEngine.selection()
                        onSelect()
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "play.fill")
                                .font(.subheadline.weight(.bold))
                            Text("Phát")
                                .font(.subheadline.weight(.bold))
                        }
                        .foregroundStyle(Color.black)
                        .frame(minWidth: 144)
                        .padding(.horizontal, 22)
                        .padding(.vertical, 11)
                        .background(Color.white, in: Capsule())
                        .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)

                    // Apple TV Circular Watchlist Toggle (+ / checkmark)
                    Button {
                        withAnimation(.snappy) {
                            _ = store.toggleFavorite(movie)
                        }
                    } label: {
                        Image(systemName: isFavorite ? "checkmark" : "plus")
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(isFavorite ? store.accentColor : Color.white)
                            .symbolEffect(.bounce, value: isFavorite)
                            .frame(width: 42, height: 42)
                            .background(Color.white.opacity(0.20), in: Circle())
                            .overlay(
                                Circle()
                                    .stroke(Color.white.opacity(0.24), lineWidth: 0.5)
                            )
                            .contentShape(Circle())
                    }
                    .buttonStyle(.plain)
                }
                .padding(.top, 4)
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 20)
        }
        .clipShape(RoundedRectangle(cornerRadius: AppDesign.spotlightCornerRadius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: AppDesign.spotlightCornerRadius, style: .continuous)
                .stroke(Color.white.opacity(0.12), lineWidth: 0.5)
        )
        .contentShape(RoundedRectangle(cornerRadius: AppDesign.spotlightCornerRadius, style: .continuous))
        .onTapGesture {
            HapticEngine.selection()
            onSelect()
        }
        .matchedTransitionSource(id: destination.transitionID, in: namespace)
    }
}
