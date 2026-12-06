import SwiftUI
import UIKit

// MARK: - Color Hex Helper

extension Color {
    init(hex: String, opacity: Double = 1.0) {
        let cleaned = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: cleaned).scanHexInt64(&int)
        let r, g, b: UInt64
        switch cleaned.count {
        case 3:
            (r, g, b) = ((int >> 8) * 17, (int >> 4 & 0xF) * 17, (int & 0xF) * 17)
        case 6:
            (r, g, b) = ((int >> 16) & 0xFF, (int >> 8) & 0xFF, int & 0xFF)
        default:
            (r, g, b) = (200, 125, 85)
        }
        self.init(
            .sRGB,
            red: Double(r) / 255.0,
            green: Double(g) / 255.0,
            blue: Double(b) / 255.0,
            opacity: opacity
        )
    }
}

// MARK: - Apple HIG Design Tokens

enum AppDesign {
    static let incognitoPurple = Color(hex: "BF5AF2")
    static let vietsubGold = Color(hex: "FF9F0A")
    static let heartPink = Color(hex: "FF375F")
    static let successGreen = Color(hex: "30D158")
    static let warningYellow = Color(hex: "FFD60A")
    static let dangerRed = Color(hex: "FF453A")

    static let cardCornerRadius: CGFloat = 10
    static let spotlightCornerRadius: CGFloat = 18
    static let sectionSpacing: CGFloat = 24
    static let horizontalPadding: CGFloat = 16
}

// MARK: - Haptic Engine

@MainActor
enum HapticEngine {
    static var isEnabled: Bool = true

    static func selection() {
        guard isEnabled else { return }
        let generator = UISelectionFeedbackGenerator()
        generator.prepare()
        generator.selectionChanged()
    }

    static func impact(_ style: UIImpactFeedbackGenerator.FeedbackStyle = .light) {
        guard isEnabled else { return }
        let generator = UIImpactFeedbackGenerator(style: style)
        generator.prepare()
        generator.impactOccurred()
    }

    static func notification(_ type: UINotificationFeedbackGenerator.FeedbackType) {
        guard isEnabled else { return }
        let generator = UINotificationFeedbackGenerator()
        generator.prepare()
        generator.notificationOccurred(type)
    }
}

// MARK: - Time Formatting Helpers

enum TimeFormatterHelper {
    static func formatPlaybackTime(_ seconds: Double) -> String {
        guard seconds.isFinite, !seconds.isNaN, seconds >= 0 else { return "00:00" }
        let total = Int(seconds)
        let h = total / 3600
        let m = (total % 3600) / 60
        let s = total % 60
        if h > 0 {
            return String(format: "%d:%02d:%02d", h, m, s)
        }
        return String(format: "%02d:%02d", m, s)
    }
}
