import SwiftUI

// MARK: - 1. Cinema 16:9 Media Card (Infuse 8 × Apple TV+, Locked 120Hz)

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

    private var cardContent: some View {
        VStack(alignment: .leading, spacing: 8) {
            // Crisp 16:9 Artwork with Top Specular Rim & Delicate Bottom Micro-Badges
            ZStack(alignment: .bottom) {
                Color(uiColor: .secondarySystemFill)
                    .aspectRatio(16 / 9, contentMode: .fit)
                    .overlay {
                        CachedAsyncImage(urlString: movie.thumbnail, contentMode: .fill, maxPixelSize: 480)
                    }
                    .clipped()

                LinearGradient(
                    colors: [Color.clear, Color.black.opacity(0.64)],
                    startPoint: UnitPoint(x: 0.5, y: 0.58),
                    endPoint: .bottom
                )
                .allowsHitTesting(false)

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
                                .background(Color.white.opacity(0.94), in: Capsule())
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
                                ? [Color.white.opacity(0.22), Color.white.opacity(0.04)]
                                : [Color.black.opacity(0.10), Color.black.opacity(0.03)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 0.6
                    )
            )

            // Editorial Typography (Optional Apple TV+ Top Chart Numeral)
            HStack(alignment: .top, spacing: 8) {
                if let rank {
                    Text("\(rank)")
                        .font(.system(size: 32, weight: .heavy, design: .rounded).monospacedDigit())
                        .foregroundStyle(
                            LinearGradient(
                                colors: [Color.primary, Color.secondary.opacity(0.42)],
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

// MARK: - 2. Apple TV+ Wide Editorial Feature Card (Breaks Grid Monotony)

struct EditorialSpotlightCard: View {
    let movie: Movie
    let eyebrow: String
    let transitionID: String
    let namespace: Namespace.ID
    let onOpen: (MovieDestination) -> Void

    @Environment(AppStore.self) private var store

    private var isFavorite: Bool {
        store.isFavorite(movie.url)
    }

    var body: some View {
        let destination = MovieDestination(movie: movie, transitionID: transitionID)

        Button {
            HapticEngine.selection()
            onOpen(destination)
        } label: {
            ZStack(alignment: .bottomLeading) {
                Color.black
                    .aspectRatio(16 / 10, contentMode: .fit)
                    .overlay {
                        CachedAsyncImage(urlString: movie.thumbnail, contentMode: .fill, maxPixelSize: 960)
                    }
                    .clipped()

                LinearGradient(
                    stops: [
                        .init(color: Color.clear, location: 0.0),
                        .init(color: Color.black.opacity(0.22), location: 0.45),
                        .init(color: Color.black.opacity(0.88), location: 1.0)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .allowsHitTesting(false)

                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 6) {
                        Text(eyebrow.uppercased())
                            .font(.system(size: 10, weight: .heavy))
                            .tracking(0.6)
                            .foregroundStyle(store.theme.secondary)

                        if let code = movie.code, !code.isEmpty {
                            Text("· \(code.uppercased())")
                                .font(.system(size: 10, weight: .bold).monospacedDigit())
                                .foregroundStyle(Color.white.opacity(0.78))
                        }

                        Spacer()

                        if movie.isVietsub {
                            Text("VIETSUB")
                                .font(.system(size: 9, weight: .heavy))
                                .foregroundStyle(Color.white)
                                .padding(.horizontal, 7)
                                .padding(.vertical, 3)
                                .background(store.accentColor.opacity(0.92), in: Capsule())
                        }
                    }

                    Text(movie.title)
                        .font(.headline.weight(.bold))
                        .foregroundStyle(Color.white)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)

                    HStack(spacing: 10) {
                        HStack(spacing: 5) {
                            Image(systemName: "play.fill")
                                .font(.caption2.weight(.bold))
                            Text("Xem ngay")
                                .font(.caption.weight(.bold))
                        }
                        .foregroundStyle(Color.black)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 7)
                        .background(Color.white, in: Capsule())

                        if let view = movie.view, !view.isEmpty {
                            HStack(spacing: 4) {
                                Image(systemName: "eye.fill")
                                    .font(.system(size: 10))
                                Text("\(view) lượt xem")
                                    .font(.caption2.weight(.medium))
                            }
                            .foregroundStyle(Color.white.opacity(0.76))
                        }

                        Spacer()

                        if isFavorite {
                            Image(systemName: "heart.fill")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(AppDesign.heartPink)
                        }
                    }
                    .padding(.top, 2)
                }
                .padding(16)
            }
            .aspectRatio(16 / 10, contentMode: .fit)
            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .stroke(
                        LinearGradient(
                            colors: [Color.white.opacity(0.28), Color.white.opacity(0.05)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 0.7
                    )
            )
            .shadow(color: Color.black.opacity(0.26), radius: 14, y: 6)
        }
        .buttonStyle(CardPressButtonStyle())
        .matchedTransitionSource(id: transitionID, in: namespace)
    }
}

// MARK: - 3. Apple TV+ Continue Watching ("Up Next") Widescreen Card

struct ContinueWatchingCardView: View {
    let item: WatchProgress
    let destination: MovieDestination
    let namespace: Namespace.ID
    let onOpen: () -> Void
    let onDismiss: () -> Void

    @Environment(AppStore.self) private var store
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            ZStack {
                Color(uiColor: .secondarySystemFill)
                    .frame(width: 252, height: 142)
                    .overlay {
                        CachedAsyncImage(urlString: item.movie.thumbnail, contentMode: .fill, maxPixelSize: 540)
                    }
                    .clipped()

                LinearGradient(
                    colors: [Color.clear, Color.black.opacity(0.70)],
                    startPoint: .center,
                    endPoint: .bottom
                )
                .allowsHitTesting(false)

                VStack {
                    HStack {
                        Spacer()
                        Button(action: onDismiss) {
                            Image(systemName: "xmark")
                                .font(.system(size: 10, weight: .bold))
                                .foregroundStyle(Color.white)
                                .frame(width: 24, height: 24)
                                .background(Color.black.opacity(0.56), in: Circle())
                                .overlay(
                                    Circle()
                                        .stroke(Color.white.opacity(0.22), lineWidth: 0.5)
                                )
                                .contentShape(Circle())
                        }
                        .buttonStyle(.plain)
                    }

                    Spacer()

                    HStack(spacing: 5) {
                        HStack(spacing: 4) {
                            Image(systemName: "play.fill")
                                .font(.system(size: 8.5, weight: .bold))
                            Text(item.remainingText)
                                .font(.system(size: 10, weight: .bold))
                        }
                        .foregroundStyle(Color.white)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3.5)
                        .background(Color.black.opacity(0.64), in: Capsule())

                        Spacer()
                    }
                    .padding(.bottom, 6)
                    .allowsHitTesting(false)
                }
                .padding(.horizontal, 9)
                .padding(.top, 8)
                .padding(.bottom, 4)

                VStack {
                    Spacer()
                    LightweightProgressBar(progress: item.clampedProgress, tint: store.accentColor, height: 3)
                }
            }
            .frame(width: 252, height: 142)
            .clipShape(RoundedRectangle(cornerRadius: AppDesign.cardCornerRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: AppDesign.cardCornerRadius, style: .continuous)
                    .stroke(
                        LinearGradient(
                            colors: colorScheme == .dark
                                ? [Color.white.opacity(0.22), Color.white.opacity(0.04)]
                                : [Color.black.opacity(0.10), Color.black.opacity(0.03)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 0.6
                    )
            )

            VStack(alignment: .leading, spacing: 2) {
                Text(item.movie.title)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.primary)
                    .lineLimit(1)

                if let code = item.movie.code, !code.isEmpty {
                    Text(code.uppercased())
                        .font(.caption2.weight(.semibold).monospacedDigit())
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
            .padding(.horizontal, 2)
            .frame(width: 252, alignment: .leading)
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
            .scaleEffect(configuration.isPressed ? 0.965 : 1.0)
            .animation(.snappy(duration: 0.20), value: configuration.isPressed)
    }
}
