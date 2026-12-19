import BeanlineKit
import CoreHaptics
import SwiftUI

/// The cup: press and hold to pour (5 mg steps, haptics getting denser with the amount),
/// − / + for exact values. VoiceOver adjusts the amount by swiping up and down.
struct PourControl: View {
    @Binding var milligrams: Int
    var range: ClosedRange<Int> = 0...600
    var cupHeight: CGFloat = 188

    @Environment(\.atmosphere) private var atmosphere
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var pouring: Task<Void, Never>?
    @State private var haptics = PourHaptics()

    /// The cup is full at 300 mg (canvas); more still counts, the cup just stays full.
    private static let fullCup = 300.0

    var body: some View {
        VStack(spacing: 0) {
            cup
            Text("Press and hold the cup to pour")
                .font(.system(size: 13))
                .foregroundStyle(atmosphere.palette.ink2)
                .multilineTextAlignment(.center)
                .padding(.top, 2)
                .accessibilityHidden(true)
            HStack(spacing: 22) {
                StepButton(systemImage: "minus", label: "5 mg less") { step(-5) }
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(milligrams, format: .number.grouping(.never))
                        .serif(64, relativeTo: .largeTitle)
                        .kerning(-2)
                        .contentTransition(.numericText(value: Double(milligrams)))
                        .animation(reduceMotion ? nil : .snappy(duration: 0.15), value: milligrams)
                    Text(verbatim: "mg")
                        .serif(22, relativeTo: .title2)
                        .foregroundStyle(atmosphere.palette.ink2)
                }
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .frame(minWidth: 130)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text("\(milligrams) milligrams"))
                StepButton(systemImage: "plus", label: "5 mg more") { step(5) }
            }
            .padding(.top, 10)
        }
        .onDisappear(perform: stopPouring)
    }

    private var cup: some View {
        let fill = min(Double(milligrams), Self.fullCup) / Self.fullCup
        return Canvas { context, size in
            let rect = CGRect(origin: .zero, size: size)
            let scale = min(size.width / 200, size.height / 188)
            let level = (158 - fill * 124) * scale
            context.drawLayer { layer in
                layer.clip(to: CupBody().path(in: rect))
                let liquid = CGRect(x: 0, y: level, width: size.width, height: size.height)
                layer.fill(Path(liquid), with: .linearGradient(
                    Gradient(colors: [Color(hex: 0xB9784A), Color(hex: 0x5A3019)]),
                    startPoint: CGPoint(x: 0, y: level),
                    endPoint: CGPoint(x: 0, y: 158 * scale)
                ))
                layer.fill(Path(CGRect(x: 0, y: level, width: size.width, height: 5 * scale)), with: .color(Color(hex: 0xD9A777)))
            }
            context.stroke(
                CupOutline().path(in: rect),
                with: .color(atmosphere.palette.ink),
                style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round)
            )
        }
        .frame(width: cupHeight * 200 / 188, height: cupHeight)
        .contentShape(.rect)
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { _ in startPouring() }
                .onEnded { _ in stopPouring() }
        )
        .animation(reduceMotion ? nil : .linear(duration: 0.16), value: milligrams)
        .accessibilityElement()
        .accessibilityLabel(Text("Amount"))
        .accessibilityValue(Text("\(milligrams) milligrams"))
        .accessibilityHint(Text("Swipe up or down to change by 5 milligrams."))
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: step(5)
            case .decrement: step(-5)
            @unknown default: break
            }
        }
    }

    private func step(_ delta: Int) {
        let next = min(max(milligrams + delta, range.lowerBound), range.upperBound)
        guard next != milligrams else { return }
        milligrams = next
        Haptics.selection()
    }

    private func startPouring() {
        guard pouring == nil else { return }
        haptics.prepare()
        pouring = Task { @MainActor in
            while !Task.isCancelled, milligrams < range.upperBound {
                milligrams = min(milligrams + 5, range.upperBound)
                let fraction = min(Double(milligrams) / 400, 1)
                haptics.tick(fraction: fraction)
                // Ticks get denser as the cup fills: 110 ms at the start, 45 ms when full.
                let interval = 110 - 65 * fraction
                try? await Task.sleep(for: .milliseconds(Int(interval)))
            }
        }
    }

    private func stopPouring() {
        guard let task = pouring else { return }
        task.cancel()
        pouring = nil
        haptics.release()
    }
}

/// Core Haptics for pouring: one transient per 5 mg, stronger and crisper as the amount grows,
/// and a soft tick when the finger lifts.
@MainActor
final class PourHaptics {
    private var engine: CHHapticEngine?

    private var isEnabled: Bool { SettingsSnapshot.current().hapticsEnabled }

    func prepare() {
        guard isEnabled, CHHapticEngine.capabilitiesForHardware().supportsHaptics else { return }
        if engine == nil {
            engine = try? CHHapticEngine()
            engine?.isAutoShutdownEnabled = true
        }
        try? engine?.start()
    }

    func tick(fraction: Double) {
        play(intensity: 0.3 + 0.6 * fraction, sharpness: 0.15 + 0.5 * fraction)
    }

    func release() {
        play(intensity: 0.55, sharpness: 0.05)
    }

    private func play(intensity: Double, sharpness: Double) {
        guard isEnabled, let engine else { return }
        let event = CHHapticEvent(
            eventType: .hapticTransient,
            parameters: [
                CHHapticEventParameter(parameterID: .hapticIntensity, value: Float(intensity)),
                CHHapticEventParameter(parameterID: .hapticSharpness, value: Float(sharpness)),
            ],
            relativeTime: 0
        )
        do {
            let player = try engine.makePlayer(with: CHHapticPattern(events: [event], parameters: []))
            try player.start(atTime: CHHapticTimeImmediate)
        } catch {
            try? engine.start()
        }
    }
}
