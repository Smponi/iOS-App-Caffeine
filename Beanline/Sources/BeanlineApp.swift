import BeanlineKit
import SwiftData
import SwiftUI

@main
struct BeanlineApp: App {
    @State private var appearance = AppearanceModel()

    init() {
        LegacySettingsImporter.importIfNeeded()
    }

    var body: some Scene {
        WindowGroup {
            switch BeanlineStore.shared {
            case .success(let container):
                ContentView()
                    .environment(appearance)
                    .preferredColorScheme(appearance.option.colorScheme)
                    .modelContainer(container)
                    .task { await bootstrap(container) }
            case .failure(let error):
                StoreUnavailableView(error: error)
            }
        }
    }

    private func bootstrap(_ container: ModelContainer) async {
        do {
            _ = try await StoreBootstrap(modelContainer: container).run()
        } catch {
            Log.store.error("Store bootstrap failed: \(error.localizedDescription, privacy: .public)")
        }
    }
}

/// Shown instead of the app if the data store cannot be opened (e.g. a missing entitlement).
struct StoreUnavailableView: View {
    let error: any Error

    var body: some View {
        ContentUnavailableView {
            Label("store.unavailable.title", systemImage: "externaldrive.badge.exclamationmark")
        } description: {
            Text("store.unavailable.description")
        }
        .onAppear { Log.store.fault("Store unavailable: \(String(describing: error), privacy: .public)") }
    }
}
