import SwiftUI

struct PrivacyOverlayView: View {
    @Environment(AppStore.self) private var store

    var body: some View {
        ZStack {
            Rectangle()
                .fill(.ultraThinMaterial)
                .ignoresSafeArea()

            VStack(spacing: 16) {
                Image(systemName: "checkmark.shield.fill")
                    .font(.system(size: 38, weight: .semibold))
                    .foregroundStyle(store.accentColor)
                    .frame(width: 84, height: 84)
                    .glassEffect(.regular.tint(store.accentColor.opacity(0.22)), in: Circle())

                BrandWordmarkView(badgeText: nil, fontSize: 28)

                HStack(spacing: 6) {
                    Image(systemName: "lock.fill")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(store.accentColor)
                    Text("BẢO MẬT ĐA NHIỆM")
                        .font(.caption2.weight(.heavy))
                        .tracking(0.8)
                        .foregroundStyle(.secondary)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 7)
                .glassEffect(.regular, in: Capsule())

                Text("Nội dung đã được che chắn để bảo vệ quyền riêng tư")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 260)
            }
            .padding(28)
        }
        .transition(.opacity.animation(.easeOut(duration: 0.16)))
    }
}
