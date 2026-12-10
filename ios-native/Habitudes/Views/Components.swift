import SwiftUI

/// The habit's symbol in a soft colored square.
struct HabitIconView: View {
    let icon: String
    let color: Color
    var size: CGFloat = 44

    var body: some View {
        Image(systemName: icon)
            .font(.system(size: size * 0.45, weight: .semibold))
            .foregroundStyle(color)
            .frame(width: size, height: size)
            .background(color.opacity(0.16), in: RoundedRectangle(cornerRadius: size * 0.3, style: .continuous))
    }
}

/// A ring that fills from 0 to 1.
struct ProgressRing: View {
    let progress: Double
    let color: Color
    var lineWidth: CGFloat = 4

    var body: some View {
        ZStack {
            Circle().stroke(color.opacity(0.18), lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: max(0, min(1, progress)))
                .stroke(color, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
        }
        .animation(.spring(response: 0.4, dampingFraction: 0.8), value: progress)
    }
}

/// The big round button at the end of each habit row.
struct CheckButton: View {
    let habit: Habit
    let day: Day
    let action: () -> Void

    var body: some View {
        let color = habit.color.color
        let done = habit.isDone(on: day)
        let progress = habit.progress(on: day)

        Button(action: action) {
            ZStack {
                switch habit.kind {
                case .build:
                    Circle()
                        .fill(done ? color : color.opacity(0.12))
                    Image(systemName: "checkmark")
                        .font(.system(size: 18, weight: .bold))
                        .foregroundStyle(done ? .white : color.opacity(0.5))
                case .amount:
                    ProgressRing(progress: progress, color: color, lineWidth: 4)
                    if done {
                        Circle().fill(color).padding(6)
                        Image(systemName: "checkmark")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundStyle(.white)
                    } else {
                        Image(systemName: "plus")
                            .font(.system(size: 16, weight: .bold))
                            .foregroundStyle(color)
                    }
                case .quit:
                    let relapse = habit.value(on: day) > 0
                    Circle()
                        .fill(relapse ? Color.red.opacity(0.85) : color.opacity(0.12))
                    Image(systemName: relapse ? "xmark" : "shield.fill")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(relapse ? .white : color)
                }
            }
            .frame(width: 46, height: 46)
            .contentShape(Circle())
        }
        .buttonStyle(PressableStyle())
        .sensoryFeedback(.impact(weight: .medium), trigger: habit.value(on: day))
        .accessibilityLabel(accessibilityText(done: done))
    }

    private func accessibilityText(done: Bool) -> String {
        switch habit.kind {
        case .build: return done ? "Fait, toucher pour annuler" : "Marquer comme fait"
        case .amount: return "Ajouter \(Format.number(habit.step))"
        case .quit: return habit.value(on: day) > 0 ? "Retirer l'écart" : "Noter un écart"
        }
    }
}

struct PressableStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.88 : 1)
            .animation(.spring(response: 0.25, dampingFraction: 0.6), value: configuration.isPressed)
    }
}

/// A rounded card background used across the app.
struct Card<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        content
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }
}

struct StatTile: View {
    let title: String
    let value: String
    var detail: String? = nil
    var icon: String
    var color: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Label(title, systemImage: icon)
                .font(.footnote.weight(.medium))
                .foregroundStyle(color)
            Text(value)
                .font(.system(.title, design: .rounded, weight: .bold))
                .contentTransition(.numericText())
            if let detail {
                Text(detail)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }
}

// MARK: - Confetti

/// A short burst of confetti, shown the moment every habit of the day is done.
struct ConfettiView: View {
    private struct Piece {
        let x: Double
        let delay: Double
        let speed: Double
        let drift: Double
        let spin: Double
        let size: Double
        let color: Color
    }

    @State private var pieces: [Piece] = ConfettiView.makePieces()
    @State private var start = Date()

    private static func makePieces() -> [Piece] {
        (0..<90).map { _ in
        Piece(
            x: .random(in: 0...1),
            delay: .random(in: 0...0.4),
            speed: .random(in: 0.5...0.95),
            drift: .random(in: -0.15...0.15),
            spin: .random(in: 2...8),
            size: .random(in: 6...11),
            color: HabitColor.allCases.randomElement()!.color
        )
        }
    }

    var body: some View {
        TimelineView(.animation) { timeline in
            Canvas { ctx, size in
                let t = timeline.date.timeIntervalSince(start)
                for p in pieces {
                    let life = t - p.delay
                    guard life > 0 else { continue }
                    let y = -20 + life * p.speed * size.height * 0.8
                    guard y < size.height + 20 else { continue }
                    let x = (p.x + p.drift * sin(life * 3)) * size.width
                    var c = ctx
                    c.translateBy(x: x, y: y)
                    c.rotate(by: .radians(life * p.spin))
                    c.opacity = max(0, 1 - life / 2.6)
                    let rect = CGRect(x: -p.size / 2, y: -p.size / 4, width: p.size, height: p.size / 2)
                    c.fill(Path(roundedRect: rect, cornerRadius: 1.5), with: .color(p.color))
                }
            }
        }
        .allowsHitTesting(false)
        .ignoresSafeArea()
        .onAppear { start = Date() }
    }
}
