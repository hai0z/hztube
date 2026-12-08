import SwiftUI

// MARK: - Single Uniform Native iOS 16:9 Media Card (Photos / Files Minimalism)
// Zero stickers, zero colored badges, zero gradients covering the artwork.

struct MovieCardView: View {
    let movie: Movie
    let transitionID: String
    let namespace: Namespace.ID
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

    private var metadataText: String {
        var parts: [String] = []
        if let code = movie.code, !code.isEmpty {
            parts.append(code.uppercased())
        }
        if movie.isVietsub {
            parts.append("Vietsub")
        } else if movie.resolutionTag == "4K" {
            parts.append("4K")
        }
        if let view = movie.view, !view.isEmpty {
            parts.append(view)
        }
        return parts.joined(separator: " · ")
    }

    var body: some View {
        let destination = MovieDestination(movie: movie, transitionID: transitionID)

        NavigationLink(value: destination) {
            VStack(alignment: .leading, spacing: 6) {
                // 100% Unobstructed Sharp 16:9 Thumbnail
                ZStack(alignment: .bottom) {
                    Color(uiColor: .secondarySystemFill)
                        .aspectRatio(16 / 9, contentMode: .fit)
                        .overlay {
                            CachedAsyncImage(urlString: movie.thumbnail, contentMode: .fill, maxPixelSize: 480)
                        }
                        .clipped()

                    if let progress = watchProgress {
                        LightweightProgressBar(
                            progress: progress.clampedProgress,
                            tint: store.accentColor,
                            height: 2.5
                        )
                    }
                }
                .aspectRatio(16 / 9, contentMode: .fit)
                .clipShape(RoundedRectangle(cornerRadius: AppDesign.cardCornerRadius, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: AppDesign.cardCornerRadius, style: .continuous)
                        .stroke(
                            colorScheme == .dark ? Color.white.opacity(0.08) : Color.black.opacity(0.06),
                            lineWidth: 0.5
                        )
                )

                // Restrained Apple Typography
                VStack(alignment: .leading, spacing: 2) {
                    Text(movie.title)
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.primary)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)

                    HStack(spacing: 4) {
                        if isFavorite {
                            Image(systemName: "bookmark.fill")
                                .font(.system(size: 8.5, weight: .semibold))
                                .foregroundStyle(store.accentColor)
                        }
                        if !metadataText.isEmpty {
                            Text(metadataText)
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .topLeading)
            }
            .frame(width: fixedWidth)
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
                    isFavorite ? "Bỏ lưu" : "Lưu video",
                    systemImage: isFavorite ? "bookmark.slash" : "bookmark"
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
}

// MARK: - Clean Minimalist Continue Watching Card (Same 12pt Radius & Clean Frame)

struct ContinueWatchingCardView: View {
    let item: WatchProgress
    let destination: MovieDestination
    let namespace: Namespace.ID
    let onOpen: () -> Void
    let onDismiss: () -> Void

    @Environment(AppStore.self) private var store
    @Environment(\.colorScheme) private var colorScheme

    private var subtitleText: String {
        if let code = item.movie.code, !code.isEmpty {
            return "\(item.remainingText) · \(code.uppercased())"
        }
        return item.remainingText
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            ZStack(alignment: .topTrailing) {
                ZStack(alignment: .bottom) {
                    Color(uiColor: .secondarySystemFill)
                        .frame(width: 210, height: 118)
                        .overlay {
                            CachedAsyncImage(urlString: item.movie.thumbnail, contentMode: .fill, maxPixelSize: 480)
                        }
                        .clipped()

                    LightweightProgressBar(
                        progress: item.clampedProgress,
                        tint: store.accentColor,
                        height: 2.5
                    )
                }
                .frame(width: 210, height: 118)
                .clipShape(RoundedRectangle(cornerRadius: AppDesign.cardCornerRadius, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: AppDesign.cardCornerRadius, style: .continuous)
                        .stroke(
                            colorScheme == .dark ? Color.white.opacity(0.08) : Color.black.opacity(0.06),
                            lineWidth: 0.5
                        )
                )

                Button(action: onDismiss) {
                    Image(systemName: "xmark")
                        .font(.system(size: 9.5, weight: .bold))
                        .foregroundStyle(Color.white)
                        .frame(width: 22, height: 22)
                        .background(Color.black.opacity(0.50), in: Circle())
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .padding(6)
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(item.movie.title)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.primary)
                    .lineLimit(1)

                Text(subtitleText)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            .frame(width: 210, alignment: .leading)
        }
        .contentShape(RoundedRectangle(cornerRadius: AppDesign.cardCornerRadius, style: .continuous))
        .onTapGesture {
            HapticEngine.selection()
            onOpen()
        }
        .matchedTransitionSource(id: destination.transitionID, in: namespace)
    }
}

// MARK: - Subtle Apple Card Press

struct CardPressButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(configuration.isPressed ? 0.78 : 1.0)
            .scaleEffect(configuration.isPressed ? 0.98 : 1.0)
            .animation(.easeOut(duration: 0.16), value: configuration.isPressed)
    }
}
