import SwiftUI
import UserNotifications

struct SettingsView: View {
    @AppStorage("dailyLimitMg") private var dailyLimit: Int = 400
    @AppStorage("remindersEnabled") private var remindersEnabled: Bool = false
    @AppStorage("sleepModeEnabled") private var sleepModeEnabled: Bool = false
    @AppStorage("sleepModeStart") private var sleepModeStart: Date = defaultSleepStart
    @AppStorage("sleepModeEnd") private var sleepModeEnd: Date = defaultSleepEnd
    @AppStorage("hapticFeedbackEnabled") private var hapticFeedbackEnabled: Bool = true
    
    static let defaultSleepStart: Date = {
        let components = DateComponents(hour: 22, minute: 0)
        return Calendar.current.date(from: components) ?? Date()
    }()
    
    static let defaultSleepEnd: Date = {
        let components = DateComponents(hour: 6, minute: 0)
        return Calendar.current.date(from: components) ?? Date()
    }()
    
    var body: some View {
        NavigationStack {
            Form {
                // Notifications & Limits Section
                Section {
                    // Daily Limit
                    HStack {
                        Label("Tageslimit", systemImage: "gauge.medium")
                        
                        Spacer()
                        
                        Button {
                            if dailyLimit >= 50 {
                                dailyLimit -= 50
                            }
                        } label: {
                            Image(systemName: "minus.circle")
                        }
                        .buttonStyle(.borderless) // Use borderless to avoid button chrome within the Form
                        
                        TextField("", value: $dailyLimit, formatter: { let formatter = NumberFormatter(); formatter.numberStyle = .none; formatter.minimum = 0; formatter.maximum = 1000; return formatter }())
                            .frame(width: 60) // Adjusted width to make space for "mg"
                            .multilineTextAlignment(.center) // Center the text
                            .onSubmit {
                                // Optional: Add validation or cleanup if needed upon submission
                            }
                        Text("mg") // Display "mg" unit
                        
                        Button {
                            if dailyLimit <= 950 { // Ensure we don't exceed 1000
                                dailyLimit += 50
                            }
                        } label: {
                            Image(systemName: "plus.circle")
                        }
                        .buttonStyle(.borderless) // Use borderless to avoid button chrome within the Form
                    }
                    
                    // Reminders
                    Toggle(isOn: $remindersEnabled) {
                        Label("Erinnerungen", systemImage: "bell.fill")
                    }
                    .onChange(of: remindersEnabled) { _, newValue in
                        if newValue {
                            requestNotificationPermission()
                        }
                    }
                    
                    // Sleep Mode
                    Toggle(isOn: $sleepModeEnabled) {
                        Label("Schlafmodus", systemImage: "moon.fill")
                    }
                    
                    if sleepModeEnabled {
                        DatePicker("Beginn", selection: $sleepModeStart, displayedComponents: .hourAndMinute)
                            .datePickerStyle(.compact)
                        
                        DatePicker("Ende", selection: $sleepModeEnd, displayedComponents: .hourAndMinute)
                            .datePickerStyle(.compact)
                    }
                } header: {
                    Text("Benachrichtigungen & Limits")
                } footer: {
                    if sleepModeEnabled {
                        Text("Während des Schlafmodus werden keine Erinnerungen gesendet.")
                    }
                }
                
                // Feedback Section
                Section {
                    Toggle(isOn: $hapticFeedbackEnabled) {
                        Label("Haptisches Feedback", systemImage: "hand.tap.fill")
                    }
                } header: {
                    Text("Feedback")
                } footer: {
                    Text("Vibrationsfeedback bei Aktionen in der App.")
                }
                
                // About Section
                Section {
                    HStack {
                        Text("Version")
                        Spacer()
                        Text(appVersion)
                            .foregroundStyle(.secondary)
                    }
                    
                    Link(destination: URL(string: "https://apps.apple.com/app/id123456789")!) {
                        HStack {
                            Text("App bewerten")
                            Spacer()
                            Image(systemName: "star.fill")
                                .foregroundStyle(.yellow)
                        }
                    }
                    
                    NavigationLink {
                        PrivacyPolicyView()
                    } label: {
                        Text("Datenschutz")
                    }
                } header: {
                    Text("Über")
                }
            }
            .navigationTitle("Einstellungen")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.large)
            #endif
        }
    }
    
    private var appVersion: String {
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
        return "\(version) (\(build))"
    }
    
    private func requestNotificationPermission() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { granted, error in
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
        UNUserNotificationCenter.current().removeAllPendingNotificationRequests()
        
        guard remindersEnabled else { return }
        
        // Schedule morning reminder at 9:00
        let morningContent = UNMutableNotificationContent()
        morningContent.title = "Guten Morgen!"
        morningContent.body = "Zeit für deinen ersten Kaffee? Vergiss nicht zu tracken!"
        morningContent.sound = .default
        
        var morningComponents = DateComponents()
        morningComponents.hour = 9
        morningComponents.minute = 0
        
        let morningTrigger = UNCalendarNotificationTrigger(dateMatching: morningComponents, repeats: true)
        let morningRequest = UNNotificationRequest(identifier: "morning_reminder", content: morningContent, trigger: morningTrigger)
        
        UNUserNotificationCenter.current().add(morningRequest)
        
        // Schedule afternoon reminder at 14:00
        let afternoonContent = UNMutableNotificationContent()
        afternoonContent.title = "Nachmittags-Check"
        afternoonContent.body = "Wie viel Koffein hast du heute schon getrunken?"
        afternoonContent.sound = .default
        
        var afternoonComponents = DateComponents()
        afternoonComponents.hour = 14
        afternoonComponents.minute = 0
        
        let afternoonTrigger = UNCalendarNotificationTrigger(dateMatching: afternoonComponents, repeats: true)
        let afternoonRequest = UNNotificationRequest(identifier: "afternoon_reminder", content: afternoonContent, trigger: afternoonTrigger)
        
        UNUserNotificationCenter.current().add(afternoonRequest)
    }
}

struct PrivacyPolicyView: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Text("Datenschutzerklärung")
                    .font(.largeTitle)
                    .bold()
                    .padding(.bottom)
                
                Text("Datenerfassung")
                    .font(.headline)
                
                Text("Diese App speichert alle Daten lokal auf deinem Gerät. Es werden keine persönlichen Daten an externe Server übertragen.")
                
                Text("HealthKit Integration")
                    .font(.headline)
                
                Text("Wenn aktiviert, werden Koffeinkonsum-Daten mit Apple Health synchronisiert. Diese Daten bleiben in deinem persönlichen iCloud-Konto und werden nicht mit dem App-Entwickler geteilt.")
                
                Text("Kontakt")
                    .font(.headline)
                
                Text("Bei Fragen zum Datenschutz kontaktiere uns unter: privacy@example.com")
            }
            .padding()
        }
        .navigationTitle("Datenschutz")
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
    }
} 