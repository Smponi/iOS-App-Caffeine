#if DEBUG
import BeanlineKit
import CaffeineModel
import SwiftUI

/// Debug-only: the widget and Live Activity views at their system sizes, for visual review
/// where the simulator's widget gallery is unavailable. Launch argument `-widgetGallery`.
struct WidgetGallery: View {
    @Environment(\.colorScheme) private var colorScheme

    static var isRequested: Bool { ProcessInfo.processInfo.arguments.contains("-widgetGallery") }

    var body: some View {
        // The canvas afternoon (15:20), so the views can be compared with the design.
        let entry = NowProvider.sample()
        let atmosphere = Atmosphere(phase: entry.status.phase, colorScheme: colorScheme)
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                HStack(spacing: 16) {
                    tile(NowWidgetView(entry: entry, familyOverride: .systemSmall), width: 170, background: atmosphere)
                    VStack(spacing: 12) {
                        lockScreen(NowWidgetView(entry: entry, familyOverride: .accessoryCircular), width: 72, height: 72)
                        lockScreen(NowWidgetView(entry: entry, familyOverride: .accessoryRectangular), width: 160, height: 72)
                    }
                }
                tile(NowWidgetView(entry: entry, familyOverride: .systemMedium), width: 364, background: atmosphere)
                LockScreenView(state: activityState(entry), isStale: false)
                    .background(Color(r: 43, g: 24, b: 14, a: 0.85), in: .rect(cornerRadius: 26))
            }
            .padding(16)
        }
        .background(Color(hex: 0x1C2A4A).ignoresSafeArea())
    }

    private func tile(_ view: some View, width: CGFloat, background: Atmosphere) -> some View {
        view
            .padding(16)
            .frame(width: width, height: 170)
            .background(background.gradient, in: .rect(cornerRadius: 26, style: .continuous))
    }

    private func lockScreen(_ view: some View, width: CGFloat, height: CGFloat) -> some View {
        view
            .frame(width: width, height: height)
            .foregroundStyle(.white)
            .environment(\.colorScheme, .dark)
    }

    private func activityState(_ entry: NowEntry) -> BeanlineActivityAttributes.ContentState {
        .init(
            intakes: NowProvider.sampleIntakes,
            updatedAt: entry.date,
            settings: SettingsSnapshot(halfLifeHours: 4, bedtime: Bedtime(hour: 23, minute: 30)),
            lastDrinkName: "Espresso",
            lastDrinkTime: entry.date.addingTimeInterval(-140 * 60),
            quickDrink: entry.quickDrinks.first
        )
    }
}
#endif
