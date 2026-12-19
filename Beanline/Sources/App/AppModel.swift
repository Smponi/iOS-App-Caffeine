import BeanlineKit
import CaffeineModel
import Observation
import SwiftData
import SwiftUI

enum AppTab: Hashable, CaseIterable {
    case now, history, drinks
}

/// App-wide state and the actions that touch more than one screen: logging and editing with
/// a notice and undo, the side effects after a change (Health, widgets, reminders, Live
/// Activity) and navigation.
@Observable
@MainActor
final class AppModel {
    let container: ModelContainer
    let settings: SettingsStore
    @ObservationIgnored let liveActivity = LiveActivityController()

    var selectedTab: AppTab = .now
    var pour: PourRequest?
    var showsSettings = false
    private(set) var notice: Notice?
    /// Bumped on every save, so time-dependent views re-evaluate with the current moment.
    private(set) var dataVersion = 0

    /// What the "Eingießen" sheet starts with.
    struct PourRequest: Identifiable {
        let id = UUID()
        var drink: DrinkChoice?
        /// A preset time, e.g. when adding a drink to a past day from the history.
        var date: Date?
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
        let id = entry.persistentModelID
        notify(Notice(
            symbol: choice.symbolName,
            title: String(localized: "Logged"),
            detail: String(localized: "\(choice.name) · \(entry.caffeineMg) mg"),
            undo: { [weak self] in
                guard let self, let entry = self.context.model(for: id) as? ConsumptionEntry, !entry.isDeleted else { return }
                self.remove(entry)
            }
        ))
        writeToHealth(entry)
        Task { await afterChange(startActivity: true) }
    }

    // MARK: Notices

    func notify(_ notice: Notice) {
        withAnimation(.smooth) { self.notice = notice }
        AccessibilityNotification.Announcement([notice.title, notice.detail].compactMap(\.self).joined(separator: ", ")).post()
        Task {
            try? await Task.sleep(for: notice.duration)
            dismissNotice(notice)
        }
    }

    func dismissNotice(_ notice: Notice) {
        guard self.notice?.id == notice.id else { return }
        withAnimation(.smooth) { self.notice = nil }
    }

    func undo(_ notice: Notice) {
        dismissNotice(notice)
        notice.undo?()
        Haptics.impact(.soft)
    }

    // MARK: Editing

    /// Deletes an entry at once; the notice offers to put it back.
    func delete(_ entry: ConsumptionEntry) {
        let snapshot = EntrySnapshot(entry)
        remove(entry)
        Haptics.impact()
        notify(Notice(
            symbol: "trash",
            title: String(localized: "Deleted"),
            detail: String(localized: "\(snapshot.drinkName) · \(snapshot.caffeineMg) mg"),
            undo: { [weak self] in
                guard let self else { return }
                let entry = snapshot.restore(in: self.context)
                self.save()
                self.writeToHealth(entry)
                Task { await self.afterChange(startActivity: false) }
            }
        ))
    }

    private func remove(_ entry: ConsumptionEntry) {
        if let sampleID = entry.healthKitUUID {
            Task { try? await HealthBridge.shared.deleteCaffeine(sampleID: sampleID) }
        }
        context.delete(entry)
        save()
        Task { await afterChange(startActivity: false) }
    }

    func update(_ entry: ConsumptionEntry, milligrams: Int, date: Date) {
        guard entry.caffeineMg != milligrams || entry.timestamp != date else { return }
        let old = (milligrams: entry.caffeineMg, date: entry.timestamp)
        change(entry, milligrams: milligrams, date: date)
        let id = entry.persistentModelID
        notify(Notice(
            symbol: "pencil",
            title: String(localized: "Changed"),
            detail: String(localized: "\(entry.drinkName) · \(entry.caffeineMg) mg · \(entry.timestamp.formatted(date: .omitted, time: .shortened))"),
            undo: { [weak self] in
                guard let self, let entry = self.context.model(for: id) as? ConsumptionEntry, !entry.isDeleted else { return }
                self.change(entry, milligrams: old.milligrams, date: old.date)
            }
        ))
    }

    private func change(_ entry: ConsumptionEntry, milligrams: Int, date: Date) {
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
        applyCaffeineFree(day, value)
        Haptics.selection()
        notify(Notice(
            symbol: value ? "leaf" : "xmark",
            title: value ? String(localized: "Marked caffeine-free") : String(localized: "No longer caffeine-free"),
            detail: day.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated)),
            undo: { [weak self] in self?.applyCaffeineFree(day, !value) }
        ))
    }

    private func applyCaffeineFree(_ day: Date, _ value: Bool) {
        try? BeanlineData.setCaffeineFree(day, value, in: context)
        save()
        Task { await afterChange(startActivity: false) }
    }

    // MARK: Drinks

    func addFavorite(_ drink: LibraryDrink, order: Int) {
        let definition = drink.makeDefinition(isFavorite: true, favoriteOrder: order)
        context.insert(definition)
        drinksChanged()
        let id = definition.persistentModelID
        notifyFavorite(name: definition.displayName, symbol: definition.symbolName, added: true) { [weak self] in
            guard let self, let drink = self.storedDrink(id) else { return }
            self.context.delete(drink)
            self.drinksChanged()
        }
    }

    func addFavorite(_ drink: DrinkDefinition, order: Int) {
        let old = (isFavorite: drink.isFavorite, order: drink.favoriteOrder)
        drink.isFavorite = true
        drink.favoriteOrder = order
        drinksChanged()
        let id = drink.persistentModelID
        notifyFavorite(name: drink.displayName, symbol: drink.symbolName, added: true) { [weak self] in
            guard let self, let drink = self.storedDrink(id) else { return }
            drink.isFavorite = old.isFavorite
            drink.favoriteOrder = old.order
            self.drinksChanged()
        }
    }

    func removeFavorite(_ drink: DrinkDefinition) {
        let name = drink.displayName, symbol = drink.symbolName
        if drink.isCustom {
            let order = drink.favoriteOrder, id = drink.persistentModelID
            drink.isFavorite = false
            drinksChanged()
            notifyFavorite(name: name, symbol: symbol, added: false) { [weak self] in
                guard let self, let drink = self.storedDrink(id) else { return }
                drink.isFavorite = true
                drink.favoriteOrder = order
                self.drinksChanged()
            }
        } else {
            // Library drinks are stored only while they are favourites.
            let snapshot = DrinkSnapshot(drink)
            context.delete(drink)
            drinksChanged()
            notifyFavorite(name: name, symbol: symbol, added: false) { [weak self] in
                guard let self else { return }
                snapshot.restore(in: self.context)
                self.drinksChanged()
            }
        }
    }

    /// Deletes a custom drink at once; entries logged with it stay. The notice offers to
    /// put it back.
    func deleteDrink(_ drink: DrinkDefinition) {
        let snapshot = DrinkSnapshot(drink)
        context.delete(drink)
        drinksChanged()
        Haptics.impact()
        notify(Notice(
            symbol: "trash",
            title: String(localized: "Deleted"),
            detail: snapshot.name,
            undo: { [weak self] in
                guard let self else { return }
                snapshot.restore(in: self.context)
                self.drinksChanged()
            }
        ))
    }

    /// The drink behind an id, unless it was deleted in the meantime.
    private func storedDrink(_ id: PersistentIdentifier) -> DrinkDefinition? {
        guard let drink = context.model(for: id) as? DrinkDefinition, !drink.isDeleted else { return nil }
        return drink
    }

    func drinksChanged() {
        save()
        Task { await afterChange(startActivity: false) }
    }

    private func notifyFavorite(name: String, symbol: String, added: Bool, undo: @escaping @MainActor () -> Void) {
        notify(Notice(
            symbol: added ? "star.fill" : "star.slash",
            title: added ? String(localized: "New favorite") : String(localized: "No longer a favorite"),
            detail: name,
            undo: undo
        ))
    }

    func deleteEverything() {
        do {
            try BeanlineData.deleteEverything(in: context)
        } catch {
            Log.store.error("Deleting everything failed: \(error.localizedDescription, privacy: .public)")
        }
        notice = nil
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
