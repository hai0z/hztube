import SwiftUI

struct PrivacyOverlayView: View {
    @Environment(AppStore.self) private var store

    var body: some View {
        ZStack {
            Rectangle()
                .fill(.ultraThinMaterial)
                .ignoresSafeArea()

            VStack(spacing: 14) {
                Image(systemName: "checkmark.shield.fill")
                    .font(.system(size: 36, weight: .semibold))
                    .foregroundStyle(store.accentColor)
                    .frame(width: 80, height: 80)
                    .glassEffect(.regular.tint(store.accentColor.opacity(0.22)), in: Circle())

                Text("HzTube")
                    .font(.title2.weight(.bold))
                    .foregroundStyle(.primary)

                Label("Bảo mật đa nhiệm", systemImage: "lock.fill")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 6)
                    .glassEffect(.regular, in: Capsule())

                Text("Nội dung đã được che chắn để bảo vệ quyền riêng tư.")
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
