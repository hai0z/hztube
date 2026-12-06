import SwiftUI

// MARK: - Subtle Cinema Spotlight Canvas (Apple TV+ Atmospheric Top Glow, GPU-Cached 120Hz)

enum AppSurfaceStyle {
    case media
    case grouped
}

struct CinemaAmbientBackground: View {
    let theme: CinemaTheme
    var style: AppSurfaceStyle = .media
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let base = style == .media
            ? Color(uiColor: .systemBackground)
            : Color(uiColor: .systemGroupedBackground)
        let isDark = colorScheme == .dark

        ZStack(alignment: .top) {
            base

            RadialGradient(
                colors: [
                    theme.primary.opacity(isDark ? 0.24 : 0.11),
                    theme.secondary.opacity(isDark ? 0.08 : 0.04),
                    Color.clear
                ],
                center: UnitPoint(x: 0.5, y: -0.05),
                startRadius: 10,
                endRadius: 340
            )
            .frame(height: 360)
        }
        .drawingGroup(opaque: true)
        .ignoresSafeArea()
    }
}

// MARK: - Authentic Apple Settings 29x29 Rounded-Square Icon Badge

struct SettingsIconBadge: View {
    let systemName: String
    let color: Color

    var body: some View {
        Image(systemName: systemName)
            .font(.system(size: 14, weight: .semibold))
            .foregroundStyle(Color.white)
            .frame(width: 29, height: 29)
            .background(color.gradient)
            .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
    }
}

// MARK: - Clean Apple Toolbar Incognito Toggle

struct IncognitoToolbarButton: View {
    @Environment(AppStore.self) private var store

    var body: some View {
        Button {
            withAnimation(.snappy) {
                store.toggleIncognito()
            }
        } label: {
            Image(systemName: store.isIncognito ? "eye.slash.fill" : "eyeglasses")
                .symbolEffect(.bounce, value: store.isIncognito)
        }
        .tint(store.isIncognito ? AppDesign.incognitoPurple : nil)
        .accessibilityLabel(store.isIncognito ? "Tắt chế độ ẩn danh" : "Bật chế độ ẩn danh")
    }
}

// MARK: - Floating Liquid Glass Toast Capsule (LoL Tracker Pattern)

struct FloatingToastBanner: View {
    let toast: ToastMessage
    let accent: Color
    let onDismiss: () -> Void

    private var dotColor: Color {
        switch toast.tone {
        case .accent: return accent
        case .success: return AppDesign.successGreen
        case .warning: return AppDesign.vietsubGold
        case .incognito: return AppDesign.incognitoPurple
        }
    }

    var body: some View {
        Button(action: onDismiss) {
            HStack(spacing: 10) {
                Image(systemName: toast.icon)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(dotColor)

                Text(toast.text)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.primary)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)

                Spacer(minLength: 4)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .background {
                Capsule()
                    .fill(Color.clear)
                    .glassEffect(.regular, in: Capsule())
                    .allowsHitTesting(false)
            }
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Apple TV+ Editorial Section Header (Bold Display Title + Chevron Affordance)

struct SectionHeaderView: View {
    let title: String
    var subtitle: String?
    var actionTitle: String?
    var actionDestructive: Bool = false
    var action: (() -> Void)?

    @Environment(AppStore.self) private var store

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                if let action, actionTitle == nil {
                    Button(action: action) {
                        HStack(spacing: 4) {
                            Text(title)
                                .font(.title2.weight(.bold))
                                .foregroundStyle(.primary)
                            Image(systemName: "chevron.right")
                                .font(.subheadline.weight(.bold))
                                .foregroundStyle(.secondary)
                        }
                    }
                    .buttonStyle(.plain)
                } else {
                    Text(title)
                        .font(.title2.weight(.bold))
                        .foregroundStyle(.primary)
                }

                if let subtitle {
                    Text(subtitle)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            Spacer(minLength: 8)

            if let actionTitle, let action {
                Button(action: action) {
                    HStack(spacing: 3) {
                        Text(actionTitle)
                            .font(.subheadline.weight(.semibold))
                        if !actionDestructive {
                            Image(systemName: "chevron.right")
                                .font(.caption2.weight(.bold))
                        }
                    }
                    .foregroundStyle(actionDestructive ? Color.secondary : store.accentColor)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, AppDesign.horizontalPadding)
    }
}

// MARK: - Zero-Overhead GPU Progress Bar (Replaces UIProgressView in Scrolling Cards)

struct LightweightProgressBar: View {
    let progress: Double
    let tint: Color
    var height: CGFloat = 3

    var body: some View {
        let clamped = min(1.0, max(0.0, progress))
        ZStack(alignment: .leading) {
            Rectangle()
                .fill(Color.white.opacity(0.24))

            Rectangle()
                .fill(tint)
                .scaleEffect(x: max(0.001, clamped), y: 1, anchor: .leading)
        }
        .frame(height: height)
        .allowsHitTesting(false)
    }
}

// MARK: - Media Overlay Liquid Glass Pill (Used ONLY over Static Artwork / Video)

struct MediaGlassBadge: View {
    let text: String
    var icon: String?
    var tintColor: Color?
    var textColor: Color = .white

    var body: some View {
        HStack(spacing: 3.5) {
            if let icon {
                Image(systemName: icon)
                    .font(.system(size: 9, weight: .semibold))
            }
            Text(text)
                .font(.caption2.weight(.semibold))
        }
        .foregroundStyle(textColor)
        .padding(.horizontal, 8)
        .padding(.vertical, 3.5)
        .glassEffect(
            tintColor.map { Glass.clear.tint($0) } ?? Glass.clear,
            in: Capsule()
        )
    }
}

// MARK: - Wrapping Flow Layout

struct FlowLayout: Layout {
    var horizontalSpacing: CGFloat = 8
    var verticalSpacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxWidth = proposal.width ?? .infinity
        let layout = computeRows(maxWidth: maxWidth, subviews: subviews)
        return CGSize(width: min(maxWidth, layout.maxRowWidth), height: layout.totalHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let layout = computeRows(maxWidth: bounds.width, subviews: subviews)
        var y = bounds.minY
        for row in layout.rows {
            var x = bounds.minX
            for item in row.items {
                let itemY = y + (row.height - item.size.height) / 2
                item.subview.place(
                    at: CGPoint(x: x, y: itemY),
                    proposal: ProposedViewSize(item.size)
                )
                x += item.size.width + horizontalSpacing
            }
            y += row.height + verticalSpacing
        }
    }

    private struct RowItem {
        let subview: LayoutSubview
        let size: CGSize
    }

    private struct Row {
        var items: [RowItem] = []
        var width: CGFloat = 0
        var height: CGFloat = 0
    }

    private func computeRows(maxWidth: CGFloat, subviews: Subviews) -> (rows: [Row], totalHeight: CGFloat, maxRowWidth: CGFloat) {
        var rows: [Row] = []
        var current = Row()

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            let needed = current.items.isEmpty ? size.width : current.width + horizontalSpacing + size.width
            if needed > maxWidth && !current.items.isEmpty {
                rows.append(current)
                current = Row()
            }
            if !current.items.isEmpty {
                current.width += horizontalSpacing
            }
            current.items.append(RowItem(subview: subview, size: size))
            current.width += size.width
            current.height = max(current.height, size.height)
        }

        if !current.items.isEmpty {
            rows.append(current)
        }

        let totalHeight = rows.enumerated().reduce(CGFloat(0)) { partial, pair in
            partial + pair.element.height + (pair.offset > 0 ? verticalSpacing : 0)
        }
        let maxRowWidth = rows.map(\.width).max() ?? 0
        return (rows, totalHeight, maxRowWidth)
    }
}

// MARK: - Clean Apple TV 16:9 Skeleton Grid

struct MovieGridSkeletonView: View {
    var count: Int = 6
    private let columns = [
        GridItem(.flexible(), spacing: 14),
        GridItem(.flexible(), spacing: 14)
    ]

    var body: some View {
        LazyVGrid(columns: columns, spacing: 18) {
            ForEach(0..<count, id: \.self) { _ in
                VStack(alignment: .leading, spacing: 7) {
                    Color(uiColor: .tertiarySystemFill)
                        .aspectRatio(16 / 9, contentMode: .fit)
                        .clipShape(RoundedRectangle(cornerRadius: AppDesign.cardCornerRadius, style: .continuous))

                    RoundedRectangle(cornerRadius: 4)
                        .fill(Color(uiColor: .tertiarySystemFill))
                        .frame(height: 12)
                    RoundedRectangle(cornerRadius: 4)
                        .fill(Color(uiColor: .quaternarySystemFill))
                        .frame(width: 92, height: 10)
                }
            }
        }
        .padding(.horizontal, AppDesign.horizontalPadding)
        .redacted(reason: .placeholder)
    }
}
