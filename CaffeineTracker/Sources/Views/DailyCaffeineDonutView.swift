import SwiftUI
import SwiftData

struct DailyCaffeineDonutView: View {
    let todayEntries: [ConsumptionEntry]
    let dailyLimit: Int

    private let donutLineWidth: CGFloat = 16
    private let donutAnimationDuration: Double = 0.35

    @State private var actualRedTrimValue: CGFloat = 0.0
    @State private var redCircleDelayCompleted: Bool = false // Tracks if initial delay for red circle passed

    private var totalCaffeineToday: Int {
        todayEntries.reduce(0) { $0 + $1.caffeineMg }
    }

    private var percentageConsumed: Double {
        if dailyLimit == 0 {
            return totalCaffeineToday > 0 ? 1.0 : 0.0
        }
        return Double(totalCaffeineToday) / Double(dailyLimit)
    }

    private var isOverLimitStateBasedOnInput: Bool { // More direct name for clarity in onChange
        percentageConsumed > 1.0 && dailyLimit > 0
    }

    private var overLimitAmount: Int {
        max(0, totalCaffeineToday - dailyLimit)
    }

    var body: some View {
        VStack(spacing: 8) {
            ZStack {
                Circle()
                    .stroke(style: StrokeStyle(lineWidth: donutLineWidth, lineCap: .butt))
                    .foregroundColor(Color.gray.opacity(0.2))

                // Green Circle
                if dailyLimit > 0 {
                    Circle()
                        .trim(from: min(percentageConsumed, 1.0), to: 1.0)
                        .stroke(style: StrokeStyle(lineWidth: donutLineWidth, lineCap: .round, lineJoin: .round))
                        .foregroundColor(.green)
                        .rotationEffect(Angle(degrees: 270.0))
                        .animation(.linear(duration: donutAnimationDuration), value: percentageConsumed)
                }

                // Red Circle - Always in hierarchy, trim controls visibility/animation
                Circle()
                    .trim(from: 0.0, to: actualRedTrimValue)
                    .stroke(style: StrokeStyle(lineWidth: donutLineWidth, lineCap: .round, lineJoin: .round))
                    .foregroundColor(.red)
                    .rotationEffect(Angle(degrees: 270.0))
                
                VStack(spacing: 2) {
                    Text("\(totalCaffeineToday) mg")
                        .font(.title2)
                        .fontWeight(.bold)
                        .foregroundColor(isOverLimitStateBasedOnInput ? .red : .primary) // Use direct state for color
                    
                    if dailyLimit > 0 {
                        Text(String.localizedStringWithFormat(NSLocalizedString("donut.of_limit", comment: ""), "\(dailyLimit)"))
                            .font(.caption)
                            .foregroundColor(.secondary)
                    } else {
                        Text("donut.consumed")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }

                    if isOverLimitStateBasedOnInput && dailyLimit > 0 {
                        Text(String.localizedStringWithFormat(NSLocalizedString("donut.over_limit", comment: ""), "\(overLimitAmount)"))
                            .font(.caption2)
                            .foregroundColor(.red)
                            .padding(.top, 1)
                    }
                }
                .minimumScaleFactor(0.8)
                .padding(.horizontal, donutLineWidth / 2 + 4)
                .multilineTextAlignment(.center)
                .drawingGroup()

            }
            .frame(width: 120, height: 120)
            .padding(.bottom, 5)
            .onChange(of: percentageConsumed) { oldValue, newValue in
                let currentlyEffectivelyOverLimit = newValue > 1.0 && dailyLimit > 0
                let targetRedTrim = currentlyEffectivelyOverLimit ? min(1.0, newValue - 1.0) : 0.0

                if currentlyEffectivelyOverLimit {
                    if !redCircleDelayCompleted { // First time crossing into over-limit
                        // Wait for green circle to finish its animation
                        DispatchQueue.main.asyncAfter(deadline: .now() + donutAnimationDuration) {
                            // Re-check the *current* state, not the captured newPercentageValue,
                            // as user might have undone the action during the delay.
                            if self.percentageConsumed > 1.0 && self.dailyLimit > 0 {
                                self.actualRedTrimValue = 0.0 // Set to 0 WITHOUT animation first
                                self.redCircleDelayCompleted = true
                                
                                // Animate from 0 to target in the next UI cycle
                                DispatchQueue.main.async {
                                    withAnimation(.linear(duration: self.donutAnimationDuration)) {
                                        self.actualRedTrimValue = min(1.0, self.percentageConsumed - 1.0)
                                    }
                                }
                            } else {
                                // No longer over limit after delay, ensure flag is reset.
                                // The main 'else' branch below will handle animating trim to 0.
                                self.redCircleDelayCompleted = false
                            }
                        }
                    } else { // Already over limit and redCircleDelayCompleted, just update red trim
                        withAnimation(.linear(duration: donutAnimationDuration)) {
                            self.actualRedTrimValue = targetRedTrim
                        }
                    }
                } else { // Not over limit (or limit is 0)
                    // Animate red circle to empty if it's not already, and reset flag
                    if self.actualRedTrimValue != 0.0 {
                        withAnimation(.linear(duration: donutAnimationDuration)) {
                            self.actualRedTrimValue = 0.0
                        }
                    }
                    self.redCircleDelayCompleted = false
                }
            }

            if !todayEntries.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    Text("donut.consumed_today")
                        .font(.headline)
                        .padding(.bottom, 4)
                        .padding(.horizontal)

                    ScrollView {
                        VStack(alignment: .leading, spacing: 8) {
                            ForEach(todayEntries.sorted(by: { $0.timestamp > $1.timestamp })) { entry in
                                HStack {
                                    Image(systemName: entry.iconName)
                                        .foregroundColor(.secondary)
                                    Text("\(entry.drinkName) (\(entry.caffeineMg) mg)")
                                        .font(.footnote)
                                    Spacer()
                                    Text(entry.timestamp, style: .time)
                                        .font(.caption2)
                                        .foregroundColor(.secondary)
                                }
                                .padding(.vertical, 2)
                                Divider()
                            }
                        }
                    }
                    .animation(.default, value: todayEntries)
                    .padding(.horizontal)
                    .frame(maxHeight: 100)
                }
            }
        }
    }
}

