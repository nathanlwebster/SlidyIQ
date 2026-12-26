import SwiftUI
import UIKit

enum Theme {
    /// One color per puzzle color index 0...6. Chosen to stay distinct from each other
    /// on a dark background.
    static let tileColors: [Color] = [
        Color(hex: 0xFF4D6D), // coral
        Color(hex: 0xFF9F1C), // tangerine
        Color(hex: 0xFFD93D), // sun
        Color(hex: 0x2EE59D), // mint
        Color(hex: 0x1FB6FF), // lagoon
        Color(hex: 0x7B61FF), // indigo
        Color(hex: 0xE45CF5), // orchid
    ]

    static func tile(_ index: UInt8) -> Color { tileColors[Int(index) % tileColors.count] }

    static let backgroundTop = Color(hex: 0x0B0E24)
    static let backgroundBottom = Color(hex: 0x1A0F33)
    static let boardWell = Color.white.opacity(0.05)
    static let textPrimary = Color.white
    static let textSecondary = Color.white.opacity(0.6)

    static func titleFont(_ size: CGFloat) -> Font {
        .system(size: size, weight: .heavy, design: .rounded)
    }

    static func bodyFont(_ size: CGFloat, weight: Font.Weight = .semibold) -> Font {
        .system(size: size, weight: weight, design: .rounded)
    }
}

extension Color {
    init(hex: UInt32) {
        self.init(.sRGB,
                  red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255,
                  opacity: 1)
    }
}

/// Small wrapper so views don't each manage feedback generators.
@MainActor
enum Haptics {
    private static let selection = UISelectionFeedbackGenerator()
    private static let notification = UINotificationFeedbackGenerator()
    private static let impact = UIImpactFeedbackGenerator(style: .soft)

    static func tick() { selection.selectionChanged() }
    static func thud() { impact.impactOccurred(intensity: 0.7) }
    static func success() { notification.notificationOccurred(.success) }
    static func failure() { notification.notificationOccurred(.error) }
}
