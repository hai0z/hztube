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

    private var subtitleLine: String {
        var parts: [String] = []
        if let code = movie.code, !code.isEmpty {
            parts.append(code)
        }
        if movie.isVietsub {
            parts.append("Vietsub")
        } else if let ribbon = movie.ribbon, !ribbon.isEmpty {
            parts.append(ribbon)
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
                Label("Xem ngay", systemImage: "play.fill")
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

    // MARK: - Museum-Clean Apple 16:9 Media Tile (Zero Clutter Over Artwork)

    private var cardContent: some View {
        VStack(alignment: .leading, spacing: 7) {
            // 1. 100% Unobstructed Crisp 16:9 Artwork
            ZStack(alignment: .bottom) {
                Color(uiColor: .tertiarySystemFill)
                    .aspectRatio(16 / 9, contentMode: .fit)
                    .overlay {
                        CachedAsyncImage(urlString: movie.thumbnail, contentMode: .fill, maxPixelSize: 480)
                    }
                    .clipped()

                if let progress = watchProgress {
                    LightweightProgressBar(progress: progress.clampedProgress, tint: store.accentColor)
                }
            }
            .aspectRatio(16 / 9, contentMode: .fit)
            .clipShape(RoundedRectangle(cornerRadius: AppDesign.cardCornerRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: AppDesign.cardCornerRadius, style: .continuous)
                    .stroke(
                        colorScheme == .dark ? Color.white.opacity(0.09) : Color.black.opacity(0.07),
                        lineWidth: 0.5
                    )
            )

            // 2. Clean Apple SF Pro Typography Below Artwork
            HStack(alignment: .top, spacing: 8) {
                if let rank {
                    Text("\(rank)")
                        .font(.system(size: 26, weight: .bold, design: .rounded).monospacedDigit())
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .fixedSize()
                }

                VStack(alignment: .leading, spacing: 2.5) {
                    Text(movie.title)
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.primary)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)

                    HStack(spacing: 4) {
                        if isFavorite {
                            Image(systemName: "heart.fill")
                                .font(.system(size: 8.5, weight: .semibold))
                                .foregroundStyle(AppDesign.heartPink)
                        }
                        if !subtitleLine.isEmpty {
                            Text(subtitleLine)
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .topLeading)
            }
            .padding(.horizontal, 1)
        }
        .frame(width: fixedWidth)
    }
}

// MARK: - Subtle Apple Card Press

struct CardPressButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.97 : 1.0)
            .animation(.snappy(duration: 0.20), value: configuration.isPressed)
    }
}
