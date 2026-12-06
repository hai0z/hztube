import SwiftUI

enum BillboardStyle {
    case fullBleed
    case card
}

struct BillboardCarouselView: View {
    let movies: [Movie]
    let tagLabel: String
    let sectionPrefix: String
    let namespace: Namespace.ID
    var style: BillboardStyle = .fullBleed
    let onSelectMovie: (MovieDestination) -> Void

    @Environment(AppStore.self) private var store
    @State private var activeMovieID: String?
    @State private var lastAutoAdvancedID: String?
    @State private var userInteractedAt: Date = .distantPast

    var body: some View {
        if movies.isEmpty {
            EmptyView()
        } else {
            VStack(spacing: style == .fullBleed ? 0 : 12) {
                ZStack(alignment: .bottom) {
                    ScrollView(.horizontal) {
                        LazyHStack(spacing: style == .fullBleed ? 0 : 14) {
                            ForEach(movies) { movie in
                                let transitionID = "\(sectionPrefix)-spotlight-\(movie.url)"
                                let destination = MovieDestination(movie: movie, transitionID: transitionID)

                                Group {
                                    if style == .fullBleed {
                                        FullBleedPremiereSlide(
                                            movie: movie,
                                            tagLabel: tagLabel,
                                            destination: destination,
                                            namespace: namespace,
                                            onSelect: { onSelectMovie(destination) }
                                        )
                                    } else {
                                        CinemaCardPremiereSlide(
                                            movie: movie,
                                            tagLabel: tagLabel,
                                            destination: destination,
                                            namespace: namespace,
                                            onSelect: { onSelectMovie(destination) }
                                        )
                                    }
                                }
                                .containerRelativeFrame(.horizontal)
                                .id(movie.id)
                            }
                        }
                        .scrollTargetLayout()
                    }
                    .contentMargins(
                        .horizontal,
                        style == .fullBleed ? 0 : AppDesign.horizontalPadding,
                        for: .scrollContent
                    )
                    .scrollIndicators(.hidden)
                    .scrollTargetBehavior(.paging)
                    .scrollPosition(id: $activeMovieID)
                    .onChange(of: activeMovieID) { _, newID in
                        if newID != lastAutoAdvancedID {
                            userInteractedAt = Date()
                        }
                    }

                    if style == .fullBleed && movies.count > 1 {
                        pageIndicatorDots
                            .padding(.bottom, 10)
                    }
                }

                if style == .card && movies.count > 1 {
                    pageIndicatorDots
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

    private var pageIndicatorDots: some View {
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
                        .fill(
                            isActive
                                ? (style == .fullBleed ? Color.white : store.accentColor)
                                : Color.white.opacity(style == .fullBleed ? 0.36 : 0.0)
                        )
                        .overlay(
                            Capsule()
                                .fill(
                                    (!isActive && style == .card)
                                        ? Color.secondary.opacity(0.32)
                                        : Color.clear
                                )
                        )
                        .frame(width: isActive ? 20 : 6, height: 6)
                        .animation(.snappy, value: isActive)
                }
                .buttonStyle(.plain)
                .padding(.vertical, 2)
            }
        }
    }
}

// MARK: - 1. Apple TV+ Full-Bleed Premiere Slide (Edge-to-Edge Bleeding Behind Nav Bar)

private struct FullBleedPremiereSlide: View {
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
        var parts: [String] = [tagLabel.uppercased()]
        if let code = movie.code, !code.isEmpty {
            parts.append(code.uppercased())
        }
        parts.append(movie.resolutionTag)
        if movie.isVietsub {
            parts.append("VIETSUB")
        }
        return parts.joined(separator: " · ")
    }

    var body: some View {
        let canvasColor = Color(uiColor: .systemBackground)

        ZStack(alignment: .bottom) {
            // Layer 1: Dynamic Color-Matched Ambient Backdrop (tiny 120px texture = locked 120Hz)
            Color.black
                .overlay {
                    CachedAsyncImage(urlString: movie.thumbnail, contentMode: .fill, maxPixelSize: 120)
                        .blur(radius: 34)
                        .scaleEffect(1.35)
                        .saturation(1.4)
                }
                .overlay(Color.black.opacity(0.36))
                .allowsHitTesting(false)

            // Layer 2: Uncropped 16:9 Cinema Frame sitting cleanly below top safe-area nav bar
            VStack(spacing: 0) {
                Spacer()
                    .frame(height: 92)

                Color.clear
                    .aspectRatio(16 / 9, contentMode: .fit)
                    .overlay {
                        CachedAsyncImage(urlString: movie.thumbnail, contentMode: .fill, maxPixelSize: 1080)
                    }
                    .clipped()
                    .mask(
                        LinearGradient(
                            stops: [
                                .init(color: Color.clear, location: 0.0),
                                .init(color: Color.white, location: 0.14),
                                .init(color: Color.white, location: 0.78),
                                .init(color: Color.clear, location: 1.0)
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )

                Spacer(minLength: 0)
            }
            .allowsHitTesting(false)

            // Layer 3: Top Status-Bar Legibility Scrim + Seamless Bottom Melt into App Canvas
            VStack(spacing: 0) {
                LinearGradient(
                    colors: [Color.black.opacity(0.68), Color.black.opacity(0.18), Color.clear],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .frame(height: 112)

                Spacer()

                LinearGradient(
                    stops: [
                        .init(color: Color.clear, location: 0.0),
                        .init(color: Color.black.opacity(0.62), location: 0.44),
                        .init(color: colorScheme == .dark ? Color.black.opacity(0.92) : Color.black.opacity(0.84), location: 0.80),
                        .init(color: canvasColor, location: 1.0)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .frame(height: 230)
            }
            .allowsHitTesting(false)

            // Layer 4: Apple TV+ Centered Premiere Title & High-Contrast Actions
            VStack(spacing: 9) {
                Text(metadataLine)
                    .font(.caption2.weight(.heavy).monospacedDigit())
                    .tracking(0.9)
                    .foregroundStyle(Color.white.opacity(0.82))
                    .lineLimit(1)

                Text(movie.title)
                    .font(.title3.weight(.bold))
                    .foregroundStyle(Color.white)
                    .lineLimit(2)
                    .multilineTextAlignment(.center)
                    .shadow(color: Color.black.opacity(0.55), radius: 8, y: 2)
                    .padding(.horizontal, 18)

                if let view = movie.view, !view.isEmpty {
                    HStack(spacing: 4) {
                        Image(systemName: "eye.fill")
                            .font(.system(size: 10))
                        Text("\(view) lượt xem")
                            .font(.caption.weight(.medium))
                    }
                    .foregroundStyle(Color.white.opacity(0.72))
                }

                HStack(spacing: 12) {
                    Button {
                        HapticEngine.selection()
                        onSelect()
                    } label: {
                        HStack(spacing: 7) {
                            Image(systemName: "play.fill")
                                .font(.subheadline.weight(.bold))
                            Text("Phát ngay")
                                .font(.subheadline.weight(.bold))
                        }
                        .foregroundStyle(Color.black)
                        .frame(minWidth: 164)
                        .padding(.horizontal, 24)
                        .padding(.vertical, 12)
                        .background(Color.white, in: Capsule())
                        .shadow(color: Color.black.opacity(0.28), radius: 10, y: 4)
                        .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)

                    Button {
                        withAnimation(.snappy) {
                            _ = store.toggleFavorite(movie)
                        }
                    } label: {
                        Image(systemName: isFavorite ? "checkmark" : "plus")
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(isFavorite ? store.accentColor : Color.white)
                            .symbolEffect(.bounce, value: isFavorite)
                            .frame(width: 44, height: 44)
                            .background(
                                isFavorite ? Color.white : Color.white.opacity(0.20),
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
                .padding(.top, 4)
            }
            .padding(.bottom, 34)
        }
        .frame(height: 455)
        .clipped()
        .contentShape(Rectangle())
        .onTapGesture {
            HapticEngine.selection()
            onSelect()
        }
        .matchedTransitionSource(id: destination.transitionID, in: namespace)
    }
}

// MARK: - 2. Rounded Cinema Premiere Slide (Used Inside Explore Discovery)

private struct CinemaCardPremiereSlide: View {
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
            Color.black
                .overlay {
                    CachedAsyncImage(urlString: movie.thumbnail, contentMode: .fill, maxPixelSize: 120)
                        .blur(radius: 26)
                        .scaleEffect(1.28)
                        .saturation(1.35)
                }
                .overlay(
                    LinearGradient(
                        stops: [
                            .init(color: Color.black.opacity(0.20), location: 0.0),
                            .init(color: Color.black.opacity(0.58), location: 0.56),
                            .init(color: Color.black.opacity(0.90), location: 1.0)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .allowsHitTesting(false)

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

                    HStack(spacing: 6) {
                        Text(tagLabel.uppercased())
                            .font(.system(size: 10, weight: .heavy))
                            .tracking(0.6)
                            .foregroundStyle(Color.white)
                            .padding(.horizontal, 9)
                            .padding(.vertical, 4)
                            .background(store.accentColor.gradient, in: Capsule())

                        Spacer()

                        Text(movie.resolutionTag)
                            .font(.system(size: 9.5, weight: .heavy).monospacedDigit())
                            .foregroundStyle(Color.white)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 3.5)
                            .background(Color.black.opacity(0.56), in: Capsule())
                    }
                    .padding(12)
                    .allowsHitTesting(false)
                }

                VStack(alignment: .leading, spacing: 9) {
                    if let code = movie.code, !code.isEmpty {
                        Text(code.uppercased())
                            .font(.caption2.weight(.bold).monospacedDigit())
                            .foregroundStyle(store.theme.secondary)
                    }

                    Text(movie.title)
                        .font(.system(size: 16.5, weight: .bold))
                        .foregroundStyle(Color.white)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                        .frame(maxWidth: .infinity, minHeight: 40, alignment: .topLeading)

                    HStack(spacing: 10) {
                        Button {
                            HapticEngine.selection()
                            onSelect()
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: "play.fill")
                                    .font(.subheadline.weight(.bold))
                                Text("Xem ngay")
                                    .font(.subheadline.weight(.bold))
                            }
                            .foregroundStyle(Color.black)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                            .background(Color.white, in: Capsule())
                            .contentShape(Capsule())
                        }
                        .buttonStyle(.plain)

                        Button {
                            withAnimation(.snappy) {
                                _ = store.toggleFavorite(movie)
                            }
                        } label: {
                            Image(systemName: isFavorite ? "checkmark" : "plus")
                                .font(.subheadline.weight(.bold))
                                .foregroundStyle(isFavorite ? store.accentColor : Color.white)
                                .symbolEffect(.bounce, value: isFavorite)
                                .frame(width: 40, height: 40)
                                .background(
                                    isFavorite ? Color.white : Color.white.opacity(0.18),
                                    in: Circle()
                                )
                                .overlay(
                                    Circle()
                                        .stroke(Color.white.opacity(0.26), lineWidth: 0.6)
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
                        colors: [Color.white.opacity(0.28), Color.white.opacity(0.06)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 0.7
                )
        )
        .shadow(color: Color.black.opacity(0.28), radius: 14, y: 6)
        .contentShape(RoundedRectangle(cornerRadius: AppDesign.spotlightCornerRadius, style: .continuous))
        .onTapGesture {
            HapticEngine.selection()
            onSelect()
        }
        .matchedTransitionSource(id: destination.transitionID, in: namespace)
    }
}
