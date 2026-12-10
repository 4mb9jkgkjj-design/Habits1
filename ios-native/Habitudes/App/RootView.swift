import SwiftUI

struct RootView: View {
    @Environment(HabitStore.self) private var store
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        TabView {
            TodayView()
                .tabItem { Label("Aujourd'hui", systemImage: "checkmark.circle.fill") }

            StatsView()
                .tabItem { Label("Statistiques", systemImage: "chart.bar.fill") }

            SettingsView()
                .tabItem { Label("Réglages", systemImage: "gearshape.fill") }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                // Tops up "every N days" reminders and follows any change of time.
                Reminders.rescheduleAll(store.habits)
            }
        }
    }
}
