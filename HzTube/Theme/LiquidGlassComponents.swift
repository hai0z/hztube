import SwiftUI

// MARK: - Wrapping Flow Layout (Native SwiftUI Layout Protocol)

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

// MARK: - Brand Wordmark

struct BrandWordmarkView: View {
    var badgeText: String? = "ORIGINAL"
    var fontSize: CGFloat = 24
    @Environment(AppStore.self) private var store

    var body: some View {
        HStack(spacing: 7) {
            HStack(spacing: 0) {
                Text("hz")
                    .font(.system(size: fontSize, weight: .black, design: .rounded))
                    .foregroundStyle(.primary)
                Text("tv")
                    .font(.system(size: fontSize, weight: .black, design: .rounded))
                    .italic()
                    .foregroundStyle(store.accentColor)
                Text("+")
                    .font(.system(size: fontSize * 0.85, weight: .heavy, design: .rounded))
                    .foregroundStyle(store.accentColor)
            }

            if let badgeText {
                Text(badgeText)
                    .font(.system(size: 9, weight: .heavy, design: .rounded))
                    .tracking(0.8)
                    .foregroundStyle(store.accentColor)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3)
                    .background(store.accentColor.opacity(0.16), in: Capsule())
                    .overlay(
                        Capsule()
                            .strokeBorder(store.accentColor.opacity(0.4), lineWidth: 0.75)
                    )
            }
        }
    }
}

// MARK: - Incognito Toolbar Button

struct IncognitoToolbarButton: View {
    var showLabel: Bool = false
    @Environment(AppStore.self) private var store

    var body: some View {
        Button {
            withAnimation(.spring(response: 0.4, dampingFraction: 0.78)) {
                store.toggleIncognito()
            }
        } label: {
            HStack(spacing: 5) {
                Image(systemName: store.isIncognito ? "eye.slash.fill" : "eyeglasses")
                    .font(.system(size: 14, weight: .semibold))
                    .symbolEffect(.bounce, value: store.isIncognito)
                if showLabel {
                    Text("Ẩn danh")
                        .font(.caption.weight(.semibold))
                }
            }
            .foregroundStyle(store.isIncognito ? AppDesign.incognitoPurple : Color.primary)
        }
        .tint(store.isIncognito ? AppDesign.incognitoPurple : nil)
        .accessibilityLabel(store.isIncognito ? "Tắt chế độ ẩn danh" : "Bật chế độ ẩn danh")
    }
}

// MARK: - Section Header

struct SectionHeaderView: View {
    let title: String
    var subtitle: String?
    var icon: String?
    var actionTitle: String?
    var actionDestructive: Bool = false
    var action: (() -> Void)?

    @Environment(AppStore.self) private var store

    var body: some View {
        HStack(alignment: .bottom, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    if let icon {
                        Image(systemName: icon)
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(store.accentColor)
                    }
                    Text(title)
                        .font(.title3.weight(.bold))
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

// MARK: - Liquid Glass Pill Badge

struct MediaGlassBadge: View {
    let text: String
    var icon: String?
    var tintColor: Color?
    var textColor: Color = .white

    var body: some View {
        HStack(spacing: 3.5) {
            if let icon {
                Image(systemName: icon)
                    .font(.system(size: 9, weight: .bold))
            }
            Text(text)
                .font(.system(size: 10, weight: .heavy, design: .rounded))
                .tracking(0.3)
        }
        .foregroundStyle(textColor)
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .glassEffect(
            tintColor.map { Glass.clear.tint($0) } ?? Glass.clear,
            in: Capsule()
        )
    }
}

// MARK: - Skeleton Loading Grid

struct MovieGridSkeletonView: View {
    var count: Int = 6
    private let columns = [
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12)
    ]

    var body: some View {
        LazyVGrid(columns: columns, spacing: 16) {
            ForEach(0..<count, id: \.self) { _ in
                VStack(alignment: .leading, spacing: 10) {
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(Color(.secondarySystemFill))
                        .aspectRatio(16 / 10, contentMode: .fit)
                        .overlay(ShimmerOverlay())
                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))

                    VStack(alignment: .leading, spacing: 6) {
                        RoundedRectangle(cornerRadius: 5)
                            .fill(Color(.secondarySystemFill))
                            .frame(height: 13)
                        RoundedRectangle(cornerRadius: 5)
                            .fill(Color(.tertiarySystemFill))
                            .frame(width: 105, height: 11)
                    }
                    .padding(.horizontal, 8)
                    .padding(.bottom, 10)
                }
                .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            }
        }
        .padding(.horizontal, AppDesign.horizontalPadding)
    }
}
