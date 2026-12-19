import ActivityKit
import AppIntents
import BackgroundTasks
import BeanlineKit
import SwiftData

/// Starts the Live Activity after a drink, keeps it current and ends it in the sleep zone
/// (REDESIGN § 6). App process only: requesting activities is not available to extensions.
@MainActor
final class LiveActivityController {
    static let shared = LiveActivityController()

    typealias BeanlineActivity = Activity<BeanlineActivityAttributes>

    func refresh(container: ModelContainer, startIfNeeded: Bool) async {
        let now = AppClock.now
        let context = ModelContext(container)
        let settings = SettingsSnapshot.current()
        guard let status = try? BeanlineData.status(now: now, settings: settings, in: context) else { return }

        let entries = (try? BeanlineData.entries(since: now.addingTimeInterval(-BeanlineData.curveLookback), in: context)) ?? []
        guard !status.isInSleepZone, let last = entries.last(where: { $0.timestamp <= now }) else {
            await Self.end(keepingFirst: false)
            return
        }

        let state = BeanlineActivityAttributes.ContentState(
            intakes: entries.map(\.intake),
            updatedAt: now,
            settings: settings,
            lastDrinkName: last.drinkName,
            lastDrinkTime: last.timestamp,
            quickDrink: try? BeanlineData.favorites(in: context).first
        )
        // Stale at the sleep zone: the views then say "in the sleep zone" even if the app had
        // no chance to end the activity yet.
        let content = ActivityContent(state: state, staleDate: status.sleepZoneStart, relevanceScore: 50)

        if await Self.updateFirst(content) {
            await Self.end(keepingFirst: true)
        } else if startIfNeeded, ActivityAuthorizationInfo().areActivitiesEnabled {
            do {
                _ = try BeanlineActivity.request(attributes: BeanlineActivityAttributes(), content: content, pushType: nil)
                Log.liveActivity.info("Started the Live Activity.")
            } catch {
                Log.liveActivity.error("Starting the Live Activity failed: \(error.localizedDescription, privacy: .public)")
                return
            }
        } else {
            return
        }
        BackgroundRefresh.schedule(before: status.sleepZoneStart)
    }

    /// Updates the running activity; `false` if there is none.
    private nonisolated static func updateFirst(_ content: ActivityContent<BeanlineActivityAttributes.ContentState>) async -> Bool {
        guard let activity = BeanlineActivity.activities.first else { return false }
        await activity.update(content)
        return true
    }

    private nonisolated static func end(keepingFirst: Bool) async {
        let activities = BeanlineActivity.activities.dropFirst(keepingFirst ? 1 : 0)
        for activity in activities {
            await activity.end(nil, dismissalPolicy: .immediate)
        }
        if !activities.isEmpty { Log.liveActivity.info("Ended the Live Activity.") }
    }
}

/// Background app refresh keeps the Live Activity's number current between drinks and ends
/// it in the sleep zone. The system decides when it actually runs.
enum BackgroundRefresh {
    static var identifier: String { (Bundle.main.bundleIdentifier ?? "Beanline") + ".refresh" }

    static func schedule(before sleepZoneStart: Date?) {
        let request = BGAppRefreshTaskRequest(identifier: identifier)
        let quarter = Date.now.addingTimeInterval(15 * 60)
        request.earliestBeginDate = sleepZoneStart.map { min($0, quarter) } ?? quarter
        do {
            try BGTaskScheduler.shared.submit(request)
        } catch {
            Log.liveActivity.error("Scheduling background refresh failed: \(error.localizedDescription, privacy: .public)")
        }
    }

    static func run() async {
        guard let container = try? BeanlineStore.shared.get() else { return }
        await BeanlineData.didChange(container: container)
        await LiveActivityController.shared.refresh(container: container, startIfNeeded: false)
    }
}

/// Siri and Spotlight phrases; every one names the app (REDESIGN § 6).
struct BeanlineShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: LogDrinkIntent(),
            phrases: [
                "Log \(\.$drink) in \(.applicationName)",
                "Add \(\.$drink) to \(.applicationName)",
                "Log a drink in \(.applicationName)",
            ],
            shortTitle: "Log a drink",
            systemImageName: "cup.and.saucer"
        )
        // Also what the Action button offers when Beanline is chosen there.
        AppShortcut(
            intent: OpenPourIntent(),
            phrases: [
                "Pour a drink in \(.applicationName)",
                "Choose a drink in \(.applicationName)",
            ],
            shortTitle: "Choose a drink",
            systemImageName: "plus"
        )
        AppShortcut(
            intent: CaffeineStatusIntent(),
            phrases: [
                "How much caffeine do I have in \(.applicationName)",
                "Caffeine status in \(.applicationName)",
            ],
            shortTitle: "Caffeine right now",
            systemImageName: "waveform.path.ecg"
        )
    }
}
