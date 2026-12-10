import SwiftUI

enum HabitColor: String, Codable, CaseIterable, Identifiable {
    case violet, indigo, blue, cyan, teal, green, lime, yellow, orange, red, pink, rose

    var id: String { rawValue }

    var color: Color {
        switch self {
        case .violet: return Color(hex: 0x8B5CF6)
        case .indigo: return Color(hex: 0x6366F1)
        case .blue: return Color(hex: 0x3B82F6)
        case .cyan: return Color(hex: 0x06B6D4)
        case .teal: return Color(hex: 0x14B8A6)
        case .green: return Color(hex: 0x22C55E)
        case .lime: return Color(hex: 0x84CC16)
        case .yellow: return Color(hex: 0xEAB308)
        case .orange: return Color(hex: 0xF97316)
        case .red: return Color(hex: 0xEF4444)
        case .pink: return Color(hex: 0xEC4899)
        case .rose: return Color(hex: 0xF43F5E)
        }
    }
}

extension Color {
    init(hex: UInt32, opacity: Double = 1) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: opacity
        )
    }
}

/// SF Symbols offered in the icon picker.
enum HabitIcons {
    static let all: [String] = [
        "checkmark", "drop.fill", "figure.run", "figure.walk", "dumbbell.fill", "bicycle",
        "figure.mind.and.body", "bed.double.fill", "book.fill", "pencil", "brain.head.profile", "graduationcap.fill",
        "leaf.fill", "carrot.fill", "fork.knife", "cup.and.saucer.fill", "pills.fill", "heart.fill",
        "sun.max.fill", "moon.stars.fill", "alarm.fill", "music.note", "guitars.fill", "paintbrush.fill",
        "camera.fill", "laptopcomputer", "iphone.slash", "gamecontroller.fill", "tv.fill", "cart.fill",
        "eurosign.circle.fill", "house.fill", "sparkles", "hands.sparkles.fill", "shower.fill", "mouth.fill",
        "smoke.fill", "wineglass.fill", "nosign", "flame.fill", "star.fill", "phone.fill",
        "envelope.fill", "person.2.fill", "pawprint.fill", "tree.fill", "globe.europe.africa.fill", "airplane",
    ]
}
