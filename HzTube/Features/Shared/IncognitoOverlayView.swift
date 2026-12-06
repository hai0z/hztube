import SwiftUI

struct IncognitoOverlayView: View {
    let mode: IncognitoEffectMode
    let onDismiss: () -> Void

    @State private var appeared = false
    @State private var ringsExpanded = false
    @State private var textShown = false

    private var isActivate: Bool { mode == .activate }

    private var primaryColor: Color {
        isActivate ? AppDesign.incognitoPurple : Color(hex: "#10B981")
    }

    private var secondaryColor: Color {
        isActivate ? Color(hex: "#C084FC") : Color(hex: "#34D399")
    }

    var body: some View {
        ZStack {
            // Frosted Deep Glass Backdrop
            Rectangle()
                .fill(.ultraThinMaterial)
                .ignoresSafeArea()

            RadialGradient(
                colors: [
                    primaryColor.opacity(0.32),
                    primaryColor.opacity(0.10),
                    .clear
                ],
                center: .center,
                startRadius: 20,
                endRadius: 340
            )
            .ignoresSafeArea()

            VStack(spacing: 24) {
                Spacer()

                // Expanding Liquid Glass Shockwave Rings + Central Emblem
                ZStack {
                    ForEach(0..<3, id: \.self) { index in
                        Circle()
                            .stroke(
                                index == 0 ? secondaryColor : primaryColor.opacity(0.75),
                                lineWidth: index == 2 ? 1.5 : 2
                            )
                            .frame(width: 120, height: 120)
                            .scaleEffect(ringsExpanded ? CGFloat(1.9 + Double(index) * 0.65) : 0.45)
                            .opacity(ringsExpanded ? 0 : 0.85)
                            .animation(
                                .easeOut(duration: 0.85 + Double(index) * 0.14)
                                    .delay(Double(index) * 0.08),
                                value: ringsExpanded
                            )
                    }

                    Image(systemName: isActivate ? "eye.slash.fill" : "eye.fill")
                        .font(.system(size: 46, weight: .semibold))
                        .foregroundStyle(.white)
                        .symbolEffect(.bounce, value: appeared)
                        .frame(width: 112, height: 112)
                        .glassEffect(
                            .regular.tint(primaryColor.opacity(0.75)),
                            in: Circle()
                        )
                        .shadow(color: primaryColor.opacity(0.55), radius: 26, y: 8)
                        .scaleEffect(appeared ? 1.0 : 0.35)
                        .rotationEffect(.degrees(appeared ? 0 : -12))
                        .animation(.spring(response: 0.48, dampingFraction: 0.62), value: appeared)
                }

                // Cinematic Status Block
                VStack(spacing: 10) {
                    HStack(spacing: 6) {
                        Circle()
                            .fill(isActivate ? Color(hex: "#34D399") : Color(hex: "#60A5FA"))
                            .frame(width: 7, height: 7)
                        Text(isActivate ? "STEALTH MODE ACTIVATED" : "NORMAL MODE RESTORED")
                            .font(.caption2.weight(.heavy))
                            .tracking(1.1)
                            .foregroundStyle(.white.opacity(0.95))
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 6)
                    .glassEffect(.regular.tint(primaryColor.opacity(0.35)), in: Capsule())

                    Text(isActivate ? "CHẾ ĐỘ ẨN DANH" : "ĐÃ TẮT ẨN DANH")
                        .font(.title.weight(.black))
                        .foregroundStyle(.primary)

                    Text(
                        isActivate
                            ? "Lịch sử xem & tìm kiếm đã được khóa bảo mật"
                            : "Lịch sử xem & tiến độ video đã được mở trở lại"
                    )
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)

                    HStack(spacing: 12) {
                        Label(
                            isActivate ? "Không lưu lịch sử" : "Đang lưu lịch sử",
                            systemImage: isActivate ? "checkmark.shield.fill" : "clock.fill"
                        )
                        Text("•")
                            .foregroundStyle(.tertiary)
                        Label(
                            isActivate ? "Không lưu tiến độ" : "Ghi nhớ tiến độ",
                            systemImage: isActivate ? "eye.slash" : "play.circle.fill"
                        )
                    }
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(secondaryColor)
                    .padding(.top, 4)
                }
                .opacity(textShown ? 1 : 0)
                .offset(y: textShown ? 0 : 18)
                .animation(.spring(response: 0.45, dampingFraction: 0.8), value: textShown)

                Spacer()

                Text("Chạm vào màn hình để tiếp tục")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .padding(.bottom, 34)
            }
            .padding(.horizontal, 24)
        }
        .contentShape(Rectangle())
        .onTapGesture {
            dismiss()
        }
        .task(id: mode) {
            appeared = false
            ringsExpanded = false
            textShown = false

            await Task.yield()
            appeared = true
            ringsExpanded = true

            try? await Task.sleep(for: .milliseconds(160))
            textShown = true

            try? await Task.sleep(for: .milliseconds(220))
            HapticEngine.notification(.success)

            let delayMs = isActivate ? 1450 : 1250
            try? await Task.sleep(for: .milliseconds(delayMs))
            if !Task.isCancelled {
                dismiss()
            }
        }
        .transition(.opacity.animation(.easeInOut(duration: 0.22)))
    }

    private func dismiss() {
        withAnimation(.easeOut(duration: 0.22)) {
            onDismiss()
        }
    }
}
