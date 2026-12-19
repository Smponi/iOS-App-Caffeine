import BeanlineKit
import CaffeineModel
import StoreKit
import SwiftData
import SwiftUI
import UniformTypeIdentifiers

/// Settings (REDESIGN § 5.5) – a sheet, not a tab. The tip jar follows in 1.1.
struct SettingsSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(SettingsStore.self) private var settings
    @Environment(\.dismiss) private var dismiss
    @Environment(\.requestReview) private var requestReview
    @Environment(\.atmosphere) private var atmosphere

    @State private var confirmsDeletion = false
    @State private var suggestedBedtime: Bedtime?
    @State private var export: CSVFile?

    var body: some View {
        @Bindable var settings = settings
        NavigationStack {
            Form {
                yourBody(settings: settings)
                health
                reminders
                Section("Appearance") {
                    Picker("Theme", selection: $settings.appearance) {
                        Text("System").tag(AppearancePreference.system)
                        Text("Light").tag(AppearancePreference.light)
                        Text("Dark").tag(AppearancePreference.dark)
                    }
                    Toggle("Haptics", isOn: $settings.hapticsEnabled)
                }
                data
                about
            }
            .scrollContentBackground(.hidden)
            .navigationTitle(Text("Settings"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .tint(atmosphere.palette.ink)
        }
        .task { await prepareExport() }
    }

    // MARK: Mein Körper

    @ViewBuilder
    private func yourBody(settings: SettingsStore) -> some View {
        @Bindable var settings = settings
        Section {
            Stepper(value: $settings.dailyLimitMg, in: SettingsSnapshot.dailyLimitRange, step: 25) {
                LabeledContent("Daily limit") {
                    Text(settings.dailyLimitMg == 0 ? String(localized: "None") : "\(settings.dailyLimitMg) mg")
                        .monospacedDigit()
                }
            }
            Picker("Metabolism", selection: $settings.metabolism) {
                Text("Fast · 3 h").tag(Metabolism.fast)
                Text("Normal · 5 h").tag(Metabolism.normal)
                Text("Slow · 7 h").tag(Metabolism.slow)
            }
            Stepper(value: $settings.sleepThresholdMg, in: 10...150, step: 5) {
                LabeledContent("Sleep zone below") {
                    Text(verbatim: "\(settings.sleepThresholdMg) mg").monospacedDigit()
                }
            }
            DatePicker("Bedtime", selection: bedtimeBinding, displayedComponents: .hourAndMinute)
            if let suggestedBedtime, suggestedBedtime != settings.bedtime {
                Button("Use bedtime from Health (\(timeString(suggestedBedtime)))") {
                    settings.bedtime = suggestedBedtime
                }
            }
        } header: {
            Text("Your body")
        } footer: {
            Text("Up to 400 mg a day are considered safe for healthy adults, up to 200 mg during pregnancy (EFSA). Metabolism is how fast your body breaks caffeine down: the half-life. Most people are “normal”; if coffee keeps you awake for long, choose “slow”.")
        }
        .task(id: settings.healthReadSleep) { await loadBedtimeSuggestion() }
    }

    private var bedtimeBinding: Binding<Date> {
        Binding {
            Calendar.current.date(bySettingHour: settings.bedtime.hour, minute: settings.bedtime.minute, second: 0, of: .now) ?? .now
        } set: { date in
            let c = Calendar.current.dateComponents([.hour, .minute], from: date)
            settings.bedtime = Bedtime(hour: c.hour ?? 23, minute: c.minute ?? 0)
        }
    }

    private func timeString(_ bedtime: Bedtime) -> String {
        let date = Calendar.current.date(bySettingHour: bedtime.hour, minute: bedtime.minute, second: 0, of: .now) ?? .now
        return Copy.time(date)
    }

    private func loadBedtimeSuggestion() async {
        guard settings.healthReadSleep else {
            suggestedBedtime = nil
            return
        }
        var bedtimes: [Date] = []
        let today = Calendar.current.startOfDay(for: .now)
        for offset in 1...14 {
            guard let day = Calendar.current.date(byAdding: .day, value: -offset, to: today),
                  let night = try? await HealthBridge.shared.night(startingOn: day) else { continue }
            bedtimes.append(night.bedtime)
        }
        suggestedBedtime = bedtimes.count >= 3 ? SleepNights.suggestedBedtime(from: bedtimes) : nil
    }

    // MARK: Apple Health

    @ViewBuilder
    private var health: some View {
        if HealthBridge.isAvailable {
            Section {
                Toggle("Save caffeine", isOn: Binding(get: { settings.healthWriteCaffeine }, set: { on in Task { await model.setHealthWrite(on) } }))
                Toggle("Read sleep", isOn: Binding(get: { settings.healthReadSleep }, set: { on in Task { await model.setHealthRead(on) } }))
            } header: {
                Text("Apple Health")
            } footer: {
                Text("Beanline saves each drink as caffeine and reads how long you slept. Nothing leaves your device.")
            }
        }
    }

    // MARK: Erinnerungen

    private var reminders: some View {
        let times = BeanlineData.reminderTimes(now: AppClock.now, in: model.container.mainContext)
        return Section {
            Toggle(isOn: reminderBinding(\.deadlineReminderEnabled)) {
                Text("Last coffee")
                Text("15 minutes before your deadline.")
            }
            Toggle(isOn: reminderBinding(\.sleepCheckReminderEnabled)) {
                Text("Morning sleep check")
                Text(sleepCheckDetail(times))
            }
            Toggle(isOn: reminderBinding(\.trackingReminderEnabled)) {
                Text("Tracking reminder")
                Text("At \(clock(times.tracking)), only if nothing is logged by then.")
            }
        } header: {
            Text("Reminders")
        } footer: {
            Text("The times follow your days: Beanline learns them from your history and Apple Health, right on this iPhone.")
        }
    }

    private func sleepCheckDetail(_ times: ReminderTimes) -> String {
        let time = clock(times.sleepCheck)
        return switch times.sleepCheckSource {
        case .wakeTime: String(localized: "At \(time), after you usually wake up. With answer buttons.")
        case .firstDrink: String(localized: "At \(time), around your first coffee. With answer buttons.")
        case .fallback: String(localized: "At \(time), with answer buttons.")
        }
    }

    private func clock(_ minutes: Int) -> String {
        Copy.time(Calendar.current.date(bySettingHour: minutes / 60, minute: minutes % 60, second: 0, of: .now) ?? .now)
    }

    private func reminderBinding(_ keyPath: ReferenceWritableKeyPath<SettingsStore, Bool>) -> Binding<Bool> {
        Binding {
            settings[keyPath: keyPath]
        } set: { on in
            Task { await model.setReminder(keyPath, on) }
        }
    }

    // MARK: Daten

    private var data: some View {
        Section {
            if let export {
                ShareLink(item: export, preview: SharePreview(Text(verbatim: export.fileName))) {
                    Label("Export (CSV)", systemImage: "square.and.arrow.up")
                }
            } else {
                Label("Export (CSV)", systemImage: "square.and.arrow.up")
                    .foregroundStyle(.secondary)
            }
            Button(role: .destructive) {
                confirmsDeletion = true
            } label: {
                Label("Delete all data", systemImage: "trash")
                    .foregroundStyle(atmosphere.palette.alert)
            }
            .confirmationDialog("Delete all data?", isPresented: $confirmsDeletion, titleVisibility: .visible) {
                Button("Delete everything", role: .destructive) {
                    model.deleteEverything()
                    Task { await prepareExport() }
                }
            } message: {
                Text("All drinks, nights and caffeine-free days are deleted from this iPhone. This can’t be undone. Data already in Apple Health stays there.")
            }
        } header: {
            Text("Data")
        }
    }

    private func prepareExport() async {
        let rows = (try? BeanlineData.exportRows(in: model.container.mainContext)) ?? []
        export = rows.isEmpty ? nil : CSVFile(text: CSVExporter.csv(rows))
    }

    // MARK: Über

    private var about: some View {
        Section {
            LabeledContent("Version", value: Self.version)
            Button("Rate Beanline") { requestReview() }
            NavigationLink("Privacy") { TextPage(kind: .privacy) }
            NavigationLink("Medical note") { TextPage(kind: .medical) }
        } header: {
            Text("About")
        }
    }

    private static var version: String {
        let info = Bundle.main.infoDictionary
        let version = info?["CFBundleShortVersionString"] as? String ?? "–"
        let build = info?["CFBundleVersion"] as? String ?? "–"
        return "\(version) (\(build))"
    }
}

/// The CSV export, written to a temporary file when shared.
struct CSVFile: Transferable {
    let text: String

    var fileName: String {
        "Beanline-\(Date.now.formatted(.iso8601.year().month().day())).csv"
    }

    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(exportedContentType: .commaSeparatedText) { file in
            let url = URL.temporaryDirectory.appending(path: file.fileName)
            try Data(file.text.utf8).write(to: url, options: .atomic)
            return SentTransferredFile(url)
        }
    }
}

/// Privacy and medical note.
struct TextPage: View {
    enum Kind { case privacy, medical }
    let kind: Kind

    var body: some View {
        ScrollView {
            Text(text)
                .serif(19, relativeTo: .body)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(24)
        }
        .navigationTitle(kind == .privacy ? Text("Privacy") : Text("Medical note"))
        .navigationBarTitleDisplayMode(.inline)
    }

    private var text: LocalizedStringKey {
        switch kind {
        case .privacy:
            "Beanline collects no data. Everything you log stays on this iPhone, in the app and its widgets. There is no account, no server, no tracking and no advertising.\n\nIf you switch it on, Beanline saves caffeine in Apple Health and reads your sleep duration from it. Health data never leaves your device through Beanline.\n\nYou can export or delete all data at any time in the settings."
        case .medical:
            "Beanline is not a medical device and does not replace medical advice. The caffeine curve is an estimate based on an average model (absorption over 45 minutes, exponential breakdown with your chosen half-life). Real values depend on your body, medication, pregnancy and much more.\n\nIf you have health concerns about caffeine, talk to a doctor."
        }
    }
}
