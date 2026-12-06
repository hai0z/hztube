import SwiftUI

struct MovieCardView: View {
    let movie: Movie
    let transitionID: String
    let namespace: Namespace.ID
    var rank: Int? = nil
    var fixedWidth: CGFloat? = nil
    var onOpen: ((MovieDestination) -> Void)? = nil

    @Environment(AppStore.self) private var store

    private var isFavorite: Bool {
        store.isFavorite(movie.url)
    }

    private var watchProgress: WatchProgress? {
        store.watchProgress(for: movie.url)
    }

    var body: some View {
        let destination = MovieDestination(movie: movie, transitionID: transitionID)

        NavigationLink(value: destination) {
            cardContent
        }
        .buttonStyle(CardPressButtonStyle())
        .matchedTransitionSource(id: transitionID, in: namespace)
        .contextMenu {
            Button {
                HapticEngine.selection()
                onOpen?(destination)
            } label: {
                Label("Xem ngay", systemImage: "play.fill")
            }

            Button {
                withAnimation(.spring(response: 0.35, dampingFraction: 0.72)) {
                    _ = store.toggleFavorite(movie)
                }
            } label: {
                Label(
                    isFavorite ? "Bỏ lưu yêu thích" : "Lưu vào yêu thích",
                    systemImage: isFavorite ? "heart.slash" : "heart.fill"
                )
            }

            if let shareURL = URL(string: movie.url) {
                ShareLink(
                    item: shareURL,
                    subject: Text(movie.title),
                    message: Text("\(movie.title) — Xem trên hztv+")
                ) {
                    Label("Chia sẻ video", systemImage: "square.and.arrow.up")
                }
            }
        }
    }

    private var cardContent: some View {
        VStack(alignment: .leading, spacing: 0) {
            // 16:10 Media Poster
            ZStack {
                CachedAsyncImage(urlString: movie.thumbnail, contentMode: .fill)
                    .aspectRatio(16 / 10, contentMode: .fit)

                // Readability Gradient
                LinearGradient(
                    stops: [
                        .init(color: .black.opacity(0.28), location: 0.0),
                        .init(color: .clear, location: 0.32),
                        .init(color: .black.opacity(0.18), location: 0.62),
                        .init(color: .black.opacity(0.76), location: 1.0)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )

                // Top & Bottom Floating Glass Badges
                VStack {
                    HStack(alignment: .center, spacing: 6) {
                        if let code = movie.code, !code.isEmpty {
                            Text(code)
                                .font(.system(size: 10, weight: .heavy, design: .rounded))
                                .tracking(0.4)
                                .foregroundStyle(.white)
                                .padding(.horizontal, 7)
                                .padding(.vertical, 3.5)
                                .glassEffect(.clear.tint(.black.opacity(0.35)), in: Capsule())
                        }

                        Spacer(minLength: 4)

                        Button {
                            withAnimation(.spring(response: 0.35, dampingFraction: 0.65)) {
                                _ = store.toggleFavorite(movie)
                            }
                        } label: {
                            Image(systemName: isFavorite ? "heart.fill" : "heart")
                                .font(.system(size: 12, weight: .bold))
                                .foregroundStyle(isFavorite ? AppDesign.heartPink : Color.white)
                                .symbolEffect(.bounce, value: isFavorite)
                                .frame(width: 28, height: 28)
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

                    HStack(alignment: .center, spacing: 5) {
                        if let ribbon = movie.ribbon, !ribbon.isEmpty {
                            Text(ribbon.uppercased())
                                .font(.system(size: 9, weight: .heavy, design: .rounded))
                                .tracking(0.4)
                                .foregroundStyle(.white)
                                .lineLimit(1)
                                .padding(.horizontal, 7)
                                .padding(.vertical, 3)
                                .glassEffect(.clear.tint(store.accentColor.opacity(0.7)), in: Capsule())
                        }

                        if let view = movie.view, !view.isEmpty {
                            HStack(spacing: 3) {
                                Image(systemName: "eye.fill")
                                    .font(.system(size: 8.5, weight: .semibold))
                                Text(view)
                                    .font(.system(size: 9.5, weight: .semibold, design: .rounded))
                                    .lineLimit(1)
                            }
                            .foregroundStyle(.white.opacity(0.92))
                            .padding(.horizontal, 6.5)
                            .padding(.vertical, 3)
                            .glassEffect(.clear, in: Capsule())
                        }

                        Spacer(minLength: 4)

                        if let rank {
                            Text("#\(rank)")
                                .font(.system(size: 11, weight: .black, design: .rounded))
                                .italic()
                                .foregroundStyle(.white)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .glassEffect(.regular.tint(store.accentColor), in: Capsule())
                        }
                    }
                }
                .padding(8)

                // Watch Progress Bar Overlay
                if let progress = watchProgress {
                    VStack {
                        Spacer()
                        GeometryReader { geo in
                            ZStack(alignment: .leading) {
                                Rectangle()
                                    .fill(.white.opacity(0.28))
                                Rectangle()
                                    .fill(store.accentColor)
                                    .frame(width: geo.size.width * progress.clampedProgress)
                            }
                        }
                        .frame(height: 3.5)
                    }
                }
            }
            .aspectRatio(16 / 10, contentMode: .fit)
            .clipped()

            // Title Area
            VStack(alignment: .leading, spacing: 4) {
                Text(movie.title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.primary)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, minHeight: 38, alignment: .topLeading)
            }
            .padding(.horizontal, 11)
            .padding(.vertical, 10)
        }
        .frame(width: fixedWidth)
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: AppDesign.cardCornerRadius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: AppDesign.cardCornerRadius, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.08), lineWidth: 0.75)
        )
        .shadow(color: .black.opacity(0.14), radius: 10, x: 0, y: 5)
    }
}

// MARK: - Subtle Apple TV Card Press Animation

struct CardPressButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.965 : 1.0)
            .animation(.spring(response: 0.28, dampingFraction: 0.76), value: configuration.isPressed)
    }
}
