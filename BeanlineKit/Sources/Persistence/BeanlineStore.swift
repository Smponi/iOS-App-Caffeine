import Foundation
import SwiftData

/// The one place that knows where Beanline's data lives and how to open it.
///
/// The app, the widget extension, App Intents and the Live Activity all open the same SQLite
/// store in the App Group container through ``shared``, always with the versioned schema and
/// the migration plan.
public enum BeanlineStore {
    public static let fileName = "Beanline.store"

    /// Errors opening the store.
    public enum StoreError: Error {
        case appGroupUnavailable
    }

    /// The process-wide container, opened lazily on first access.
    ///
    /// Opening can fail (e.g. the App Group entitlement is missing). Callers decide how to
    /// degrade instead of crashing: the app shows an error state, widgets a placeholder.
    public static let shared: Result<ModelContainer, any Error> = Result {
        guard let url = defaultStoreURL else { throw StoreError.appGroupUnavailable }
        return try makeContainer(url: url)
    }

    /// `<App Group>/Library/Application Support/Beanline.store`
    public static var defaultStoreURL: URL? {
        AppGroup.containerURL?
            .appending(path: "Library", directoryHint: .isDirectory)
            .appending(path: "Application Support", directoryHint: .isDirectory)
            .appending(path: fileName, directoryHint: .notDirectory)
    }

    /// The schema of the current version.
    public static var schema: Schema { Schema(versionedSchema: CurrentSchema.self) }

    /// Opens (and if necessary migrates) the store at `url`.
    ///
    /// Data protection: the store uses `completeUntilFirstUserAuthentication`. `complete` would
    /// lock widgets, notification actions and Live Activity intents out while the device is
    /// locked; this class keeps the data encrypted until the first unlock after boot.
    public static func makeContainer(url: URL) throws -> ModelContainer {
        let directory = url.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try applyFileProtection(to: directory)

        let configuration = ModelConfiguration(
            "Beanline",
            schema: schema,
            url: url,
            allowsSave: true,
            cloudKitDatabase: .none
        )
        let container = try ModelContainer(
            for: schema,
            migrationPlan: BeanlineMigrationPlan.self,
            configurations: [configuration]
        )
        for suffix in ["", "-wal", "-shm"] {
            let file = URL(filePath: url.path(percentEncoded: false) + suffix)
            if FileManager.default.fileExists(atPath: file.path(percentEncoded: false)) {
                try? applyFileProtection(to: file)
            }
        }
        Log.store.info("Opened store (schema \(CurrentSchema.versionIdentifier.description, privacy: .public)).")
        return container
    }

    /// An in-memory container for previews and tests.
    public static func makeInMemoryContainer() throws -> ModelContainer {
        let configuration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true, cloudKitDatabase: .none)
        return try ModelContainer(for: schema, migrationPlan: BeanlineMigrationPlan.self, configurations: [configuration])
    }

    private static func applyFileProtection(to url: URL) throws {
        #if os(iOS)
        try FileManager.default.setAttributes(
            [.protectionKey: FileProtectionType.completeUntilFirstUserAuthentication],
            ofItemAtPath: url.path(percentEncoded: false)
        )
        #endif
    }
}
