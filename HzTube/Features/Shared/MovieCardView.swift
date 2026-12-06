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

    private var is4KTitle: Bool {
        movie.resolutionTag == "4K"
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

    // MARK: - Rich Cinema 16:9 Card (Specular Rim, Crisp Micro-Badges, Locked 120Hz)

    private var cardContent: some View {
        VStack(alignment: .leading, spacing: 8) {
            // 1. Crisp 16:9 Cinema Frame
            ZStack(alignment: .bottom) {
                Color(uiColor: .secondarySystemFill)
                    .aspectRatio(16 / 9, contentMode: .fit)
                    .overlay {
                        CachedAsyncImage(urlString: movie.thumbnail, contentMode: .fill, maxPixelSize: 480)
                    }
                    .clipped()

                // Delicate bottom edge gradient ONLY on bottom 34% for micro-badge contrast
                LinearGradient(
                    colors: [Color.clear, Color.black.opacity(0.62)],
                    startPoint: UnitPoint(x: 0.5, y: 0.62),
                    endPoint: .bottom
                )
                .allowsHitTesting(false)

                // Crisp Micro-Badges at Bottom Edge (never covers faces in upper 70%)
                VStack(spacing: 0) {
                    Spacer()

                    HStack(alignment: .center, spacing: 4) {
                        if let code = movie.code, !code.isEmpty {
                            Text(code.uppercased())
                                .font(.system(size: 9, weight: .bold).monospacedDigit())
                                .foregroundStyle(Color.white)
                                .lineLimit(1)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2.5)
                                .background(Color.black.opacity(0.62), in: Capsule())
                        }

                        Spacer(minLength: 2)

                        if movie.isVietsub {
                            Text("SUB")
                                .font(.system(size: 8.5, weight: .heavy))
                                .foregroundStyle(Color.white)
                                .padding(.horizontal, 5.5)
                                .padding(.vertical, 2.5)
                                .background(store.accentColor.opacity(0.92), in: Capsule())
                        } else if is4KTitle {
                            Text("4K")
                                .font(.system(size: 8.5, weight: .heavy))
                                .foregroundStyle(Color.black)
                                .padding(.horizontal, 5.5)
                                .padding(.vertical, 2.5)
                                .background(Color.white.opacity(0.92), in: Capsule())
                        }
                    }
                    .padding(.horizontal, 7)
                    .padding(.bottom, watchProgress != nil ? 7 : 6)
                    .allowsHitTesting(false)

                    if let progress = watchProgress {
                        LightweightProgressBar(progress: progress.clampedProgress, tint: store.accentColor)
                    }
                }
            }
            .aspectRatio(16 / 9, contentMode: .fit)
            .clipShape(RoundedRectangle(cornerRadius: AppDesign.cardCornerRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: AppDesign.cardCornerRadius, style: .continuous)
                    .stroke(
                        LinearGradient(
                            colors: colorScheme == .dark
                                ? [Color.white.opacity(0.22), Color.white.opacity(0.05)]
                                : [Color.black.opacity(0.10), Color.black.opacity(0.04)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 0.6
                    )
            )

            // 2. Editorial Typography Row (with Stylized Gradient Rank for Top Charts)
            HStack(alignment: .top, spacing: 8) {
                if let rank {
                    Text("\(rank)")
                        .font(.system(size: 30, weight: .heavy, design: .rounded).monospacedDigit())
                        .foregroundStyle(
                            LinearGradient(
                                colors: [Color.primary, Color.secondary.opacity(0.45)],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .lineLimit(1)
                        .fixedSize()
                }

                VStack(alignment: .leading, spacing: 3) {
                    Text(movie.title)
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.primary)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)

                    HStack(spacing: 5) {
                        if isFavorite {
                            Image(systemName: "heart.fill")
                                .font(.system(size: 8.5, weight: .bold))
                                .foregroundStyle(AppDesign.heartPink)
                        }

                        if let view = movie.view, !view.isEmpty {
                            HStack(spacing: 2.5) {
                                Image(systemName: "eye")
                                    .font(.system(size: 8.5, weight: .medium))
                                Text(view)
                                    .font(.caption2)
                                    .lineLimit(1)
                            }
                            .foregroundStyle(.secondary)
                        } else if let ribbon = movie.ribbon, !ribbon.isEmpty {
                            Text(ribbon)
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
            .scaleEffect(configuration.isPressed ? 0.965 : 1.0)
            .animation(.snappy(duration: 0.20), value: configuration.isPressed)
    }
}
