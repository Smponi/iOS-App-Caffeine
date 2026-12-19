import BeanlineKit
import SwiftUI
import UIKit

/// The app's notion of "now". Release builds use the real clock; debug builds can shift it
/// (launch argument `-demoTime HH:mm`) to look at morning, afternoon and evening on demand.
enum AppClock {
    nonisolated(unsafe) static var offset: TimeInterval = 0

    static var now: Date { Date().addingTimeInterval(offset) }

    static func shifted(_ date: Date) -> Date { date.addingTimeInterval(offset) }
}

/// System haptics, respecting the haptics setting.
@MainActor
enum Haptics {
    private static var isEnabled: Bool { SettingsSnapshot.current().hapticsEnabled }

    static func success() {
        guard isEnabled else { return }
        UINotificationFeedbackGenerator().notificationOccurred(.success)
    }

    static func selection() {
        guard isEnabled else { return }
        UISelectionFeedbackGenerator().selectionChanged()
    }

    static func impact(_ style: UIImpactFeedbackGenerator.FeedbackStyle = .light) {
        guard isEnabled else { return }
        UIImpactFeedbackGenerator(style: style).impactOccurred()
    }
}

extension SleepQuality {
    /// Moon fill on the history rows: empty for a bad night, half for okay, full for rested.
    var moonOpacity: Double {
        switch self {
        case .bad: 0
        case .medium: 0.45
        case .good: 1
        }
    }
}

extension View {
    /// A clear, untinted Liquid Glass circle for a control (REDESIGN § 3.4).
    func glassCircle(_ diameter: CGFloat) -> some View {
        frame(width: diameter, height: diameter)
            .contentShape(.circle)
            .glassEffect(.regular.interactive(), in: .circle)
    }
}

/// The solid espresso capsule for primary actions ("Eintragen · 80 mg", "Weiter").
struct PrimaryCapsuleStyle: ButtonStyle {
    @Environment(\.atmosphere) private var atmosphere
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .sans(17, relativeTo: .headline, weight: .semibold)
            .foregroundStyle(atmosphere.palette.onPrimary)
            .frame(maxWidth: .infinity, minHeight: 56)
            .background(atmosphere.palette.primary.opacity(isEnabled ? 1 : 0.35), in: .capsule)
            .opacity(configuration.isPressed ? 0.85 : 1)
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(.snappy(duration: 0.15), value: configuration.isPressed)
            .contentShape(.capsule)
    }
}

/// A selectable chip: quiet fill, solid ink when selected (no glass inside sheets).
struct ChipStyle: ButtonStyle {
    var isSelected: Bool
    var height: CGFloat = 36
    var horizontalPadding: CGFloat = 14
    @Environment(\.atmosphere) private var atmosphere

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .sans(14, relativeTo: .subheadline, weight: .semibold)
            .lineLimit(1)
            .minimumScaleFactor(0.75)
            .padding(.horizontal, horizontalPadding)
            .frame(minHeight: height)
            .foregroundStyle(isSelected ? atmosphere.palette.onPrimary : atmosphere.palette.ink)
            .background(isSelected ? atmosphere.palette.primary : atmosphere.palette.quietFill, in: .capsule)
            .opacity(configuration.isPressed ? 0.8 : 1)
            .contentShape(.capsule)
    }
}

/// − / + round buttons next to big numbers.
struct StepButton: View {
    let systemImage: String
    let label: LocalizedStringKey
    var diameter: CGFloat = 44
    let action: () -> Void
    @Environment(\.atmosphere) private var atmosphere

    var body: some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 18, weight: .medium))
                .frame(width: diameter, height: diameter)
                .background(atmosphere.palette.raised.opacity(atmosphere.palette.isDark ? 1 : 0.9), in: .circle)
                .overlay(Circle().strokeBorder(atmosphere.palette.hairline, lineWidth: 0.5))
                .contentShape(.circle)
        }
        .buttonStyle(.plain)
        .buttonRepeatBehavior(.enabled)
        .accessibilityLabel(Text(label))
    }
}
