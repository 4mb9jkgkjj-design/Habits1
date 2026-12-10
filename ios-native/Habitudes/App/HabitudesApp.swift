import SwiftUI
import UserNotifications

@main
struct HabitudesApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @AppStorage("theme") private var theme = 0
    @AppStorage("accent") private var accent = HabitColor.violet.rawValue

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(HabitStore.shared)
                .tint((HabitColor(rawValue: accent) ?? .violet).color)
                .preferredColorScheme(theme == 1 ? .light : theme == 2 ? .dark : nil)
        }
    }
}

final class AppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        UNUserNotificationCenter.current().delegate = self
        Reminders.registerCategories()
        return true
    }

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        [.banner, .sound, .list]
    }

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse
    ) async {
        guard response.actionIdentifier == Reminders.doneAction,
              let raw = response.notification.request.content.userInfo["habit"] as? String,
              let id = UUID(uuidString: raw)
        else { return }
        await MainActor.run {
            HabitStore.shared.markDone(id, on: .today)
        }
    }
}
