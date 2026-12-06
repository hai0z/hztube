import SwiftUI

struct BillboardCarouselView: View {
    let movies: [Movie]
    let tagLabel: String
    let tagIcon: String
    let sectionPrefix: String
    let namespace: Namespace.ID
    let onSelectMovie: (MovieDestination) -> Void

    @Environment(AppStore.self) private var store
    @State private var activeMovieID: String?
    @State private var userInteractedAt: Date = .distantPast

    var body: some View {
        if movies.isEmpty {
            EmptyView()
        } else {
            VStack(spacing: 12) {
                ScrollView(.horizontal) {
                    LazyHStack(spacing: 14) {
                        ForEach(movies) { movie in
                            let transitionID = "\(sectionPrefix)-billboard-\(movie.url)"
                            let destination = MovieDestination(movie: movie, transitionID: transitionID)

                            BillboardSlideCard(
                                movie: movie,
                                tagLabel: tagLabel,
                                tagIcon: tagIcon,
                                destination: destination,
                                namespace: namespace,
                                onSelect: { onSelectMovie(destination) }
                            )
                            .containerRelativeFrame(.horizontal)
                            .scrollTransition(.interactive, axis: .horizontal) { content, phase in
                                content
                                    .scaleEffect(phase.isIdentity ? 1.0 : 0.95)
                                    .opacity(phase.isIdentity ? 1.0 : 0.84)
                            }
                            .id(movie.id)
                        }
                    }
                    .scrollTargetLayout()
                }
                .contentMargins(.horizontal, AppDesign.horizontalPadding, for: .scrollContent)
                .scrollIndicators(.hidden)
                .scrollTargetBehavior(.viewAligned)
                .scrollPosition(id: $activeMovieID)
                .simultaneousGesture(
                    DragGesture(minimumDistance: 8).onChanged { _ in
                        userInteractedAt = Date()
                    }
                )

                // Liquid Glass Pill Pagination Dots
                if movies.count > 1 {
                    HStack(spacing: 7) {
                        ForEach(movies) { movie in
                            let isActive = (activeMovieID ?? movies.first?.id) == movie.id
                            Button {
                                HapticEngine.selection()
                                userInteractedAt = Date()
                                withAnimation(.spring(response: 0.42, dampingFraction: 0.8)) {
                                    activeMovieID = movie.id
                                }
                            } label: {
                                Capsule()
                                    .fill(isActive ? store.accentColor : Color.secondary.opacity(0.32))
                                    .frame(width: isActive ? 24 : 7, height: 7)
                                    .animation(.spring(response: 0.38, dampingFraction: 0.78), value: isActive)
                            }
                            .buttonStyle(.plain)
                            .padding(.vertical, 4)
                        }
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 4)
                    .glassEffect(.regular, in: Capsule())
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
                    try? await Task.sleep(for: .seconds(4.8))
                    guard !Task.isCancelled else { break }
                    guard Date().timeIntervalSince(userInteractedAt) > 4.0 else { continue }
                    let currentID = activeMovieID ?? movies.first?.id
                    if let idx = movies.firstIndex(where: { $0.id == currentID }) {
                        let nextIdx = (idx + 1) % movies.count
                        withAnimation(.spring(response: 0.55, dampingFraction: 0.85)) {
                            activeMovieID = movies[nextIdx].id
                        }
                    }
                }
            }
        }
    }
}

// MARK: - Individual Hero Billboard Slide

private struct BillboardSlideCard: View {
    let movie: Movie
    let tagLabel: String
    let tagIcon: String
    let destination: MovieDestination
    let namespace: Namespace.ID
    let onSelect: () -> Void

    @Environment(AppStore.self) private var store

    private var isFavorite: Bool {
        store.isFavorite(movie.url)
    }

    var body: some View {
        ZStack {
            // Backdrop Poster Image
            CachedAsyncImage(urlString: movie.thumbnail, contentMode: .fill)
                .frame(height: 315)
                .frame(maxWidth: .infinity)
                .clipped()

            // Top Vignette
            VStack {
                LinearGradient(
                    colors: [.black.opacity(0.55), .clear],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .frame(height: 92)
                Spacer()
            }

            // Bottom Cinematic Gradient
            VStack {
                Spacer()
                LinearGradient(
                    stops: [
                        .init(color: .clear, location: 0.0),
                        .init(color: Color(hex: "#08090C").opacity(0.32), location: 0.32),
                        .init(color: Color(hex: "#08090C").opacity(0.76), location: 0.68),
                        .init(color: Color(hex: "#08090C").opacity(0.95), location: 1.0)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .frame(height: 235)
            }

            // Overlay Content
            VStack(alignment: .leading, spacing: 0) {
                // Top Glass Accessory Bar
                HStack(alignment: .center, spacing: 8) {
                    GlassEffectContainer(spacing: 8) {
                        HStack(spacing: 7) {
                            MediaGlassBadge(
                                text: tagLabel,
                                icon: tagIcon,
                                tintColor: store.accentColor.opacity(0.55),
                                textColor: .white
                            )

                            if let code = movie.code, !code.isEmpty {
                                MediaGlassBadge(
                                    text: code,
                                    tintColor: .black.opacity(0.32),
                                    textColor: .white
                                )
                            }
                        }
                    }

                    Spacer(minLength: 8)

                    Button {
                        withAnimation(.spring(response: 0.35, dampingFraction: 0.65)) {
                            _ = store.toggleFavorite(movie)
                        }
                    } label: {
                        Image(systemName: isFavorite ? "heart.fill" : "heart")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(isFavorite ? AppDesign.heartPink : Color.white)
                            .symbolEffect(.bounce, value: isFavorite)
                            .frame(width: 38, height: 38)
                            .glassEffect(
                                isFavorite
                                    ? Glass.clear.tint(AppDesign.heartPink.opacity(0.35)).interactive()
                                    : Glass.clear.interactive(),
                                in: Circle()
                            )
                    }
                    .buttonStyle(.plain)
                }

                Spacer()

                // Bottom Content Block
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 6) {
                        if movie.isVietsub {
                            MediaGlassBadge(
                                text: "VIETSUB",
                                icon: "captions.bubble.fill",
                                tintColor: AppDesign.vietsubGold.opacity(0.38),
                                textColor: AppDesign.vietsubGold
                            )
                        }

                        MediaGlassBadge(
                            text: movie.resolutionTag,
                            tintColor: .white.opacity(0.14),
                            textColor: .white
                        )

                        if let view = movie.view, !view.isEmpty {
                            MediaGlassBadge(
                                text: view,
                                icon: "eye.fill",
                                tintColor: .black.opacity(0.25),
                                textColor: .white.opacity(0.92)
                            )
                        }
                    }

                    Text(movie.title)
                        .font(.title3.weight(.bold))
                        .foregroundStyle(.white)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                        .shadow(color: .black.opacity(0.45), radius: 6, y: 2)

                    // Native iOS 26 Liquid Glass CTA Row
                    GlassEffectContainer(spacing: 10) {
                        HStack(spacing: 10) {
                            Button {
                                HapticEngine.selection()
                                onSelect()
                            } label: {
                                Label("Xem ngay", systemImage: "play.fill")
                                    .font(.subheadline.weight(.bold))
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 4)
                            }
                            .buttonStyle(.glassProminent)
                            .tint(store.accentColor)

                            Button {
                                HapticEngine.selection()
                                onSelect()
                            } label: {
                                Label("Chi tiết", systemImage: "info.circle")
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(.white)
                                    .padding(.vertical, 4)
                                    .padding(.horizontal, 6)
                            }
                            .buttonStyle(.glass)
                        }
                    }
                }
            }
            .padding(16)
        }
        .frame(height: 315)
        .clipShape(RoundedRectangle(cornerRadius: AppDesign.billboardCornerRadius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: AppDesign.billboardCornerRadius, style: .continuous)
                .strokeBorder(.white.opacity(0.18), lineWidth: 0.9)
        )
        .shadow(color: .black.opacity(0.32), radius: 18, x: 0, y: 10)
        .contentShape(RoundedRectangle(cornerRadius: AppDesign.billboardCornerRadius, style: .continuous))
        .onTapGesture {
            HapticEngine.selection()
            onSelect()
        }
        .matchedTransitionSource(id: destination.transitionID, in: namespace)
    }
}
