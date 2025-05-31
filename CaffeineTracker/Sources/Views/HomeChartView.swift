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
    let consumptionEvents: [ConsumptionEntry] // Changed to [ConsumptionEntry]
    let dailyLimit: Double
    
    @State private var showAccumulatedGraph: Bool = true // Graph #2
    @State private var showPrognosisGraph: Bool = true  // Graph #3
    
    private let caffeineHalfLifeSeconds: Double = 4.0 * 3600.0 // 4 hours in seconds

    public init(consumptionEvents: [ConsumptionEntry], dailyLimit: Double) {
        self.consumptionEvents = consumptionEvents
        self.dailyLimit = dailyLimit
    }

    // MARK: - Computed Data Series for Graphs

    private var accumulatedSeries: [ChartDisplayPoint] {
        var cumulativeAmount = 0.0
        let sortedEvents = consumptionEvents.sorted { $0.timestamp < $1.timestamp } // Use .timestamp
        
        var series: [ChartDisplayPoint] = []
        if let firstEventTime = sortedEvents.first?.timestamp { // Use .timestamp
             // Add a point at the start of the day or slightly before the first event if needed for a baseline
            let calendar = Calendar.current
            let startOfDay = calendar.startOfDay(for: firstEventTime)
            if firstEventTime != startOfDay && series.last?.value != 0 { // Ensure we don't double-add if first event is at midnight
                 series.append(ChartDisplayPoint(time: startOfDay, value: 0))
            }
        }

        for event in sortedEvents {
            // Point before the jump
            if let lastTime = series.last?.time, event.timestamp > lastTime { // Use .timestamp
                 series.append(ChartDisplayPoint(time: event.timestamp.addingTimeInterval(-1), value: cumulativeAmount)) // Small epsilon before event
            }
            cumulativeAmount += Double(event.caffeineMg) // CORRECTED: Use .caffeineMg and cast to Double, removed prognosis formula
            series.append(ChartDisplayPoint(time: event.timestamp, value: cumulativeAmount)) // Use .timestamp
        }
        return series
    }

    private var prognosisSeries: [ChartDisplayPoint] {
        guard !consumptionEvents.isEmpty else { return [] }

        let sortedEvents = consumptionEvents.sorted { $0.timestamp < $1.timestamp } // Use .timestamp
        let firstEventTime = sortedEvents.first!.timestamp // Use .timestamp
        let lastEventTime = sortedEvents.last!.timestamp // Use .timestamp

        let calendar = Calendar.current
        let chartStartTime = calendar.startOfDay(for: firstEventTime)
        // Extend prognosis a bit beyond the last event or until end of day
        let chartEndTime = max(lastEventTime.addingTimeInterval(caffeineHalfLifeSeconds * 2), calendar.date(byAdding: .hour, value: 23, to: chartStartTime)!)


        var series: [ChartDisplayPoint] = []
        var currentTime = chartStartTime
        
        let timeStep: TimeInterval = 15 * 60 // 15 minutes

        while currentTime <= chartEndTime {
            var currentCaffeineLevel = 0.0
            for event in sortedEvents {
                if event.timestamp <= currentTime { // Use .timestamp
                    let timeElapsedSeconds = currentTime.timeIntervalSince(event.timestamp) // Use .timestamp
                    if timeElapsedSeconds >= 0 {
                        currentCaffeineLevel += Double(event.caffeineMg) * pow(0.5, timeElapsedSeconds / caffeineHalfLifeSeconds) // Use .caffeineMg
                    }
                }
            }
            // Ensure prognosis doesn't exceed daily limit visually if it's not meaningful for decay
            series.append(ChartDisplayPoint(time: currentTime, value: min(currentCaffeineLevel, dailyLimit * 1.5))) // Allow some overshoot for visual
            currentTime.addTimeInterval(timeStep)
        }
        return series
    }
    
    /// Sample data for previewing and testing
    public static func sampleConsumptions() -> [ConsumptionEntry] {
        let now = Date()
        let calendar = Calendar.current
        let fiveHoursAgo = calendar.date(byAdding: .hour, value: -5, to: now)!
        let twoHoursAgo = calendar.date(byAdding: .hour, value: -2, to: now)!
        
        // Note: Directly initializing @Model objects like ConsumptionEntry outside a modelContext
        // is generally for previews or testing. For this preview, we assume a default dailyLimit.
        let dummyDailyLimit = 400 

        return [
            ConsumptionEntry(drinkName: "Coffee Sample 1", caffeineMg: 100, iconName: "cup.and.saucer.fill", timestamp: fiveHoursAgo, dailyLimitAtConsumptionMg: dummyDailyLimit),
            ConsumptionEntry(drinkName: "Tea Sample", caffeineMg: 80, iconName: "mug.fill", timestamp: twoHoursAgo, dailyLimitAtConsumptionMg: dummyDailyLimit)
        ]
    }

    // MARK: - Body
    
    public var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 12) {
                ToggleButton(
                    title: "Konsum (kumuliert)",
                    isOn: $showAccumulatedGraph,
                    onColor: Color.green.opacity(0.3),
                    offColor: Color.gray.opacity(0.15)
                )
                
                ToggleButton(
                    title: "Koffein im Körper (Prognose)",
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
                            x: .value("Uhrzeit", point.time),
                            y: .value("Prognose", point.value)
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
                            x: .value("Uhrzeit", point.time),
                            y: .value("Prognose", point.value)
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
                            x: .value("Uhrzeit", point.time),
                            y: .value("Konsum", point.value)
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
                RuleMark(y: .value("Tageslimit", dailyLimit))
                    .lineStyle(StrokeStyle(lineWidth: 2, dash: [6, 3]))
                    .foregroundStyle(Color.red.opacity(0.8))
                    .annotation(position: .topTrailing, alignment: .trailing) {
                         Text("Limit: \(Int(dailyLimit)) mg")
                            .font(.caption2)
                            .padding(4)
                            .background(Color.red.opacity(0.1))
                            .cornerRadius(4)
                            .foregroundStyle(Color.red)

                    }
            }
            .chartYScale(domain: 0...(dailyLimit > 0 ? dailyLimit * 1.1 : 500)) // Dynamic Y-axis, ensure some space above limit
            .chartXAxis {
                AxisMarks(values: .stride(by: .hour, count: 4)) { _ in // Every 4 hours
                    AxisTick()
                    AxisGridLine()
                    AxisValueLabel(format: .dateTime.hour(.defaultDigits(amPM: .omitted)).locale(Locale(identifier: "de_DE")))
                }
            }
            .chartYAxis {
                // Y-Achse mit Labels (0, limit/2, limit)
                let yValues = [0, dailyLimit / 2, dailyLimit].filter { $0 >= 0 }.uniqueValues.sorted()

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
            .padding(.horizontal)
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
                Text("Chart mit Beispieldaten (using ConsumptionEntry):")
                    .font(.headline)
                    .padding()
                HomeChartView(
                    consumptionEvents: HomeChartView.sampleConsumptions(),
                    dailyLimit: 400
                )
                
                Text("Chart ohne Daten:")
                    .font(.headline)
                    .padding()
                HomeChartView(
                    consumptionEvents: [],
                    dailyLimit: 300
                )
                
                 Text("Chart mit spätem Konsum:")
                    .font(.headline)
                    .padding()
                HomeChartView(
                    consumptionEvents: [
                        ConsumptionEntry(drinkName: "Late Drink", caffeineMg: 150, iconName: "cup.and.saucer", timestamp: Calendar.current.date(byAdding: .hour, value: -1, to: Date())!, dailyLimitAtConsumptionMg: 200)
                    ],
                    dailyLimit: 200
                )
            }
        }
    }
} 
