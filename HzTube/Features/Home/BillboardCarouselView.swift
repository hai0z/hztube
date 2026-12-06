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
            VStack(spacing: 12) {
                ScrollView(.horizontal) {
                    LazyHStack(spacing: 14) {
                        ForEach(movies) { movie in
                            let transitionID = "\(sectionPrefix)-spotlight-\(movie.url)"
                            let destination = MovieDestination(movie: movie, transitionID: transitionID)

                            CinemaPremiereHeroCard(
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

                // Sleek Animated Capsule + Dot Page Indicator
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

// MARK: - Apple TV+ Dynamic Color-Matched Premiere Hero Card
// Keeps the full 16:9 artwork sharp & uncropped while bleeding into a color-matched blurred cinema backdrop!

private struct CinemaPremiereHeroCard: View {
    let movie: Movie
    let tagLabel: String
    let destination: MovieDestination
    let namespace: Namespace.ID
    let onSelect: () -> Void

    @Environment(AppStore.self) private var store

    private var isFavorite: Bool {
        store.isFavorite(movie.url)
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            // 1. Dynamic Color-Matched Blurred Cinema Stage (uses tiny 120px texture = ultra-fast 120Hz GPU)
            Color.black
                .overlay {
                    CachedAsyncImage(urlString: movie.thumbnail, contentMode: .fill, maxPixelSize: 120)
                        .blur(radius: 28)
                        .scaleEffect(1.28)
                        .saturation(1.35)
                }
                .overlay(
                    LinearGradient(
                        stops: [
                            .init(color: Color.black.opacity(0.20), location: 0.0),
                            .init(color: Color.black.opacity(0.55), location: 0.55),
                            .init(color: Color.black.opacity(0.88), location: 1.0)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .allowsHitTesting(false)

            // 2. Sharp Uncropped 16:9 Artwork seamlessly melting into the Color-Matched Backdrop
            VStack(spacing: 0) {
                ZStack(alignment: .topLeading) {
                    Color.clear
                        .aspectRatio(16 / 9, contentMode: .fit)
                        .overlay {
                            CachedAsyncImage(urlString: movie.thumbnail, contentMode: .fill, maxPixelSize: 1080)
                        }
                        .clipped()
                        .mask(
                            LinearGradient(
                                stops: [
                                    .init(color: Color.white, location: 0.0),
                                    .init(color: Color.white, location: 0.72),
                                    .init(color: Color.clear, location: 1.0)
                                ],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )

                    // Minimal Cinema Quality & Category Tag Floating Top-Left
                    HStack(spacing: 6) {
                        Text(tagLabel.uppercased())
                            .font(.system(size: 10, weight: .heavy))
                            .tracking(0.6)
                            .foregroundStyle(Color.white)
                            .padding(.horizontal, 9)
                            .padding(.vertical, 4)
                            .background(store.accentColor.gradient, in: Capsule())

                        if movie.isVietsub {
                            Text("VIETSUB")
                                .font(.system(size: 9.5, weight: .bold))
                                .foregroundStyle(Color.white)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(Color.black.opacity(0.54), in: Capsule())
                                .overlay(
                                    Capsule()
                                        .stroke(Color.white.opacity(0.22), lineWidth: 0.5)
                                )
                        }

                        Spacer()

                        Text(movie.resolutionTag)
                            .font(.system(size: 9.5, weight: .heavy).monospacedDigit())
                            .foregroundStyle(Color.white)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 3.5)
                            .background(Color.black.opacity(0.54), in: Capsule())
                            .overlay(
                                Capsule()
                                    .stroke(Color.white.opacity(0.22), lineWidth: 0.5)
                            )
                    }
                    .padding(12)
                    .allowsHitTesting(false)
                }

                // 3. Editorial Title & Apple TV+ Signature White Action Bar
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 6) {
                        if let code = movie.code, !code.isEmpty {
                            Text(code.uppercased())
                                .font(.caption2.weight(.bold).monospacedDigit())
                                .foregroundStyle(store.theme.secondary)
                        }
                        if let view = movie.view, !view.isEmpty {
                            HStack(spacing: 3) {
                                Image(systemName: "eye.fill")
                                    .font(.system(size: 9))
                                Text(view)
                                    .font(.caption2.weight(.medium))
                            }
                            .foregroundStyle(Color.white.opacity(0.72))
                        }
                    }

                    Text(movie.title)
                        .font(.system(size: 17, weight: .bold))
                        .foregroundStyle(Color.white)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                        .shadow(color: Color.black.opacity(0.4), radius: 4, y: 1)
                        .frame(maxWidth: .infinity, minHeight: 42, alignment: .topLeading)

                    HStack(spacing: 10) {
                        // Apple TV+ Signature High-Contrast White Play Pill
                        Button {
                            HapticEngine.selection()
                            onSelect()
                        } label: {
                            HStack(spacing: 7) {
                                Image(systemName: "play.fill")
                                    .font(.subheadline.weight(.bold))
                                Text("Xem ngay")
                                    .font(.subheadline.weight(.bold))
                            }
                            .foregroundStyle(Color.black)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 11)
                            .background(Color.white, in: Capsule())
                            .shadow(color: Color.black.opacity(0.25), radius: 8, y: 3)
                            .contentShape(Capsule())
                        }
                        .buttonStyle(.plain)

                        // Sleek Translucent Watchlist Toggle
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
                                .background(
                                    isFavorite ? Color.white : Color.white.opacity(0.18),
                                    in: Circle()
                                )
                                .overlay(
                                    Circle()
                                        .stroke(Color.white.opacity(0.28), lineWidth: 0.6)
                                )
                                .contentShape(Circle())
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 16)
                .padding(.top, -10)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: AppDesign.spotlightCornerRadius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: AppDesign.spotlightCornerRadius, style: .continuous)
                .stroke(
                    LinearGradient(
                        colors: [Color.white.opacity(0.30), Color.white.opacity(0.06)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 0.75
                )
        )
        .shadow(color: Color.black.opacity(0.32), radius: 16, y: 8)
        .contentShape(RoundedRectangle(cornerRadius: AppDesign.spotlightCornerRadius, style: .continuous))
        .onTapGesture {
            HapticEngine.selection()
            onSelect()
        }
        .matchedTransitionSource(id: destination.transitionID, in: namespace)
    }
}
