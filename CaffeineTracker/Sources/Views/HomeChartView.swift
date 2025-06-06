import SwiftUI
import Charts
import SwiftData // Added for ConsumptionEntry if it's a @Model

// MARK: - Data Structures for Chart

/// Represents a data point to be displayed on the chart.
public struct ChartDisplayPoint: Identifiable {
    public var id = UUID()
    public let time: Date
    public let value: Double

    public init(id: UUID = UUID(), time: Date, value: Double) {
        self.id = id
        self.time = time
        self.value = value
    }
}

// MARK: - ToggleButton View

public struct ToggleButton: View {
    let title: String
    @Binding var isOn: Bool
    let onColor: Color
    let offColor: Color

    public init(title: String, isOn: Binding<Bool>, onColor: Color, offColor: Color) {
        self.title = title
        self._isOn = isOn
        self.onColor = onColor
        self.offColor = offColor
    }

    public var body: some View {
        Button(action: {
            withAnimation {
                isOn.toggle()
            }
        }) {
            Text(title)
                .font(.caption)
                .fontWeight(.medium)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(isOn ? onColor : offColor)
                .foregroundColor(.primary)
                .cornerRadius(16)
        }
    }
}

// MARK: - HomeChartView

public struct HomeChartView: View {
    let consumptionEvents: [ConsumptionEntry] // All entries for prognosis
    let dailyLimit: Double
    let displayDate: Date // The day this chart represents (00:00 to 23:59)
    
    @State private var showAccumulatedGraph: Bool = true
    @State private var showPrognosisGraph: Bool = true
    
    private let caffeineHalfLifeSeconds: Double = 4.0 * 3600.0

    private var calendar: Calendar { Calendar.current }
    private var xAxisStart: Date { calendar.startOfDay(for: displayDate) }
    private var xAxisEnd: Date { calendar.date(byAdding: .day, value: 1, to: xAxisStart)!.addingTimeInterval(-1) } // 23:59:59

    public init(consumptionEvents: [ConsumptionEntry], dailyLimit: Double, displayDate: Date) {
        self.consumptionEvents = consumptionEvents
        self.dailyLimit = dailyLimit
        self.displayDate = displayDate
    }

    // MARK: - Computed Data Series for Graphs

    private var yAxisMax: Double {
        var maxVal = dailyLimit > 0 ? dailyLimit : 100.0
        if showAccumulatedGraph {
            let maxAccumulated = accumulatedSeries.max(by: { $0.value < $1.value })?.value ?? 0
            maxVal = max(maxVal, maxAccumulated)
        }
        if showPrognosisGraph {
            let maxPrognosis = prognosisSeries.max(by: { $0.value < $1.value })?.value ?? 0
            maxVal = max(maxVal, maxPrognosis)
        }
        maxVal = max(maxVal, dailyLimit)
        if maxVal == 0 { maxVal = 100.0 }
        return maxVal * 1.15
    }

    private var accumulatedSeries: [ChartDisplayPoint] {
        var series: [ChartDisplayPoint] = []
        series.append(ChartDisplayPoint(time: xAxisStart, value: 0)) // Start at 00:00 with 0 caffeine

        let eventsOnDisplayDate = consumptionEvents
//            .filter { calendar.isDate($0.timestamp, inSameDayAs: displayDate) }
            .sorted { $0.timestamp < $1.timestamp }

        var cumulativeAmount = 0.0
        for event in eventsOnDisplayDate {
            // Point before the jump, if not the first point of the day for this series
            if event.timestamp > xAxisStart && (series.last?.time ?? xAxisStart) < event.timestamp {
                 series.append(ChartDisplayPoint(time: event.timestamp.addingTimeInterval(-1), value: cumulativeAmount))
            }
            cumulativeAmount += Double(event.caffeineMg)
            series.append(ChartDisplayPoint(time: event.timestamp, value: cumulativeAmount))
        }
        
        // Ensure the line extends to the end of the day
        if let lastDataPoint = series.last, lastDataPoint.time < xAxisEnd {
            series.append(ChartDisplayPoint(time: xAxisEnd, value: lastDataPoint.value))
        } else if series.isEmpty || series.last?.time != xAxisEnd { // If no events, ensure 0 line to end or if series was empty
             series.append(ChartDisplayPoint(time: xAxisEnd, value: 0))
        }
        return series.filter { $0.time >= xAxisStart && $0.time <= xAxisEnd } // Final safety filter
    }

    private var prognosisSeries: [ChartDisplayPoint] {
        var series: [ChartDisplayPoint] = []
        let timeStep: TimeInterval = 15 * 60 // 15 minutes
        var currentTime = xAxisStart

        let relevantEvents = consumptionEvents.filter { $0.timestamp <= xAxisEnd } // Events up to end of display day

        while currentTime <= xAxisEnd {
            var currentCaffeineLevel = 0.0
            for event in relevantEvents {
                if event.timestamp <= currentTime {
                    let timeElapsedSeconds = currentTime.timeIntervalSince(event.timestamp)
                    if timeElapsedSeconds >= 0 {
                        currentCaffeineLevel += Double(event.caffeineMg) * pow(0.5, timeElapsedSeconds / caffeineHalfLifeSeconds)
                    }
                }
            }
            series.append(ChartDisplayPoint(time: currentTime, value: min(currentCaffeineLevel, yAxisMax / 1.15 * 1.1))) // Cap prognosis display slightly above data max to avoid extreme spikes if half-life is short
            currentTime.addTimeInterval(timeStep)
            if currentTime > xAxisEnd && series.last?.time != xAxisEnd { // Ensure last point is exactly at xAxisEnd
                currentTime = xAxisEnd // Recalculate for exact end time
                // Recalculate caffeine level for xAxisEnd
                currentCaffeineLevel = 0.0
                for event in relevantEvents {
                    if event.timestamp <= xAxisEnd {
                        let timeElapsedSeconds = xAxisEnd.timeIntervalSince(event.timestamp)
                        if timeElapsedSeconds >= 0 {
                            currentCaffeineLevel += Double(event.caffeineMg) * pow(0.5, timeElapsedSeconds / caffeineHalfLifeSeconds)
                        }
                    }
                }
                series.append(ChartDisplayPoint(time: xAxisEnd, value: min(currentCaffeineLevel, yAxisMax / 1.15 * 1.1)))
            }
        }
        return series
    }
    
    /// Sample data for previewing and testing
    public static func sampleConsumptions() -> [ConsumptionEntry] {
        let now = Date()
        let calendar = Calendar.current
        let fiveHoursAgo = calendar.date(byAdding: .hour, value: -5, to: now)!
        let twoHoursAgo = calendar.date(byAdding: .hour, value: -2, to: now)!
        let yesterday = calendar.date(byAdding: .day, value: -1, to: now)!
        let dummyDailyLimit = 400
        return [
            ConsumptionEntry(drinkName: "Yesterday Coffee", caffeineMg: 150, iconName: "cup.and.saucer.fill", timestamp: calendar.date(byAdding: .hour, value: -10, to: yesterday)!, dailyLimitAtConsumptionMg: dummyDailyLimit),
            ConsumptionEntry(drinkName: "Coffee Sample 1", caffeineMg: 100, iconName: "cup.and.saucer.fill", timestamp: fiveHoursAgo, dailyLimitAtConsumptionMg: dummyDailyLimit),
            ConsumptionEntry(drinkName: "Tea Sample", caffeineMg: 80, iconName: "mug.fill", timestamp: twoHoursAgo, dailyLimitAtConsumptionMg: dummyDailyLimit)
        ]
    }

    // MARK: - Body
    
    public var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 12) {
                ToggleButton(
                    title: "chart.toggle.accumulated",
                    isOn: $showAccumulatedGraph,
                    onColor: Color.green.opacity(0.3),
                    offColor: Color.gray.opacity(0.15)
                )
                
                ToggleButton(
                    title: "chart.toggle.prognosis",
                    isOn: $showPrognosisGraph,
                    onColor: Color.blue.opacity(0.3),
                    offColor: Color.gray.opacity(0.15)
                )
                Spacer()
            }
            .padding(.horizontal)
            
            Chart {
                // Graph #3: Prognosis (Blue Area + Line)
                if showPrognosisGraph {
                    ForEach(prognosisSeries) { point in
                        AreaMark(
                            x: .value("chart.axis.time", point.time),
                            y: .value("chart.axis.prognosis", point.value)
                        )
                        .foregroundStyle(
                            LinearGradient(
                                gradient: Gradient(stops: [
                                    .init(color: Color.blue.opacity(0.5), location: 0.0), // Darker at the line
                                    .init(color: Color.blue.opacity(0.05), location: 1.0)  // Fading to transparent
                                ]),
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .interpolationMethod(.catmullRom) // Smooth curve for area
                    }
                    ForEach(prognosisSeries) { point in
                        LineMark(
                            x: .value("chart.axis.time", point.time),
                            y: .value("chart.axis.prognosis", point.value)
                        )
                        .foregroundStyle(Color.blue.opacity(0.8))
                        .lineStyle(StrokeStyle(lineWidth: 2.5))
                        .interpolationMethod(.catmullRom)
                    }
                }
                
                // Graph #2: Accumulated Consumption (Line with vertical gradient)
                if showAccumulatedGraph {
                    ForEach(accumulatedSeries) { point in
                        LineMark(
                            x: .value("chart.axis.time", point.time),
                            y: .value("chart.axis.consumption", point.value)
                        )
                        .foregroundStyle(
                            LinearGradient(
                                gradient: Gradient(stops: [
                                    .init(color: .green, location: 0.0),          // Up to 0% of limit
                                    .init(color: .yellow, location: 0.5),         // At 50% of limit
                                    .init(color: .orange, location: 0.75),        // At 75% of limit
                                    .init(color: .red, location: 1.0)             // At 100% of limit (or above)
                                ]),
                                startPoint: .bottom, // Corresponds to 0 on Y axis
                                endPoint: .top       // Corresponds to `dailyLimit` on Y axis
                            )
                        )
                        .lineStyle(StrokeStyle(lineWidth: 3))
                        .interpolationMethod(.stepEnd) // Step function for consumption
                    }
                }
                
                // Graph #1: Daily Limit (Dashed Red Line)
                RuleMark(y: .value("chart.axis.daily_limit", dailyLimit))
                    .lineStyle(StrokeStyle(lineWidth: 2, dash: [6, 3]))
                    .foregroundStyle(Color.red.opacity(0.8))
                    .annotation(position: .topLeading, alignment: .leading) {
                         Text(String.localizedStringWithFormat(NSLocalizedString("chart.limit_annotation", comment: ""), "\(Int(dailyLimit))"))
                            .font(.caption2)
                            .padding(EdgeInsets(top: 2, leading: 4, bottom: 2, trailing: 4))
                            .background(Color.red.opacity(0.1))
                            .cornerRadius(4)
                            .foregroundStyle(Color.red)
                    }
                
                // Graph #0: Current Time Indicator
                if calendar.isDateInToday(displayDate) {
                    RuleMark(y: .value("chart.axis.daily_limit", dailyLimit))
                        .lineStyle(StrokeStyle(lineWidth: 2, dash: [6, 3]))
                        .foregroundStyle(.red.opacity(0.8))
                        .annotation(position: .topLeading, alignment: .leading) {
                            Text(String.localizedStringWithFormat(NSLocalizedString("chart.current_time_indicator", comment: ""), "\(displayDate.formatted(date: .omitted, time: .shortened))"))
                                .font(.caption)
                                .foregroundColor(.secondary)
                                .padding(.leading, 4)
                                .padding(.bottom, -2)
                        }
                }
            }
            .chartYScale(domain: 0...yAxisMax)
            .chartXScale(domain: xAxisStart...xAxisEnd) // Fixed 24-hour X-axis
            .chartXAxis {
                AxisMarks(values: .stride(by: .hour, count: 6)) { value in // Ticks every 6 hours
                    AxisTick()
                    AxisGridLine()
                    if let date = value.as(Date.self) {
                        AxisValueLabel(format: .dateTime.hour(.defaultDigits(amPM: .omitted)).locale(Locale(identifier: "de_DE")), centered: calendar.component(.hour, from: date) == 0 ? false : true) // Center if not midnight
                    }
                }
            }
            .chartYAxis {
                // Y-Achse mit Labels (0, limit/2, limit, and potentially dynamic max)
                var yValues = [0.0, dailyLimit / 2.0, dailyLimit].filter { $0 >= 0 }.uniqueValues.sorted()
                // Add dynamic max if it's significantly different from dailyLimit, and not too close to existing labels
                if yAxisMax > dailyLimit * 1.25 && !yValues.contains(where: { abs($0 - yAxisMax / 1.15) < dailyLimit * 0.1 }) {
//                    let yMaxAxis = yAxisMax / 1.15
//                    yValues.append(yMaxAxis) // Add the actual max data point before padding
//                    yValues = yValues.uniqueValues.sorted()
                }

                AxisMarks(position: .leading, values: yValues) { value in
                    AxisGridLine()
                    AxisValueLabel {
                        if let val = value.as(Double.self) {
                            Text(String(format: "%.0f mg", val))
                                .font(.caption2)
                        }
                    }
                }
            }
            .frame(height: 280)
        }
    }
}

extension Array where Element: Hashable {
    var uniqueValues: [Element] {
        Array(Set(self))
    }
}


// MARK: - Preview
struct HomeChartView_Previews: PreviewProvider {
    static var previews: some View {
        // Create a dummy model container for the preview if needed, or ensure ConsumptionEntry can be init'd.
        // For simplicity, we rely on direct initialization here which might work for Previews.
        // If it causes issues, an in-memory ModelContainer would be the robust solution for @Model previews.
        ScrollView {
            VStack {
                Text("Chart für Heute (Beispieldaten):").font(.headline).padding()
                HomeChartView(consumptionEvents: HomeChartView.sampleConsumptions(), dailyLimit: 400, displayDate: Date())
                Text("Chart für Gestern (leer):").font(.headline).padding()
                HomeChartView(consumptionEvents: [], dailyLimit: 300, displayDate: Calendar.current.date(byAdding: .day, value: -1, to: Date())!)
            }
        }
    }
} 
