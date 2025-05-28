import SwiftUI

// Define keys for AppStorage to ensure consistency
extension AppStorageKeys {
    static let remindersEnabled = "remindersEnabled"
    static let dailyCaffeineLimit = "dailyCaffeineLimit"
    static let hapticFeedbackEnabled = "hapticFeedbackEnabled"
    static let healthKitSyncEnabled = "healthKitSyncEnabled"
    // Add other keys as needed
}

// Helper struct to namespace the keys, not strictly necessary but good practice
struct AppStorageKeys {}

struct SettingsView: View {
    @AppStorage(AppStorageKeys.remindersEnabled) private var remindersEnabled: Bool = false
    @AppStorage(AppStorageKeys.dailyCaffeineLimit) private var dailyCaffeineLimit: Int = 400 // Default 400mg
    @AppStorage(AppStorageKeys.hapticFeedbackEnabled) private var hapticFeedbackEnabled: Bool = true
    // For HealthKit, we'd also need to manage permissions and actual sync logic.
    // This toggle would control the user's preference.
    @AppStorage(AppStorageKeys.healthKitSyncEnabled) private var healthKitSyncEnabled: Bool = false

    // For the daily limit picker/stepper
    private let caffeineLimitStep = 25
    private let caffeineLimitRange = 0...1000

    var body: some View {
        NavigationStack {
            Form { // Using Form for standard iOS settings look and feel
                Section(header: Text("Benachrichtigungen & Limits")) {
                    Toggle(isOn: $remindersEnabled) {
                        HStack {
                            Image(systemName: "bell.fill")
                                .foregroundColor(.yellow) // Example color
                            Text("Erinnerungen")
                        }
                    }
                    
                    // Daily Caffeine Limit Setting
                    VStack(alignment: .leading) {
                        HStack {
                             Image(systemName: "scalemass.fill")
                                .foregroundColor(.orange) // Example color
                            Text("Tageslimit Koffein")
                        }
                        Stepper("\(dailyCaffeineLimit) mg", value: $dailyCaffeineLimit, in: caffeineLimitRange, step: caffeineLimitStep)
                            .onChange(of: dailyCaffeineLimit) {
                                triggerHapticFeedback(style: .light)
                            }
                    }
                    .padding(.vertical, 4) // Add some padding for the Stepper row
                }

                Section(header: Text("Integrationen")) {
                    Toggle(isOn: $healthKitSyncEnabled) {
                        HStack {
                            Image(systemName: "heart.fill")
                                .foregroundColor(.red) // Example color
                            Text("Mit Apple Health synchronisieren")
                        }
                    }
                    .onChange(of: healthKitSyncEnabled) {
                        if healthKitSyncEnabled {
                            // TODO: Request HealthKit authorization
                            print("HealthKit sync enabled - placeholder for authorization request")
                        } else {
                            print("HealthKit sync disabled")
                        }
                        triggerHapticFeedback(style: .light)
                    }
                }

                Section(header: Text("Feedback")) {
                    Toggle(isOn: $hapticFeedbackEnabled) {
                        HStack {
                            Image(systemName: "iphone.gen3.radiowaves.left.and.right") // More specific than just 'iphone.radiowaves.left.and.right'
                                .foregroundColor(.blue) // Example color
                            Text("Haptisches Feedback")
                        }
                    }
                    .onChange(of: hapticFeedbackEnabled) {
                         triggerHapticFeedback(style: .light) // Feedback for changing the setting itself
                    }
                }
                
                Section(header: Text("Über die App")) {
                    HStack {
                        Text("App-Version")
                        Spacer()
                        Text(appVersion())
                            .foregroundColor(.secondary)
                    }
                    // Link to App Store Review, Privacy Policy etc. could go here
                }
            }
            .navigationTitle("Einstellungen")
            .onChange(of: dailyCaffeineLimit) { oldValue, newValue in
                 // Persist to UserDefaults, @AppStorage handles this automatically
                 // This callback is mostly for additional actions if needed.
                 print("Daily caffeine limit changed to \(newValue) mg")
            }
            // Similar onChange for other settings if specific actions are needed upon change
        }
    }
    
    private func appVersion() -> String {
        return Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "N/A"
    }

    private func triggerHapticFeedback(style: UIImpactFeedbackGenerator.FeedbackStyle = .light) {
        // Only trigger if haptics are globally enabled by the user in *this* app's settings
        if hapticFeedbackEnabled {
            let generator = UIImpactFeedbackGenerator(style: style)
            generator.impactOccurred()
        }
    }
}

#Preview {
    NavigationStack {
        SettingsView()
    }
    // No model container needed for settings usually, unless settings are in SwiftData
    // .modelContainer(for: [FavoriteDrink.self, ConsumptionEntry.self])
} 