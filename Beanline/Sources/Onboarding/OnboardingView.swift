import BeanlineKit
import CaffeineModel
import SwiftUI

/// Four steps, about 30 seconds (REDESIGN § 5.6, canvas: Onboarding).
struct OnboardingView: View {
    @Environment(AppModel.self) private var model
    @Environment(SettingsStore.self) private var settings
    @Environment(\.atmosphere) private var atmosphere
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var step = 0
    @State private var healthConnected = false
    @State private var notificationsConnected = false

    private static let stepCount = 4

    var body: some View {
        VStack(spacing: 0) {
            topBar
            Group {
                switch step {
                case 0: WelcomeStep()
                case 1: RhythmStep()
                case 2: LimitStep()
                default: PermissionsStep(healthConnected: $healthConnected, notificationsConnected: $notificationsConnected)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .transition(reduceMotion ? .opacity : .asymmetric(insertion: .move(edge: .trailing).combined(with: .opacity), removal: .move(edge: .leading).combined(with: .opacity)))
            .id(step)

            Button {
                if step < Self.stepCount - 1 {
                    withAnimation(.smooth) { step += 1 }
                } else {
                    settings.hasCompletedOnboarding = true
                    Task { await model.afterChange(startActivity: false) }
                }
            } label: {
                Text(step == 0 ? "Let’s go" : (step == Self.stepCount - 1 ? "Done" : "Continue"))
            }
            .buttonStyle(PrimaryCapsuleStyle())
            .padding(.horizontal, 24)
            .padding(.bottom, 16)
        }
        .interactiveDismissDisabled()
    }

    private var topBar: some View {
        HStack {
            Group {
                if step > 0 {
                    Button("Back") { withAnimation(.smooth) { step -= 1 } }
                        .sans(16, relativeTo: .body, weight: .medium)
                        .foregroundStyle(atmosphere.palette.ink2)
                        .frame(minHeight: 44)
                }
            }
            .frame(width: 90, alignment: .leading)
            Spacer()
            HStack(spacing: 6) {
                ForEach(0..<Self.stepCount, id: \.self) { index in
                    Capsule()
                        .fill(index <= step ? atmosphere.palette.ink : atmosphere.palette.ink.opacity(0.2))
                        .frame(width: index == step ? 22 : 6, height: 6)
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text("Step \(step + 1) of \(Self.stepCount)"))
            Spacer()
            Color.clear.frame(width: 90, height: 1)
        }
        .padding(.horizontal, 16)
        .padding(.top, 8)
        .animation(.smooth, value: step)
    }
}

// MARK: - 1 · Willkommen

private struct WelcomeStep: View {
    @Environment(\.atmosphere) private var atmosphere
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var drawn: CGFloat = 0

    private var example: CaffeineLineModel {
        let calendar = Calendar.current
        let day = calendar.startOfDay(for: .now)
        func at(_ hour: Double) -> Date { day.addingTimeInterval(hour * 3600) }
        return CaffeineLineModel(
            intakes: [Intake(date: at(7.5), milligrams: 120), Intake(date: at(10.25), milligrams: 80), Intake(date: at(13), milligrams: 80)],
            window: LineWindow.interval(forCalendarDay: day, calendar: calendar),
            now: nil,
            settings: SettingsSnapshot(halfLifeHours: 4),
            fixedYMax: 190
        )
    }

    var body: some View {
        VStack(spacing: 0) {
            Image("BeanlineIcon")
                .resizable()
                .frame(width: 112, height: 112)
                .clipShape(.rect(cornerRadius: 26, style: .continuous))
                .shadow(color: .black.opacity(0.12), radius: 16, y: 8)
                .accessibilityLabel(Text("Beanline app icon"))
                .padding(.top, 40)
            Text(verbatim: "Beanline")
                .serif(46, relativeTo: .largeTitle)
                .kerning(-0.9)
                .padding(.top, 28)
                .accessibilityAddTraits(.isHeader)
            Text("See how caffeine runs through your day – and when you can sleep.")
                .serif(22, relativeTo: .title2)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 24)
                .padding(.top, 10)
            Spacer(minLength: 24)
            GeometryReader { proxy in
                let rect = CGRect(origin: .zero, size: proxy.size)
                let model = example
                ZStack(alignment: .topLeading) {
                    Path(model.sleepZoneRect(in: rect, insets: .mini)).fill(atmosphere.palette.sleepFill)
                    CaffeineLineShape(model: model, segment: .all, insets: .mini)
                        .trim(from: 0, to: drawn)
                        .stroke(atmosphere.palette.line, style: StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
                }
            }
            .frame(height: 150)
            .accessibilityHidden(true)
            Spacer(minLength: 24)
        }
        .onAppear {
            if reduceMotion {
                drawn = 1
            } else {
                withAnimation(.timingCurve(0.45, 0, 0.2, 1, duration: 2.4).delay(0.3)) { drawn = 1 }
            }
        }
    }
}

// MARK: - 2 · Dein Rhythmus

private struct RhythmStep: View {
    @Environment(SettingsStore.self) private var settings
    @Environment(\.atmosphere) private var atmosphere

    private static let bedtimes = [Bedtime(hour: 22, minute: 0), Bedtime(hour: 22, minute: 30), Bedtime(hour: 23, minute: 0), Bedtime(hour: 23, minute: 30), Bedtime(hour: 0, minute: 0)]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                Text("Your rhythm")
                    .serif(32, relativeTo: .largeTitle)
                    .accessibilityAddTraits(.isHeader)
                Text("When do you usually go to sleep?")
                    .sans(15, relativeTo: .subheadline, weight: .semibold)
                    .foregroundStyle(atmosphere.palette.ink2)
                    .padding(.top, 18)
                HStack(spacing: 6) {
                    ForEach(Self.bedtimes, id: \.self) { bedtime in
                        Button {
                            settings.bedtime = bedtime
                            Haptics.selection()
                        } label: {
                            Text(label(bedtime))
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(ChipStyle(isSelected: settings.bedtime == bedtime, height: 40, horizontalPadding: 4))
                        .accessibilityAddTraits(settings.bedtime == bedtime ? [.isSelected] : [])
                    }
                }
                .padding(.top, 10)

                Text("How fast does your body break caffeine down?")
                    .sans(15, relativeTo: .subheadline, weight: .semibold)
                    .foregroundStyle(atmosphere.palette.ink2)
                    .padding(.top, 22)
                VStack(spacing: 8) {
                    speed(.fast, title: "Fast", detail: "Coffee wears off quickly for me · half-life 3 h")
                    speed(.normal, title: "Normal", detail: "I don’t really know · 5 h")
                    speed(.slow, title: "Slow", detail: "In the evening it lasts a long time · 7 h")
                }
                .padding(.top, 10)

                let preview = Preview(bedtime: settings.bedtime, metabolism: settings.metabolism)
                Text(preview.sentence)
                    .serif(20, relativeTo: .title3)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 22)
                    .contentTransition(.opacity)
                    .animation(.smooth, value: preview.sentence)
                preview.chart(palette: atmosphere.palette)
                    .frame(height: 84)
                    .padding(.top, 10)
                    .accessibilityLabel(Text("Example day with coffee at 8 and 12"))
            }
            .padding(.horizontal, 24)
            .padding(.top, 18)
        }
        .scrollBounceBehavior(.basedOnSize)
    }

    private func label(_ bedtime: Bedtime) -> String {
        let date = Calendar.current.date(bySettingHour: bedtime.hour, minute: bedtime.minute, second: 0, of: .now) ?? .now
        return Copy.time(date)
    }

    private func speed(_ metabolism: Metabolism, title: LocalizedStringKey, detail: LocalizedStringKey) -> some View {
        let isSelected = settings.metabolism == metabolism
        let palette = atmosphere.palette
        return Button {
            settings.metabolism = metabolism
            Haptics.selection()
        } label: {
            HStack(spacing: 12) {
                Circle()
                    .strokeBorder(palette.ink, lineWidth: 1.5)
                    .overlay(Circle().fill(isSelected ? palette.ink : .clear).padding(5))
                    .frame(width: 20, height: 20)
                VStack(alignment: .leading, spacing: 1) {
                    Text(title).sans(16, relativeTo: .body, weight: .semibold)
                    Text(detail).sans(13, relativeTo: .footnote).foregroundStyle(palette.ink2)
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .frame(minHeight: 58)
            .background(palette.raised.opacity(isSelected ? 0.75 : 0.35), in: .rect(cornerRadius: 18))
            .overlay(RoundedRectangle(cornerRadius: 18).strokeBorder(isSelected ? palette.ink : palette.hairline, lineWidth: isSelected ? 1 : 0.5))
            .contentShape(.rect(cornerRadius: 18))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
    }

    /// The example day: coffee at 8 and 12, the chosen half-life and bedtime.
    struct Preview {
        let bedtime: Bedtime
        let metabolism: Metabolism

        private var day: Date { Calendar.current.startOfDay(for: .now) }
        private var intakes: [Intake] {
            [Intake(date: day.addingTimeInterval(8 * 3600), milligrams: 120), Intake(date: day.addingTimeInterval(12 * 3600), milligrams: 80)]
        }
        private var snapshot: SettingsSnapshot { SettingsSnapshot(halfLifeHours: metabolism.halfLifeHours, bedtime: bedtime) }
        private var bed: Date { bedtime.date(endingDayContaining: day.addingTimeInterval(12 * 3600), calendar: .current) }

        var sentence: String {
            let forecast = snapshot.forecast
            let noon = day.addingTimeInterval(12 * 3600)
            if let deadline = forecast.latestIntake(intakes: intakes, now: noon, bedtime: bed) {
                return String(localized: "With this rhythm, one more espresso works until \(Copy.time(deadline.roundedDown(toMultipleOf: 300))).")
            }
            if snapshot.curve.level(at: bed, intakes: intakes) >= Double(snapshot.sleepThresholdMg) {
                return String(localized: "With slow breakdown, even the lunchtime coffee lasts into the night.")
            }
            return String(localized: "After the lunchtime coffee, you’re done with caffeine for the day.")
        }

        func chart(palette: BeanlinePalette) -> some View {
            let model = CaffeineLineModel(intakes: intakes, window: LineWindow.interval(forCalendarDay: day), now: nil, settings: snapshot, fixedYMax: 170)
            let bed = self.bed
            return GeometryReader { proxy in
                let rect = CGRect(origin: .zero, size: proxy.size)
                ZStack(alignment: .topLeading) {
                    Path(roundedRect: model.sleepZoneRect(in: rect, insets: .mini), cornerRadius: 4).fill(palette.sleepFill)
                    Path { path in
                        let x = model.x(bed, in: rect)
                        path.move(to: CGPoint(x: x, y: 6))
                        path.addLine(to: CGPoint(x: x, y: rect.height))
                    }
                    .stroke(palette.sleepInk, style: StrokeStyle(lineWidth: 1, dash: [2, 3]))
                    CaffeineLineShape(model: model, segment: .all, insets: .mini)
                        .stroke(palette.line, style: StrokeStyle(lineWidth: 2.2, lineCap: .round, lineJoin: .round))
                        .animation(.smooth, value: model)
                }
            }
        }
    }
}

// MARK: - 3 · Dein Tageslimit

private struct LimitStep: View {
    @Environment(SettingsStore.self) private var settings
    @Environment(\.atmosphere) private var atmosphere

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                Text("Your daily limit")
                    .serif(32, relativeTo: .largeTitle)
                    .accessibilityAddTraits(.isHeader)
                HStack {
                    StepButton(systemImage: "minus", label: "25 mg less", diameter: 52) { change(-25) }
                    Spacer()
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text(settings.dailyLimitMg, format: .number.grouping(.never))
                            .serif(96, relativeTo: .largeTitle)
                            .kerning(-3)
                            .contentTransition(.numericText(value: Double(settings.dailyLimitMg)))
                            .animation(.snappy, value: settings.dailyLimitMg)
                        Text(verbatim: "mg")
                            .serif(24, relativeTo: .title2)
                            .foregroundStyle(atmosphere.palette.ink2)
                    }
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(Text("Daily limit: \(settings.dailyLimitMg) milligrams"))
                    Spacer()
                    StepButton(systemImage: "plus", label: "25 mg more", diameter: 52) { change(25) }
                }
                .padding(.top, 56)
                HStack(spacing: 8) {
                    ForEach([200, 300, 400], id: \.self) { value in
                        Button {
                            settings.dailyLimitMg = value
                            Haptics.selection()
                        } label: {
                            Text(verbatim: "\(value) mg")
                        }
                        .buttonStyle(ChipStyle(isSelected: settings.dailyLimitMg == value))
                        .accessibilityAddTraits(settings.dailyLimitMg == value ? [.isSelected] : [])
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(.top, 28)
                Text("Up to 400 mg a day are considered safe for healthy adults, up to 200 mg during pregnancy.")
                    .serif(20, relativeTo: .title3)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 40)
                Text("Beanline doesn’t forbid you anything. It shows you where you stand and tells you when you’re over.")
                    .sans(15, relativeTo: .subheadline)
                    .foregroundStyle(atmosphere.palette.ink2)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 12)
            }
            .padding(.horizontal, 24)
            .padding(.top, 18)
        }
        .scrollBounceBehavior(.basedOnSize)
    }

    private func change(_ delta: Int) {
        let range = SettingsSnapshot.dailyLimitRange
        settings.dailyLimitMg = min(max(settings.dailyLimitMg + delta, range.lowerBound), range.upperBound)
        Haptics.selection()
    }
}

// MARK: - 4 · Fast fertig

private struct PermissionsStep: View {
    @Binding var healthConnected: Bool
    @Binding var notificationsConnected: Bool
    @Environment(SettingsStore.self) private var settings
    @Environment(\.atmosphere) private var atmosphere

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                Text("Almost done")
                    .serif(32, relativeTo: .largeTitle)
                    .accessibilityAddTraits(.isHeader)
                Text("Both are optional and can be changed later.")
                    .serif(20, relativeTo: .title3)
                    .padding(.top, 8)
                VStack(spacing: 0) {
                    if HealthBridge.isAvailable {
                        row(
                            icon: "heart",
                            title: "Apple Health",
                            text: "Saves your caffeine and reads how long you slept. The data stays on your device.",
                            isConnected: healthConnected
                        ) {
                            try? await HealthBridge.shared.requestAuthorization(writeCaffeine: true, readSleep: true)
                            settings.healthWriteCaffeine = true
                            settings.healthReadSleep = true
                            healthConnected = true
                        }
                    }
                    row(
                        icon: "bell",
                        title: "Notifications",
                        text: "A note shortly before your coffee deadline and, in the morning, the question about your night. Nothing else.",
                        isConnected: notificationsConnected
                    ) {
                        let granted = await ReminderScheduler.requestAuthorization()
                        settings.deadlineReminderEnabled = granted
                        settings.sleepCheckReminderEnabled = granted
                        notificationsConnected = granted
                    }
                }
                .padding(.top, 28)
                Text("Beanline is not a medical device and doesn’t replace medical advice. All data stays on your device.")
                    .sans(12, relativeTo: .caption)
                    .foregroundStyle(atmosphere.palette.ink2)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 16)
            }
            .padding(.horizontal, 24)
            .padding(.top, 18)
        }
        .scrollBounceBehavior(.basedOnSize)
    }

    private func row(icon: String, title: LocalizedStringKey, text: LocalizedStringKey, isConnected: Bool, connect: @escaping () async -> Void) -> some View {
        let palette = atmosphere.palette
        return HStack(alignment: .top, spacing: 14) {
            Image(systemName: icon)
                .font(.system(size: 20))
                .frame(width: 44, height: 44)
                .background(palette.raised.opacity(0.6), in: .circle)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text(title).sans(17, relativeTo: .headline, weight: .semibold)
                Text(text)
                    .sans(14, relativeTo: .subheadline)
                    .foregroundStyle(palette.ink2)
                    .fixedSize(horizontal: false, vertical: true)
                Button {
                    Task { await connect() }
                } label: {
                    Text(isConnected ? "Connected" : "Connect")
                        .sans(14, relativeTo: .subheadline, weight: .semibold)
                        .padding(.horizontal, 16)
                        .frame(minHeight: 36)
                        .foregroundStyle(isConnected ? palette.ink : palette.onPrimary)
                        .background(isConnected ? Color.clear : palette.primary, in: .capsule)
                        .overlay(Capsule().strokeBorder(isConnected ? palette.ink.opacity(0.3) : .clear, lineWidth: 1))
                        .contentShape(.capsule)
                }
                .buttonStyle(.plain)
                .disabled(isConnected)
                .padding(.top, 8)
            }
        }
        .padding(.vertical, 18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay(alignment: .top) { Rectangle().fill(palette.hairline).frame(height: 0.5) }
    }
}
