import BeanlineKit
import SwiftData
import SwiftUI
import UserNotifications

@main
struct BeanlineApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    init() {
        LegacySettingsImporter.importIfNeeded()
        ReminderScheduler.registerCategories()
        #if DEBUG
        DemoData.applyLaunchArguments()
        #endif
    }

    var body: some Scene {
        WindowGroup {
            switch BeanlineStore.shared {
            case .success(let container):
                AppRoot(container: container)
            case .failure(let error):
                StoreUnavailableView(error: error)
            }
        }
        .backgroundTask(.appRefresh(BackgroundRefresh.identifier)) {
            await BackgroundRefresh.run()
        }
    }
}

/// Owns the app model for a successfully opened store.
private struct AppRoot: View {
    let container: ModelContainer
    @State private var model: AppModel
    @Environment(\.scenePhase) private var scenePhase

    init(container: ModelContainer) {
        self.container = container
        _model = State(initialValue: AppModel(container: container))
    }

    var body: some View {
        RootView()
            .environment(model)
            .environment(model.settings)
            .modelContainer(container)
            .preferredColorScheme(model.settings.appearance.colorScheme)
            .task { await model.launch() }
            .onChange(of: scenePhase) { _, phase in
                if phase == .active { Task { await model.becameActive() } }
            }
            .onOpenURL { model.open($0) }
            .onChange(of: AppNavigation.shared.pending, initial: true) { _, route in
                if route != nil, let route = AppNavigation.shared.take() { model.go(to: route) }
            }
    }
}

/// Handles the answer buttons of the morning sleep check, even when the app is not running.
final class AppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        UNUserNotificationCenter.current().delegate = self
        return true
    }

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        [.banner, .sound]
    }

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse) async {
        guard let quality = ReminderScheduler.quality(forAction: response.actionIdentifier),
              let container = try? BeanlineStore.shared.get() else { return }
        let context = ModelContext(container)
        do {
            try BeanlineData.rateNight(BeanlineData.lastNightStamp(now: .now), quality: quality, in: context)
            try context.save()
            Log.notifications.info("Rated last night from a notification.")
        } catch {
            Log.notifications.error("Rating from a notification failed: \(error.localizedDescription, privacy: .public)")
        }
        await BeanlineData.didChange(container: container)
    }
}

/// Shown instead of the app if the data store cannot be opened (e.g. a missing entitlement).
struct StoreUnavailableView: View {
    let error: any Error

    var body: some View {
        ContentUnavailableView {
            Label("Beanline can’t open its data", systemImage: "externaldrive.badge.exclamationmark")
        } description: {
            Text("Please restart the app. If this keeps happening, reinstalling helps – your data in Apple Health stays.")
        }
        .onAppear { Log.store.fault("Store unavailable: \(String(describing: error), privacy: .public)") }
    }
}

extension AppearancePreference {
    var colorScheme: ColorScheme? {
        switch self {
        case .system: nil
        case .light: .light
        case .dark: .dark
        }
    }
}
