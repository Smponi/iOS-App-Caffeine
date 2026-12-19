import ActivityKit
import AppIntents
import BeanlineKit
import CaffeineModel
import SwiftUI
import WidgetKit

/// Lock Screen banner and Dynamic Island (canvas: System). Always dark: on the Lock Screen
/// over a translucent espresso tint, in the island on black.
struct BeanlineLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: BeanlineActivityAttributes.self) { context in
            LockScreenView(state: context.state, isStale: context.isStale)
                .activityBackgroundTint(Color(r: 43, g: 24, b: 14, a: 0.42))
                .activitySystemActionForegroundColor(Island.cream)
                .widgetURL(URL(string: "beanline://now"))
        } dynamicIsland: { context in
            let model = ActivityModel(state: context.state, isStale: context.isStale)
            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    HStack(alignment: .firstTextBaseline, spacing: 4) {
                        if model.isInSleepZone {
                            Text(Copy.inSleepZone)
                                .font(.system(size: 17, weight: .semibold))
                        } else {
                            Text(model.level, format: .number.grouping(.never))
                                .font(.system(size: 28, design: .serif))
                            Text(Copy.mgInYou)
                                .font(.system(size: 14, design: .serif))
                                .foregroundStyle(Island.cream2)
                        }
                    }
                    .lineLimit(1)
                    .fixedSize()
                    .foregroundStyle(Island.cream)
                    .padding(.leading, 6)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    if let deadline = model.status.deadline, !model.isInSleepZone {
                        VStack(alignment: .trailing, spacing: 0) {
                            Text(Copy.espressoUntil)
                                .font(.system(size: 12))
                                .foregroundStyle(Island.cream2)
                            Text(Copy.time(deadline))
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundStyle(Island.cream)
                        }
                        .padding(.trailing, 6)
                    }
                }
                DynamicIslandExpandedRegion(.bottom) {
                    VStack(spacing: 6) {
                        MiniCaffeineLine(model: model.line, style: .init(line: Island.crema, sleepFill: Color(r: 196, g: 170, b: 230, a: 0.16), lineWidth: 2.2, futureOpacity: 0.35, dotRadius: 4.5))
                            .frame(height: 26)
                        HStack(spacing: 8) {
                            if let id = context.state.quickDrinkID, let name = context.state.quickDrinkName {
                                Button(intent: QuickLogIntent(drinkID: id)) {
                                    Text(name).frame(maxWidth: .infinity, minHeight: 30)
                                }
                                .buttonStyle(IslandButtonStyle())
                            }
                            Link(destination: URL(string: "beanline://add")!) {
                                Text("Pour …").frame(maxWidth: .infinity, minHeight: 30)
                            }
                            .buttonStyle(IslandButtonStyle())
                        }
                    }
                    .padding(.horizontal, 6)
                }
            } compactLeading: {
                CurveGlyph()
                    .stroke(Island.crema, style: StrokeStyle(lineWidth: 2, lineCap: .round))
                    .frame(width: 24, height: 14)
                    .accessibilityLabel(Text(verbatim: "Beanline"))
            } compactTrailing: {
                Text(model.isInSleepZone ? Copy.sleepZone : "\(model.level) mg")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Island.crema)
                    .lineLimit(1)
            } minimal: {
                CurveGlyph()
                    .stroke(Island.crema, style: StrokeStyle(lineWidth: 2, lineCap: .round))
                    .frame(width: 20, height: 12)
                    .accessibilityLabel(Text("\(model.level) milligrams of caffeine in you"))
            }
            .widgetURL(URL(string: "beanline://now"))
            .keylineTint(Island.crema)
        }
    }
}

enum Island {
    static let cream = Color(hex: 0xF6EADF)
    static let cream2 = Color(hex: 0xD9C3B4)
    static let crema = Color(hex: 0xF1CBA4)
    static let lockCream = Color(hex: 0xFFF8F0)
}

/// What the activity shows, evaluated at the moment of the last update.
struct ActivityModel {
    let status: NowStatus
    let line: CaffeineLineModel
    let isStale: Bool

    init(state: BeanlineActivityAttributes.ContentState, isStale: Bool) {
        status = state.status()
        line = CaffeineLineModel(
            intakes: state.intakes,
            window: LineWindow.interval(containing: state.updatedAt),
            now: state.updatedAt,
            settings: state.settings,
            step: 10 * 60
        )
        self.isStale = isStale
    }

    var level: Int { Int(status.level.rounded()) }
    /// Past the stale date (the sleep zone start) the numbers are outdated by design.
    var isInSleepZone: Bool { isStale || status.isInSleepZone }
}

struct LockScreenView: View {
    let state: BeanlineActivityAttributes.ContentState
    let isStale: Bool

    var body: some View {
        let model = ActivityModel(state: state, isStale: isStale)
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .bottom) {
                VStack(alignment: .leading, spacing: 0) {
                    Text(verbatim: "Beanline · \(state.lastDrinkName) \(Copy.time(state.lastDrinkTime))")
                        .font(.system(size: 12, weight: .semibold))
                        .opacity(0.85)
                        .lineLimit(1)
                    if model.isInSleepZone {
                        Text(Copy.inSleepZone)
                            .font(.system(size: 26, design: .serif))
                    } else {
                        HStack(alignment: .firstTextBaseline, spacing: 4) {
                            Text(model.level, format: .number.grouping(.never))
                                .font(.system(size: 34, design: .serif))
                            Text(Copy.mgInYou)
                                .font(.system(size: 16, design: .serif))
                                .opacity(0.85)
                        }
                    }
                }
                Spacer(minLength: 8)
                if !model.isInSleepZone, let start = model.status.sleepZoneStart {
                    VStack(alignment: .trailing, spacing: 0) {
                        Text(Copy.sleepZoneFrom)
                            .font(.system(size: 12, weight: .semibold))
                            .opacity(0.85)
                        Text(Copy.time(start))
                            .font(.system(size: 19, weight: .semibold))
                    }
                }
            }
            MiniCaffeineLine(model: model.line, style: .init(line: Island.lockCream, sleepFill: Color(r: 230, g: 215, b: 255, a: 0.16), lineWidth: 2.2, futureOpacity: 0.4, dotRadius: 4.5))
                .frame(height: 50)
        }
        .foregroundStyle(Island.lockCream)
        .padding(.horizontal, 16)
        .padding(.top, 14)
        .padding(.bottom, 12)
        .accessibilityElement(children: .combine)
    }
}

private struct IslandButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 14, weight: .semibold))
            .foregroundStyle(Island.cream)
            .background(Color(hex: 0x262019), in: .capsule)
            .opacity(configuration.isPressed ? 0.7 : 1)
    }
}
