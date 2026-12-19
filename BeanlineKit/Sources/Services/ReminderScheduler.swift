import CaffeineModel
import Foundation
import SwiftData
import UserNotifications

/// Keeps the pending notifications in line with ``ReminderPlanner``.
///
/// Called after every data change and on launch, from the app as well as from intents. A
/// switched-off reminder simply disappears from the plan, so its notifications are removed.
public enum ReminderScheduler {
    public static let identifierPrefix = "beanline."
    public static let sleepCheckCategory = "beanline.sleepCheck"

    /// Notification action identifiers → felt sleep quality.
    public static func quality(forAction identifier: String) -> SleepQuality? {
        switch identifier {
        case "beanline.sleep.tired": .bad
        case "beanline.sleep.okay": .medium
        case "beanline.sleep.rested": .good
        default: nil
        }
    }

    /// Registers the "Müde · Okay · Erholt" buttons of the morning sleep check.
    public static func registerCategories() {
        let actions = [
            UNNotificationAction(identifier: "beanline.sleep.tired", title: String(localized: SleepQuality.bad.label)),
            UNNotificationAction(identifier: "beanline.sleep.okay", title: String(localized: SleepQuality.medium.label)),
            UNNotificationAction(identifier: "beanline.sleep.rested", title: String(localized: SleepQuality.good.label)),
        ]
        let category = UNNotificationCategory(identifier: sleepCheckCategory, actions: actions, intentIdentifiers: [])
        UNUserNotificationCenter.current().setNotificationCategories([category])
    }

    /// Asks for permission (alert + sound). Returns whether notifications are allowed.
    @discardableResult
    public static func requestAuthorization() async -> Bool {
        (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])) ?? false
    }

    public static func refresh(container: ModelContainer, now: Date = .now, calendar: Calendar = .current) async {
        let reader = SettingsReader(defaults: AppGroup.userDefaults)
        let settings = SettingsSnapshot.current()
        let sleepCheck = reader.bool(SettingsKey.sleepCheckReminderEnabled, default: false)
        let lastCoffee = reader.bool(SettingsKey.deadlineReminderEnabled, default: false)
        let tracking = reader.bool(SettingsKey.trackingReminderEnabled, default: false)

        var plan: [PlannedReminder] = []
        var deadline: Date?
        if sleepCheck || lastCoffee || tracking {
            let context = ModelContext(container)
            let status = try? BeanlineData.status(now: now, settings: settings, in: context, calendar: calendar)
            deadline = status?.deadline
            let todayStart = calendar.startOfDay(for: now)
            let loggedToday = ((try? BeanlineData.entries(since: todayStart, in: context))?.isEmpty == false)
            plan = ReminderPlanner.plan(
                .init(
                    now: now,
                    sleepCheckEnabled: sleepCheck,
                    lastCoffeeEnabled: lastCoffee,
                    trackingEnabled: tracking,
                    deadline: deadline,
                    loggedToday: loggedToday,
                    lastNightRated: BeanlineData.lastNightRated(now: now, in: context, calendar: calendar),
                    times: BeanlineData.reminderTimes(now: now, in: context, calendar: calendar)
                ),
                calendar: calendar
            )
        }
        await apply(plan, deadline: deadline)
    }

    /// Replaces all of Beanline's pending notifications with `plan`.
    static func apply(_ plan: [PlannedReminder], deadline: Date?) async {
        let center = UNUserNotificationCenter.current()
        let pending = await center.pendingNotificationRequests().map(\.identifier).filter { $0.hasPrefix(identifierPrefix) }
        center.removePendingNotificationRequests(withIdentifiers: pending)
        guard !plan.isEmpty else { return }
        let authorization = await center.notificationSettings().authorizationStatus
        guard authorization == .authorized || authorization == .provisional else { return }
        for reminder in plan {
            let content = content(for: reminder.kind, deadline: deadline)
            let components = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: reminder.date)
            let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
            do {
                try await center.add(UNNotificationRequest(identifier: reminder.identifier, content: content, trigger: trigger))
            } catch {
                Log.notifications.error("Scheduling \(reminder.identifier, privacy: .public) failed: \(error.localizedDescription, privacy: .public)")
            }
        }
        Log.notifications.info("Scheduled \(plan.count) reminder(s).")
    }

    static func content(for kind: ReminderKind, deadline: Date?) -> UNMutableNotificationContent {
        let content = UNMutableNotificationContent()
        content.sound = .default
        switch kind {
        case .sleepCheck:
            content.title = String(localized: "Good morning", bundle: .beanlineKit, comment: "Morning sleep check notification title")
            content.body = String(localized: "How did you sleep?", bundle: .beanlineKit, comment: "Morning sleep check notification body; answer buttons follow")
            content.categoryIdentifier = sleepCheckCategory
        case .lastCoffee:
            let time = (deadline ?? .now).formatted(date: .omitted, time: .shortened)
            content.title = String(localized: "Last coffee", bundle: .beanlineKit, comment: "Notification title, 15 minutes before the caffeine deadline")
            content.body = String(localized: "One more espresso still works until \(time).", bundle: .beanlineKit, comment: "Notification body; the time is the caffeine deadline")
        case .tracking:
            content.title = String(localized: "Nothing logged yet", bundle: .beanlineKit, comment: "Tracking reminder title, a little after the usual first drink, when nothing was logged")
            content.body = String(localized: "Had caffeine today? One tap is enough.", bundle: .beanlineKit, comment: "Tracking reminder body")
        }
        return content
    }
}
