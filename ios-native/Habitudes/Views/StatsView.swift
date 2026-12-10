import SwiftUI
import Charts

struct StatsView: View {
    @Environment(HabitStore.self) private var store
    @AppStorage("accent") private var accentRaw = HabitColor.violet.rawValue
    @State private var range = 30

    private var accent: Color { (HabitColor(rawValue: accentRaw) ?? .violet).color }

    private struct Point: Identifiable {
        let day: Day
        let value: Double
        var id: String { day.key }
    }

    private struct Row: Identifiable {
        let habit: Habit
        let stats: HabitStats
        var id: UUID { habit.id }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                if store.active.isEmpty {
                    ContentUnavailableView(
                        "Pas encore de statistiques",
                        systemImage: "chart.bar",
                        description: Text("Crée une habitude et coche-la : les chiffres arrivent ici.")
                    )
                    .padding(.top, 80)
                } else {
                    content
                }
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Statistiques")
            .navigationDestination(for: UUID.self) { id in
                HabitDetailView(habitID: id)
            }
        }
    }

    private var content: some View {
        let overall = OverallStats(habits: store.habits)
        let points = Day.today.adding(days: -(range - 1)).through(.today).map { day in
            Point(day: day, value: OverallStats.completion(habits: store.active, on: day) ?? 0)
        }
        let average = points.isEmpty ? 0 : points.map(\.value).reduce(0, +) / Double(points.count)
        let rows = store.active.map { Row(habit: $0, stats: HabitStats(habit: $0)) }
            .sorted { $0.stats.strength > $1.stats.strength }

        return VStack(spacing: 16) {
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible())], spacing: 12) {
                StatTile(title: "Jours parfaits", value: "\(overall.perfectStreak)", detail: "d'affilée",
                         icon: "crown.fill", color: .yellow)
                StatTile(title: "Record parfait", value: "\(overall.bestPerfectStreak)", detail: "jours",
                         icon: "trophy.fill", color: .orange)
                StatTile(title: "Moyenne", value: Format.percent(average), detail: "sur \(range) jours",
                         icon: "chart.line.uptrend.xyaxis", color: accent)
                StatTile(title: "Habitudes", value: "\(store.active.count)",
                         detail: store.archived.isEmpty ? "actives" : "actives, \(store.archived.count) archivée(s)",
                         icon: "square.stack.fill", color: .teal)
            }

            Card {
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Text("Progression")
                            .font(.headline)
                        Spacer()
                        Picker("Période", selection: $range) {
                            Text("7 j").tag(7)
                            Text("30 j").tag(30)
                            Text("90 j").tag(90)
                        }
                        .pickerStyle(.segmented)
                        .frame(width: 170)
                    }
                    Chart(points) { p in
                        BarMark(
                            x: .value("Jour", p.day.date, unit: .day),
                            y: .value("Réussite", p.value * 100)
                        )
                        .foregroundStyle(accent.gradient)
                        .cornerRadius(range > 30 ? 1 : 3)
                    }
                    .chartYScale(domain: 0...100)
                    .chartYAxis {
                        AxisMarks(values: [0, 50, 100]) { v in
                            AxisGridLine()
                            AxisValueLabel { Text("\(v.as(Int.self) ?? 0) %") }
                        }
                    }
                    .frame(height: 180)
                }
            }

            Card {
                VStack(alignment: .leading, spacing: 14) {
                    Text("Tes habitudes")
                        .font(.headline)
                    ForEach(rows) { row in
                        let habit = row.habit
                        let stats = row.stats
                        NavigationLink(value: habit.id) {
                            HStack(spacing: 12) {
                                HabitIconView(icon: habit.icon, color: habit.color.color, size: 36)
                                VStack(alignment: .leading, spacing: 5) {
                                    HStack {
                                        Text(habit.name)
                                            .font(.subheadline.weight(.semibold))
                                            .lineLimit(1)
                                        Spacer()
                                        Label("\(stats.current)", systemImage: "flame.fill")
                                            .labelStyle(CompactLabel())
                                            .font(.caption)
                                            .foregroundStyle(.orange)
                                    }
                                    ProgressView(value: Double(stats.strength), total: 100)
                                        .tint(habit.color.color)
                                    Text("Force \(stats.strength) % · réussite \(Format.percent(stats.rate)) · record \(stats.best)")
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                }
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .padding(.horizontal)
        .padding(.bottom, 30)
    }
}
