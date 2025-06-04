import SwiftUI

struct DailyCaffeineDonutView: View {
    let todayEntries: [ConsumptionEntry]
    let dailyLimit: Int

    private var totalCaffeineToday: Int {
        todayEntries.reduce(0) { $0 + $1.caffeineMg }
    }

    private var percentageConsumed: Double {
        if dailyLimit == 0 {
            // Avoid division by zero; treat as 100% consumed or a special state
            return totalCaffeineToday > 0 ? 1.0 : 0.0
        }
        return Double(totalCaffeineToday) / Double(dailyLimit)
    }

    private var isOverLimit: Bool {
        totalCaffeineToday > dailyLimit && dailyLimit > 0 // Also check dailyLimit > 0 to prevent overLimit state if limit is 0
    }

    private var remainingCaffeine: Int {
        max(0, dailyLimit - totalCaffeineToday)
    }

    private var overLimitAmount: Int {
        max(0, totalCaffeineToday - dailyLimit)
    }

    private let donutLineWidth: CGFloat = 16 // Adjusted line width

    var body: some View {
        VStack(spacing: 8) { // Reduced spacing
            ZStack {
                // Layer 1: Background track (light gray)
                Circle()
                    .stroke(style: StrokeStyle(lineWidth: donutLineWidth, lineCap: .butt))
                    .foregroundColor(Color.gray.opacity(0.2))

                // Layer 2: Remaining Caffeine (Green) - Empties out
                // Shows the portion of the limit *not yet consumed*.
                // Visible only if the limit is not fully consumed.
                if percentageConsumed < 1.0 && dailyLimit > 0 {
                    Circle()
                        .trim(from: percentageConsumed, to: 1.0) // Empties from the start
                        .stroke(style: StrokeStyle(lineWidth: donutLineWidth, lineCap: .round, lineJoin: .round))
                        .foregroundColor(.green)
                        .rotationEffect(Angle(degrees: 270.0))
                        .animation(.linear, value: percentageConsumed)
                }

                // Layer 3: Over-limit Caffeine (Red) - Fills up for the exceeded portion
                if isOverLimit {
                    Circle()
                        // Shows the portion *exceeding* the 100% limit.
                        .trim(from: 0.0, to: min(1.0, percentageConsumed - 1.0)) // Cap at 1 full circle for display
                        .stroke(style: StrokeStyle(lineWidth: donutLineWidth, lineCap: .round, lineJoin: .round))
                        .foregroundColor(.red)
                        .rotationEffect(Angle(degrees: 270.0))
                        .animation(.linear, value: percentageConsumed)
                    
                    // Inner red contour for over-limit state
                    Circle()
                        .stroke(style: StrokeStyle(lineWidth: 2)) // Thinner inner contour
                        .foregroundColor(Color.red.opacity(0.7))
                        .padding(donutLineWidth / 2 - 1) // Adjust padding based on new line width
                }
                
                VStack(spacing: 2) {
                    Text("\(totalCaffeineToday) mg")
                        .font(.title2) // Slightly smaller than .title
                        .fontWeight(.bold)
                        .foregroundColor(isOverLimit ? .red : .primary)
                    
                    if dailyLimit > 0 {
                        Text("von \(dailyLimit) mg")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    } else {
                        Text("konsumiert") // Simpler text when no limit
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }

                    if isOverLimit && dailyLimit > 0 {
                        Text("(+\(overLimitAmount) mg drüber)")
                            .font(.caption2)
                            .foregroundColor(.red)
                            .padding(.top, 1)
                    }
                }
                .minimumScaleFactor(0.8) // Allow text to shrink slightly if needed

            }
            .frame(width: 120, height: 120) // Reduced frame size
            .padding(.bottom, 5) // Reduced padding

            if !todayEntries.isEmpty {
                ScrollView {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Konsumiert heute:")
                            .font(.headline)
                            .padding(.bottom, 4)

                        ForEach(todayEntries.sorted(by: { $0.timestamp > $1.timestamp })) { entry in
                            HStack {
                                Image(systemName: entry.iconName)
                                    .foregroundColor(.secondary)
                                Text("\(entry.drinkName) (\(entry.caffeineMg) mg)")
                                    .font(.footnote) // Smaller font for list items
                                Spacer()
                                Text(entry.timestamp, style: .time)
                                    .font(.caption2) // Smaller font for time
                                    .foregroundColor(.secondary)
                            }
                            .padding(.vertical, 2) // Reduced vertical padding
                            Divider()
                        }
                    }
                    .padding(.horizontal)
                }
                .frame(maxHeight: 100) // Reduced max height for the scrollable list
            }
        }
    }
}

