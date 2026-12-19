import BeanlineKit
import CaffeineModel
import Observation
import SwiftData
import SwiftUI

enum AppTab: Hashable, CaseIterable {
    case now, history, drinks
}

/// App-wide state and the actions that touch more than one screen: logging with undo, the
/// side effects after a change (Health, widgets, reminders, Live Activity) and navigation.
@Observable
@MainActor
final class AppModel {
    let container: ModelContainer
    let settings: SettingsStore
    @ObservationIgnored let liveActivity = LiveActivityController()

    var selectedTab: AppTab = .now
    var pour: PourRequest?
    var showsSettings = false
    var toast: Toast?
    /// Bumped on every save, so time-dependent views re-evaluate with the current moment.
    private(set) var dataVersion = 0

    /// What the "Eingießen" sheet starts with.
    struct PourRequest: Identifiable {
        let id = UUID()
        var drink: DrinkChoice?
        /// A preset time, e.g. when adding a drink to a past day from the history.
        var date: Date?
    }

    struct Toast: Identifiable, Equatable {
        let id = UUID()
        let text: String
        let entryID: PersistentIdentifier
    }

    init(container: ModelContainer, settings: SettingsStore = SettingsStore()) {
        self.container = container
        self.settings = settings
    }

    private var context: ModelContext { container.mainContext }

    // MARK: Lifecycle

    func launch() async {
        do {
            _ = try await StoreBootstrap(modelContainer: container).run()
        } catch {
            Log.store.error("Store bootstrap failed: \(error.localizedDescription, privacy: .public)")
        }
        #if DEBUG
        DemoData.seedIfRequested(in: context)
        #endif
        await becameActive()
    }

    /// On launch and every return to the foreground: pull last night from Health, then bring
    /// widgets, reminders and the Live Activity up to date.
    func becameActive() async {
        await importLastNightFromHealth()
        await afterChange(startActivity: false)
    }

    // MARK: Logging

    func log(_ choice: DrinkChoice, size: DrinkSize? = nil, milligrams: Int? = nil, at date: Date? = nil) {
        let entry = BeanlineData.log(
            choice,
            size: size,
            milligrams: milligrams,
            at: date ?? AppClock.now,
            dailyLimit: settings.dailyLimitMg,
            in: context
        )
        save()
        Haptics.success()
        showToast(Toast(text: "\(choice.name) · \(entry.caffeineMg) mg", entryID: entry.persistentModelID))
        writeToHealth(entry)
        Task { await afterChange(startActivity: true) }
    }

    func undo(_ toast: Toast) {
        self.toast = nil
        guard let entry = context.model(for: toast.entryID) as? ConsumptionEntry, !entry.isDeleted else { return }
        delete(entry)
    }

    private func showToast(_ toast: Toast) {
        withAnimation(.smooth) { self.toast = toast }
        AccessibilityNotification.Announcement(toast.text).post()
        Task {
            try? await Task.sleep(for: .seconds(4))
            if self.toast?.id == toast.id {
                withAnimation(.smooth) { self.toast = nil }
            }
        }
    }

    // MARK: Editing

    func delete(_ entry: ConsumptionEntry) {
        if let sampleID = entry.healthKitUUID {
            Task { try? await HealthBridge.shared.deleteCaffeine(sampleID: sampleID) }
        }
        context.delete(entry)
        save()
        Task { await afterChange(startActivity: false) }
    }

    func update(_ entry: ConsumptionEntry, milligrams: Int, date: Date) {
        guard entry.caffeineMg != milligrams || entry.timestamp != date else { return }
        entry.caffeineMg = max(0, milligrams)
        entry.timestamp = date
        if let sampleID = entry.healthKitUUID {
            entry.healthKitUUID = nil
            Task { try? await HealthBridge.shared.deleteCaffeine(sampleID: sampleID) }
        }
        save()
        writeToHealth(entry)
        Task { await afterChange(startActivity: false) }
    }

    func rateNight(_ stamp: Date, quality: SleepQuality?) {
        try? BeanlineData.rateNight(stamp, quality: quality, in: context)
        save()
        Haptics.selection()
        Task { await afterChange(startActivity: false) }
    }

    func setCaffeineFree(_ day: Date, _ value: Bool) {
        try? BeanlineData.setCaffeineFree(day, value, in: context)
        save()
        Task { await afterChange(startActivity: false) }
    }

    func deleteEverything() {
        do {
            try BeanlineData.deleteEverything(in: context)
        } catch {
            Log.store.error("Deleting everything failed: \(error.localizedDescription, privacy: .public)")
        }
        toast = nil
        Task { await afterChange(startActivity: false) }
    }

    // MARK: Side effects

    func save() {
        dataVersion &+= 1
        do {
            try context.save()
        } catch {
            Log.store.error("Saving failed: \(error.localizedDescription, privacy: .public)")
        }
    }

    /// Widgets, reminders and the Live Activity follow every change.
    func afterChange(startActivity: Bool) async {
        await BeanlineData.didChange(container: container)
        // Siri's "Log <drink> in Beanline" offers the current favourites.
        BeanlineShortcuts.updateAppShortcutParameters()
        await liveActivity.refresh(container: container, startIfNeeded: startActivity)
    }

    private func writeToHealth(_ entry: ConsumptionEntry) {
        guard settings.healthWriteCaffeine else { return }
        let milligrams = entry.caffeineMg, date = entry.timestamp, id = entry.id
        Task {
            do {
                if let sampleID = try await HealthBridge.shared.saveCaffeine(milligrams: milligrams, at: date, entryID: id), !entry.isDeleted {
                    entry.healthKitUUID = sampleID
                    save()
                }
            } catch {
                Log.health.error("Writing caffeine failed: \(error.localizedDescription, privacy: .public)")
            }
        }
    }

    private func importLastNightFromHealth() async {
        guard settings.healthReadSleep else { return }
        let stamp = BeanlineData.lastNightStamp(now: AppClock.now)
        do {
            if let night = try await HealthBridge.shared.night(startingOn: stamp) {
                try BeanlineData.applyHealthNight(night, stamp: stamp, in: context)
                save()
            }
        } catch {
            Log.health.error("Reading sleep failed: \(error.localizedDescription, privacy: .public)")
        }
    }

    // MARK: Permissions

    func setHealthWrite(_ on: Bool) async {
        if on { try? await HealthBridge.shared.requestAuthorization(writeCaffeine: true, readSleep: false) }
        settings.healthWriteCaffeine = on
    }

    func setHealthRead(_ on: Bool) async {
        if on { try? await HealthBridge.shared.requestAuthorization(writeCaffeine: false, readSleep: true) }
        settings.healthReadSleep = on
        if on { await importLastNightFromHealth() }
    }

    /// Switches a reminder; switching one on asks for notification permission first.
    func setReminder(_ keyPath: ReferenceWritableKeyPath<SettingsStore, Bool>, _ on: Bool) async {
        if on { await ReminderScheduler.requestAuthorization() }
        settings[keyPath: keyPath] = on
        await ReminderScheduler.refresh(container: container)
    }

    // MARK: Navigation

    func open(_ url: URL) {
        guard url.scheme == "beanline" else { return }
        switch url.host() {
        case "add": go(to: .pour)
        case "history": go(to: .history)
        default: go(to: .now)
        }
    }

    func go(to route: AppRoute) {
        switch route {
        case .now:
            selectedTab = .now
        case .history:
            selectedTab = .history
        case .pour:
            showsSettings = false
            selectedTab = .now
            pour = PourRequest()
        }
    }
}
