import SwiftUI

struct MovieCardView: View {
    let movie: Movie
    let transitionID: String
    let namespace: Namespace.ID
    var rank: Int? = nil
    var fixedWidth: CGFloat? = nil
    var onOpen: ((MovieDestination) -> Void)? = nil

    @Environment(AppStore.self) private var store
    @Environment(\.colorScheme) private var colorScheme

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
                withAnimation(.snappy) {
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
                    message: Text("\(movie.title) — HzTube")
                ) {
                    Label("Chia sẻ video", systemImage: "square.and.arrow.up")
                }
            }
        }
    }

    private var cardContent: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Single-pass 16:10 Poster (Zero GeometryReader for 120Hz scrolling)
            ZStack {
                Color.clear
                    .aspectRatio(16 / 10, contentMode: .fit)
                    .overlay {
                        CachedAsyncImage(urlString: movie.thumbnail, contentMode: .fill, maxPixelSize: 480)
                    }
                    .clipped()

                // Subtle bottom readability gradient
                LinearGradient(
                    stops: [
                        .init(color: Color.black.opacity(0.20), location: 0.0),
                        .init(color: Color.clear, location: 0.35),
                        .init(color: Color.black.opacity(0.68), location: 1.0)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )

                // Lightweight Translucent Overlays (Zero .glassEffect for locked 120Hz scrolling)
                VStack {
                    HStack(alignment: .center, spacing: 6) {
                        if let code = movie.code, !code.isEmpty {
                            Text(code)
                                .font(.caption2.weight(.semibold).monospacedDigit())
                                .foregroundStyle(Color.white)
                                .padding(.horizontal, 7)
                                .padding(.vertical, 3)
                                .background(Color.black.opacity(0.56), in: Capsule())
                                .overlay(
                                    Capsule()
                                        .stroke(Color.white.opacity(0.16), lineWidth: 0.5)
                                )
                        }

                        Spacer(minLength: 4)

                        Button {
                            withAnimation(.snappy) {
                                _ = store.toggleFavorite(movie)
                            }
                        } label: {
                            Image(systemName: isFavorite ? "heart.fill" : "heart")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(isFavorite ? AppDesign.heartPink : Color.white)
                                .symbolEffect(.bounce, value: isFavorite)
                                .frame(width: 28, height: 28)
                                .background(
                                    isFavorite
                                        ? AppDesign.heartPink.opacity(0.26)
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

                    Spacer()

                    HStack(alignment: .center, spacing: 5) {
                        if let ribbon = movie.ribbon, !ribbon.isEmpty {
                            Text(ribbon)
                                .font(.system(size: 9.5, weight: .semibold))
                                .foregroundStyle(Color.white)
                                .lineLimit(1)
                                .padding(.horizontal, 6.5)
                                .padding(.vertical, 2.5)
                                .background(store.accentColor.opacity(0.88), in: Capsule())
                        }

                        if let view = movie.view, !view.isEmpty {
                            HStack(spacing: 3) {
                                Image(systemName: "eye")
                                    .font(.system(size: 8.5, weight: .medium))
                                Text(view)
                                    .font(.system(size: 9.5, weight: .medium))
                                    .lineLimit(1)
                            }
                            .foregroundStyle(Color.white.opacity(0.9))
                        }

                        Spacer(minLength: 4)

                        if let rank {
                            Text("#\(rank)")
                                .font(.caption2.weight(.bold).monospacedDigit())
                                .foregroundStyle(Color.white)
                                .padding(.horizontal, 7)
                                .padding(.vertical, 2.5)
                                .background(store.accentColor, in: Capsule())
                        }
                    }
                }
                .padding(8)

                // Watch Progress Bar (Zero-overhead GPU bar)
                if let progress = watchProgress {
                    VStack {
                        Spacer()
                        LightweightProgressBar(progress: progress.clampedProgress, tint: store.accentColor)
                    }
                }
            }
            .aspectRatio(16 / 10, contentMode: .fit)
            .clipped()

            // Crisp Title Block (Clean Apple surface)
            Text(movie.title)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.primary)
                .lineLimit(2)
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, minHeight: 38, alignment: .topLeading)
                .padding(.horizontal, 10)
                .padding(.vertical, 9)
        }
        .frame(width: fixedWidth)
        .background(Color(uiColor: .secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: AppDesign.cardCornerRadius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: AppDesign.cardCornerRadius, style: .continuous)
                .stroke(
                    colorScheme == .dark ? Color.white.opacity(0.08) : Color.black.opacity(0.06),
                    lineWidth: 0.5
                )
        )
    }
}

// MARK: - Subtle Apple Card Press

struct CardPressButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.97 : 1.0)
            .animation(.snappy(duration: 0.22), value: configuration.isPressed)
    }
}
