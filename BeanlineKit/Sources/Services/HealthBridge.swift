import Foundation
import HealthKit

/// Apple Health, with the smallest possible footprint (REDESIGN § 5.7):
/// write `dietaryCaffeine`, read `sleepAnalysis`. Everything is optional.
public actor HealthBridge {
    public static let shared = HealthBridge()

    private let store = HKHealthStore()
    private let caffeineType = HKQuantityType(.dietaryCaffeine)
    private let sleepType = HKCategoryType(.sleepAnalysis)

    public static var isAvailable: Bool { HKHealthStore.isHealthDataAvailable() }

    /// Shows the system sheet for the requested permissions (only those not yet asked).
    public func requestAuthorization(writeCaffeine: Bool, readSleep: Bool) async throws {
        guard Self.isAvailable, writeCaffeine || readSleep else { return }
        let share: Set<HKSampleType> = writeCaffeine ? [caffeineType] : []
        let read: Set<HKObjectType> = readSleep ? [sleepType] : []
        try await store.requestAuthorization(toShare: share, read: read)
    }

    /// Whether writing caffeine is currently allowed.
    public var canWriteCaffeine: Bool {
        Self.isAvailable && store.authorizationStatus(for: caffeineType) == .sharingAuthorized
    }

    /// Writes one caffeine sample and returns its UUID (stored as `healthKitUUID`).
    public func saveCaffeine(milligrams: Int, at date: Date, entryID: UUID) async throws -> UUID? {
        guard canWriteCaffeine, milligrams > 0 else { return nil }
        let sample = HKQuantitySample(
            type: caffeineType,
            quantity: HKQuantity(unit: .gramUnit(with: .milli), doubleValue: Double(milligrams)),
            start: date,
            end: date,
            metadata: [HKMetadataKeyExternalUUID: entryID.uuidString]
        )
        try await store.save(sample)
        Log.health.info("Wrote \(milligrams) mg caffeine to Health.")
        return sample.uuid
    }

    /// Deletes the sample written for an entry. Missing samples are not an error.
    public func deleteCaffeine(sampleID: UUID) async throws {
        guard Self.isAvailable else { return }
        let predicate = HKQuery.predicateForObject(with: sampleID)
        let count = try await store.deleteObjects(of: caffeineType, predicate: predicate)
        Log.health.info("Deleted \(count) caffeine sample(s) from Health.")
    }

    /// Asleep intervals in `window`, clipped to it.
    public func asleepIntervals(in window: DateInterval) async throws -> [DateInterval] {
        guard Self.isAvailable else { return [] }
        let predicate = HKQuery.predicateForSamples(withStart: window.start, end: window.end)
        let descriptor = HKSampleQueryDescriptor(
            predicates: [.categorySample(type: sleepType, predicate: predicate)],
            sortDescriptors: [SortDescriptor(\.startDate)]
        )
        let asleep = HKCategoryValueSleepAnalysis.allAsleepValues.map(\.rawValue)
        return try await descriptor.result(for: store).compactMap { sample in
            guard asleep.contains(sample.value) else { return nil }
            let start = max(sample.startDate, window.start)
            let end = min(sample.endDate, window.end)
            return end > start ? DateInterval(start: start, end: end) : nil
        }
    }

    /// The night that began on the evening of `dateStamp`, or `nil` without data.
    public func night(startingOn dateStamp: Date, calendar: Calendar = .current) async throws -> NightSummary? {
        SleepNights.summarize(try await asleepIntervals(in: SleepNights.window(forNightStartingOn: dateStamp, calendar: calendar)))
    }
}
