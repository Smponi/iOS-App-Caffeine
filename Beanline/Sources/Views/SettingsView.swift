import BeanlineKit
import StoreKit
import SwiftUI
import UserNotifications

struct SettingsView: View {
    @Environment(AppearanceModel.self) private var appearance
    @Environment(\.requestReview) private var requestReview
    @AppStorage("dailyLimitMg", store: AppGroup.userDefaults) private var dailyLimit: Int = 400
    @AppStorage(SettingsKey.sleepCheckReminderEnabled, store: AppGroup.userDefaults) private var remindersEnabled: Bool = false
    @AppStorage("hapticFeedbackEnabled", store: AppGroup.userDefaults) private var hapticFeedbackEnabled: Bool = true

    var body: some View {
        @Bindable var appearance = appearance
        NavigationStack {
            Form {
                Section(header: Text("settings.section.appearance")) {
                    Picker("settings.appearance.theme", selection: $appearance.option) {
                        ForEach(ColorSchemeOption.allCases, id: \.self) { option in
                            Text(option.localizedName).tag(option)
                        }
                    }
                    .pickerStyle(.segmented)
                }

                Section {
                    Stepper(value: $dailyLimit, in: 0...1000, step: 25) {
                        LabeledContent {
                            Text("\(dailyLimit) mg")
                        } label: {
                            Label("settings.daily_limit", systemImage: "gauge.medium")
                        }
                    }
                    Toggle(isOn: $remindersEnabled) {
                        Label("settings.reminders", systemImage: "bell")
                    }
                    .onChange(of: remindersEnabled) { _, isOn in
                        Task { await LegacyReminders.update(enabled: isOn) { remindersEnabled = $0 } }
                    }
                } header: {
                    Text("settings.section.notifications_limits")
                }

                Section {
                    Toggle(isOn: $hapticFeedbackEnabled) {
                        Label("settings.haptic_feedback", systemImage: "hand.tap")
                    }
                } header: {
                    Text("settings.section.feedback")
                } footer: {
                    Text("settings.haptic_feedback.footer")
                }

                Section {
                    LabeledContent("settings.version", value: appVersion)
                    Button("settings.rate_app") { requestReview() }
                    NavigationLink("settings.privacy_policy") { PrivacyPolicyView() }
                } header: {
                    Text("settings.section.about")
                }
            }
            .navigationTitle("settings.title")
            .navigationBarTitleDisplayMode(.large)
        }
    }

    private var appVersion: String {
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
        return "\(version) (\(build))"
    }
}

/// Reminder scheduling of the Phase 0 settings screen.
///
/// Fix (FEATURES § 2.7): switching reminders off now removes the pending requests.
@MainActor
enum LegacyReminders {
    static let identifiers = ["morning_reminder", "afternoon_reminder", "dailySleepRatingReminder"]

    static func update(enabled: Bool, revert: (Bool) -> Void) async {
        let center = UNUserNotificationCenter.current()
        guard enabled else {
            center.removePendingNotificationRequests(withIdentifiers: identifiers)
            center.removeDeliveredNotifications(withIdentifiers: identifiers)
            Log.notifications.info("Reminders off; pending requests removed.")
            return
        }
        do {
            guard try await center.requestAuthorization(options: [.alert, .sound]) else {
                revert(false)
                return
            }
        } catch {
            Log.notifications.error("Authorization failed: \(error.localizedDescription, privacy: .public)")
            revert(false)
            return
        }
        center.removePendingNotificationRequests(withIdentifiers: identifiers)
        let schedule: [(String, Int, String, String)] = [
            ("morning_reminder", 9, "notification.morning.title", "notification.morning.body"),
            ("afternoon_reminder", 14, "notification.afternoon.title", "notification.afternoon.body"),
        ]
        for (identifier, hour, title, body) in schedule {
            let content = UNMutableNotificationContent()
            content.title = String(localized: String.LocalizationValue(title))
            content.body = String(localized: String.LocalizationValue(body))
            content.sound = .default
            let trigger = UNCalendarNotificationTrigger(dateMatching: DateComponents(hour: hour, minute: 0), repeats: true)
            try? await center.add(UNNotificationRequest(identifier: identifier, content: content, trigger: trigger))
        }
    }
}

struct PrivacyPolicyView: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Text("privacy.title")
                    .font(.largeTitle)
                    .bold()
                    .padding(.bottom)

                Text("privacy.section.data_collection")
                    .font(.headline)

                Text("privacy.section.data_collection.body")

                Text("privacy.section.healthkit")
                    .font(.headline)

                Text("privacy.section.healthkit.body")

                Text("privacy.section.contact")
                    .font(.headline)

                Text("privacy.section.contact.body")
            }
            .padding()
        }
        .navigationTitle("settings.privacy_policy")
        #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
        #endif
    }
}
