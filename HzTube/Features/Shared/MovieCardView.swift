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

    private var metadataLine: String {
        var parts: [String] = []
        if let code = movie.code, !code.isEmpty {
            parts.append(code)
        }
        if movie.isVietsub {
            parts.append("Vietsub")
        } else {
            parts.append(movie.resolutionTag)
        }
        if let view = movie.view, !view.isEmpty {
            parts.append(view)
        }
        return parts.joined(separator: " · ")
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
                Label("Phát ngay", systemImage: "play.fill")
            }

            Button {
                withAnimation(.snappy) {
                    _ = store.toggleFavorite(movie)
                }
            } label: {
                Label(
                    isFavorite ? "Xóa khỏi Danh sách" : "Thêm vào Danh sách",
                    systemImage: isFavorite ? "checkmark.circle.fill" : "plus.circle"
                )
            }

            if let shareURL = URL(string: movie.url) {
                ShareLink(
                    item: shareURL,
                    subject: Text(movie.title),
                    message: Text("\(movie.title) — HzTube")
                ) {
                    Label("Chia sẻ", systemImage: "square.and.arrow.up")
                }
            }
        }
    }

    // MARK: - Authentic Apple TV Frameless 16:9 Widescreen Media Tile

    private var cardContent: some View {
        VStack(alignment: .leading, spacing: 7) {
            // 1. Clean 16:9 Widescreen Poster (Zero .glassEffect for locked 120Hz scrolling)
            ZStack {
                Color(uiColor: .secondarySystemFill)
                    .aspectRatio(16 / 9, contentMode: .fit)
                    .overlay {
                        CachedAsyncImage(urlString: movie.thumbnail, contentMode: .fill, maxPixelSize: 480)
                    }
                    .clipped()

                // Subtle edge vignette only at bottom for progress bar / ribbon readability
                LinearGradient(
                    colors: [Color.clear, Color.black.opacity(0.45)],
                    startPoint: .center,
                    endPoint: .bottom
                )
                .allowsHitTesting(false)

                // Minimal Top-Right Watchlist Toggle & Bottom-Left Ribbon
                VStack {
                    HStack {
                        Spacer(minLength: 4)

                        Button {
                            withAnimation(.snappy) {
                                _ = store.toggleFavorite(movie)
                            }
                        } label: {
                            Image(systemName: isFavorite ? "heart.fill" : "heart")
                                .font(.system(size: 10.5, weight: .semibold))
                                .foregroundStyle(isFavorite ? AppDesign.heartPink : Color.white.opacity(0.92))
                                .symbolEffect(.bounce, value: isFavorite)
                                .frame(width: 26, height: 26)
                                .background(
                                    isFavorite
                                        ? AppDesign.heartPink.opacity(0.28)
                                        : Color.black.opacity(0.46),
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

                    if let ribbon = movie.ribbon, !ribbon.isEmpty {
                        HStack {
                            Text(ribbon)
                                .font(.system(size: 9, weight: .bold))
                                .foregroundStyle(Color.white)
                                .lineLimit(1)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(Color.black.opacity(0.62), in: Capsule())
                            Spacer()
                        }
                    }
                }
                .padding(7)

                // Watch Progress Bar (Zero-overhead GPU bar)
                if let progress = watchProgress {
                    VStack {
                        Spacer()
                        LightweightProgressBar(progress: progress.clampedProgress, tint: store.accentColor)
                    }
                }
            }
            .aspectRatio(16 / 9, contentMode: .fit)
            .clipShape(RoundedRectangle(cornerRadius: AppDesign.cardCornerRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: AppDesign.cardCornerRadius, style: .continuous)
                    .stroke(
                        colorScheme == .dark ? Color.white.opacity(0.10) : Color.black.opacity(0.08),
                        lineWidth: 0.5
                    )
            )

            // 2. Apple TV Frameless Editorial Title & Metadata (with Optional Top Chart Rank)
            HStack(alignment: .top, spacing: 8) {
                if let rank {
                    Text("\(rank)")
                        .font(.system(size: 28, weight: .heavy, design: .rounded).monospacedDigit())
                        .foregroundStyle(.secondary.opacity(0.75))
                        .lineLimit(1)
                        .fixedSize()
                }

                VStack(alignment: .leading, spacing: 2.5) {
                    Text(movie.title)
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.primary)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)

                    if !metadataLine.isEmpty {
                        Text(metadataLine)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .topLeading)
            }
            .padding(.horizontal, 2)
        }
        .frame(width: fixedWidth)
    }
}

// MARK: - Subtle Apple TV Card Press

struct CardPressButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.97 : 1.0)
            .animation(.snappy(duration: 0.20), value: configuration.isPressed)
    }
}
