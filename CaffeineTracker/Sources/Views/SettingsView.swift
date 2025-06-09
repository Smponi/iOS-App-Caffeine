import SwiftUI
import UserNotifications

struct SettingsView: View {
    @EnvironmentObject var colorSchemeManager: ColorSchemeManager
    @AppStorage("dailyLimitMg") private var dailyLimit: Int = 400
    @AppStorage("remindersEnabled") private var remindersEnabled: Bool = false
    @AppStorage("hapticFeedbackEnabled") private var hapticFeedbackEnabled:
        Bool = true

    var body: some View {
        NavigationStack {
            Form {
                // Appearance Section
                Section(header: Text("settings.section.appearance")) {
                    Picker(
                        "settings.appearance.theme",
                        selection: $colorSchemeManager.colorSchemeOption
                    ) {
                        ForEach(ColorSchemeOption.allCases, id: \.self) {
                            option in
                            Text(option.localizedName).tag(option)
                        }
                    }
                    .pickerStyle(.segmented)
                }

                // Notifications & Limits Section
                Section {
                    // Daily Limit
                    HStack {
                        Label(
                            "settings.daily_limit",
                            systemImage: "gauge.medium"
                        )

                        Spacer()

                        if dailyLimit >= 25 {
                            Button {
                                dailyLimit -= 25
                            } label: {
                                Image(systemName: "minus.circle")
                            }
                            .buttonStyle(.borderless)  // Use borderless to avoid button chrome within the Form
                        }

                        TextField(
                            "",
                            value: $dailyLimit,
                            formatter: {
                                let formatter = NumberFormatter()
                                formatter.numberStyle = .none
                                formatter.minimum = 0
                                formatter.maximum = 1000
                                return formatter
                            }()
                        )
                        .frame(width: 60)  // Adjusted width to make space for "mg"
                        .multilineTextAlignment(.center)  // Center the text
                        .onChange(of: dailyLimit) { _, newValue in
                            AppLogger.info(category: AppLogger.settings, "Daily caffeine limit changed to \(newValue)mg.")
                        }
                        .onSubmit {
                            // Optional: Add validation or cleanup if needed upon submission
                        }
                        Text("mg")  // Display "mg" unit

                        if dailyLimit <= 975 {  // Ensure we don't exceed 1000
                            Button {
                                dailyLimit += 25
                            } label: {
                                Image(systemName: "plus.circle")
                            }
                            .buttonStyle(.borderless)  // Use borderless to avoid button chrome within the Form
                        }
                    }

                    // Reminders
                    Toggle(isOn: $remindersEnabled) {
                        Label("settings.reminders", systemImage: "bell.fill")
                    }
                    .onChange(of: remindersEnabled) { _, newValue in
                        if newValue {
                            requestNotificationPermission()
                        }
                    }
                } header: {
                    Text("settings.section.notifications_limits")
                }

                // Feedback Section
                Section {
                    Toggle(isOn: $hapticFeedbackEnabled) {
                        Label(
                            "settings.haptic_feedback",
                            systemImage: "hand.tap.fill"
                        )
                    }
                } header: {
                    Text("settings.section.feedback")
                } footer: {
                    Text("settings.haptic_feedback.footer")
                }

                // About Section
                Section {
                    HStack {
                        Text("settings.version")
                        Spacer()
                        Text(appVersion)
                            .foregroundStyle(.secondary)
                    }

                    Link(
                        destination: URL(
                            string: "https://apps.apple.com/app/id123456789"
                        )!
                    ) {
                        HStack {
                            Text("settings.rate_app")
                            Spacer()
                            Image(systemName: "star.fill")
                                .foregroundStyle(.yellow)
                        }
                    }

                    NavigationLink {
                        PrivacyPolicyView()
                    } label: {
                        Text("settings.privacy_policy")
                    }
                } header: {
                    Text("settings.section.about")
                }
            }
            .navigationTitle("settings.title")
            #if os(iOS)
                .navigationBarTitleDisplayMode(.large)
            #endif
        }
        .onAppear {
            AppLogger.info(category: AppLogger.viewCycle, "SettingsView appeared.")
            // Ensure the picker is correctly initialized with the persisted value
            // This is mostly to handle any edge cases where the view might not update
            // on its own.
        }
    }

    private var appVersion: String {
        let version =
            Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String
            ?? "1.0"
        let build =
            Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
        return "\(version) (\(build))"
    }

    private func requestNotificationPermission() {
        UNUserNotificationCenter.current().requestAuthorization(options: [
            .alert, .sound, .badge,
        ]) { granted, error in
            if let error = error {
                AppLogger.error(category: AppLogger.notifications, "Error requesting notification permissions: \(error.localizedDescription)")
                return
            }
            
            AppLogger.info(category: AppLogger.notifications, "Notification permission granted: \(granted)")

            if granted {
                scheduleNotifications()
            } else {
                DispatchQueue.main.async {
                    remindersEnabled = false
                }
            }
        }
    }

    private func scheduleNotifications() {
        // Cancel all existing notifications
        UNUserNotificationCenter.current()
            .removeAllPendingNotificationRequests()
        AppLogger.info(category: AppLogger.notifications, "All pending notifications removed.")

        guard remindersEnabled else { 
            AppLogger.info(category: AppLogger.notifications, "Reminders are disabled, skipping scheduling.")
            return
        }

        // Schedule morning reminder at 9:00
        let morningContent = UNMutableNotificationContent()
        morningContent.title = NSLocalizedString(
            "notification.morning.title",
            comment: ""
        )
        morningContent.body = NSLocalizedString(
            "notification.morning.body",
            comment: ""
        )
        morningContent.sound = .default

        var morningComponents = DateComponents()
        morningComponents.hour = 9
        morningComponents.minute = 0

        let morningTrigger = UNCalendarNotificationTrigger(
            dateMatching: morningComponents,
            repeats: true
        )
        let morningRequest = UNNotificationRequest(
            identifier: "morning_reminder",
            content: morningContent,
            trigger: morningTrigger
        )

        UNUserNotificationCenter.current().add(morningRequest)
        AppLogger.info(category: AppLogger.notifications, "Morning reminder scheduled for 9:00.")

        // Schedule afternoon reminder at 14:00
        let afternoonContent = UNMutableNotificationContent()
        afternoonContent.title = NSLocalizedString(
            "notification.afternoon.title",
            comment: ""
        )
        afternoonContent.body = NSLocalizedString(
            "notification.afternoon.body",
            comment: ""
        )
        afternoonContent.sound = .default

        var afternoonComponents = DateComponents()
        afternoonComponents.hour = 14
        afternoonComponents.minute = 0

        let afternoonTrigger = UNCalendarNotificationTrigger(
            dateMatching: afternoonComponents,
            repeats: true
        )
        let afternoonRequest = UNNotificationRequest(
            identifier: "afternoon_reminder",
            content: afternoonContent,
            trigger: afternoonTrigger
        )

        UNUserNotificationCenter.current().add(afternoonRequest)
        AppLogger.info(category: AppLogger.notifications, "Afternoon reminder scheduled for 14:00.")

        // Schedule daily sleep rating notification
        let sleepContent = UNMutableNotificationContent()
        sleepContent.title = NSLocalizedString(
            "notification.sleep.title",
            comment: "Sleep rating notification title"
        )
        sleepContent.body = NSLocalizedString(
            "notification.sleep.body",
            comment: "Sleep rating notification body"
        )
        sleepContent.sound = .default

        var sleepDateComponents = DateComponents()
        sleepDateComponents.hour = 9
        sleepDateComponents.minute = 0

        let sleepTrigger = UNCalendarNotificationTrigger(
            dateMatching: sleepDateComponents,
            repeats: true
        )
        let sleepRequest = UNNotificationRequest(
            identifier: "dailySleepRatingReminder",
            content: sleepContent,
            trigger: sleepTrigger
        )

        UNUserNotificationCenter.current().add(sleepRequest)
        AppLogger.info(category: AppLogger.notifications, "Daily sleep rating reminder scheduled for 9:00.")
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
