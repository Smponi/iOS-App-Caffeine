import SwiftUI
import Charts

struct ChartDataPoint: Identifiable {
    let id = UUID()
    let time: Date
    let value: Double
//    let type: ChartDataType // No longer strictly needed if we use separate arrays
}

// Removed ChartDataType enum as we'll handle data series more directly for styling

struct CaffeineChartView: View {
    var entries: [ConsumptionEntry] = []
    var dailyLimitMg: Double = 400.0
    
    // Enum für die Auswahl im Picker
    enum GraphDisplayMode: String, CaseIterable, Identifiable {
        case both = "Beide"
        case consumed = "Nur Konsum"
        case projected = "Nur Prognose"
        var id: String { self.rawValue }
    }
    @State private var displayMode: GraphDisplayMode = .both
    
    private let calculator = CaffeineCalculator()
    
    // Thresholds for coloring the consumed graph (as a percentage of dailyLimitMg)
    private var yellowThreshold: Double { dailyLimitMg * 0.5 }
    private var redThreshold: Double { dailyLimitMg * 0.9 }

    // MARK: - Data Generation
    private func consumedDataSegments(forDay date: Date) -> [(points: [ChartDataPoint], color: Color)] {
        let calendar = Calendar.current
        let startOfDay = calendar.startOfDay(for: date)
        let endOfDay = calendar.date(byAdding: .day, value: 1, to: startOfDay)!

        let relevantEntries = entries
            .filter { $0.timestamp >= startOfDay && $0.timestamp < endOfDay }
            .sorted(by: { $0.timestamp < $1.timestamp })

        var segments: [(points: [ChartDataPoint], color: Color)] = []
        var currentSegmentPoints: [ChartDataPoint] = []
        var cumulativeCaffeine = 0.0

        currentSegmentPoints.append(ChartDataPoint(time: startOfDay, value: 0))

        for entry in relevantEntries {
            let previousCaffeine = cumulativeCaffeine
            cumulativeCaffeine += Double(entry.caffeineMg)
            
            if let lastTime = currentSegmentPoints.last?.time, lastTime < entry.timestamp {
                 currentSegmentPoints.append(ChartDataPoint(time: entry.timestamp, value: previousCaffeine))
            }
            currentSegmentPoints.append(ChartDataPoint(time: entry.timestamp, value: cumulativeCaffeine))
        }

        let now = Date()
        let displayEndTime = min(now, endOfDay) 

        if let lastPoint = currentSegmentPoints.last, lastPoint.time < displayEndTime && cumulativeCaffeine > 0 {
             currentSegmentPoints.append(ChartDataPoint(time: displayEndTime, value: cumulativeCaffeine))
        } else if relevantEntries.isEmpty && now < endOfDay {
            currentSegmentPoints.append(ChartDataPoint(time: displayEndTime, value: 0))
        } else if relevantEntries.isEmpty && now >= endOfDay {
            currentSegmentPoints.append(ChartDataPoint(time: endOfDay, value: 0))
        }
        
        let maxTodayCaffeine = currentSegmentPoints.map { $0.value }.max() ?? 0
        let consumedColor: Color
        if dailyLimitMg > 0 && maxTodayCaffeine > redThreshold {
            consumedColor = .red
        } else if dailyLimitMg > 0 && maxTodayCaffeine > yellowThreshold {
            consumedColor = .orange
        } else {
            consumedColor = .green
        }
        // Ensure we add the segment even if it only contains the startOfDay point (e.g. for an empty day)
        if !currentSegmentPoints.isEmpty {
             segments.append((points: currentSegmentPoints, color: consumedColor))
        }
        return segments
    }
    
    // Extends for 36 hours from the start of the given day
    private func projectedDataPoints(forDay date: Date, intervalMinutes: Int = 30, hoursToShow: Int = 36) -> [ChartDataPoint] {
        let calendar = Calendar.current
        let startOfToday = calendar.startOfDay(for: date)
        var dataPoints: [ChartDataPoint] = []
        let totalMinutesToProject = hoursToShow * 60
        let calculationStartDate = startOfToday.addingTimeInterval(-24 * 3600)
        let relevantEntries = entries.filter { $0.timestamp >= calculationStartDate }

        for i in 0...(totalMinutesToProject / intervalMinutes) {
            let currentTime = startOfToday.addingTimeInterval(TimeInterval(i * intervalMinutes * 60))
            let caffeineInBody = calculator.totalCaffeineInBody(fromEntries: relevantEntries, at: currentTime)
            if caffeineInBody > 0.1 || i == 0 || (i == totalMinutesToProject / intervalMinutes) {
                 dataPoints.append(ChartDataPoint(time: currentTime, value: caffeineInBody))
            }
        }
        if let lastDataPointTime = dataPoints.last?.time {
            let finalProjectionTime = startOfToday.addingTimeInterval(TimeInterval(totalMinutesToProject * 60))
            if lastDataPointTime < finalProjectionTime {
                 let caffeineInBody = calculator.totalCaffeineInBody(fromEntries: relevantEntries, at: finalProjectionTime)
                 if caffeineInBody <= 0.1 && dataPoints.last?.value ?? 0 > 0.1 { // Add it even if small, to complete the line, avoid if already zero
                    dataPoints.append(ChartDataPoint(time: finalProjectionTime, value: caffeineInBody))
                 } else if dataPoints.isEmpty { // Ensure at least one point if all are zero
                     dataPoints.append(ChartDataPoint(time: startOfToday, value: 0))
                 }
            }
        }
        if dataPoints.isEmpty { // Fallback for a completely empty projection
            dataPoints.append(ChartDataPoint(time: startOfToday, value: 0))
            dataPoints.append(ChartDataPoint(time: startOfToday.addingTimeInterval(TimeInterval(totalMinutesToProject*60)), value: 0))
        }
        return dataPoints
    }
    
    // MARK: - Chart Content Builders
    @ChartContentBuilder
    private func consumedGraphContent(segments: [(points: [ChartDataPoint], color: Color)]) -> some ChartContent {
        ForEach(segments.indices, id: \.self) { index in
            let segment = segments[index]
            if segment.points.count > 1 {
                // Line for the current segment
                ForEach(segment.points) { point in
                    LineMark(
                        x: .value("Zeit", point.time),
                        y: .value("Koffein (mg)", point.value)
                    )
                }
                .foregroundStyle(segment.color)
                .interpolationMethod(.cardinal)

                // Area for the current segment
                ForEach(segment.points) { point in
                    AreaMark(
                        x: .value("Zeit", point.time),
                        yStart: .value("Null", 0),
                        yEnd: .value("Koffein (mg)", point.value)
                    )
                }
                .foregroundStyle(LinearGradient(gradient: Gradient(colors: [segment.color.opacity(0.5), segment.color.opacity(0.1)]), startPoint: .top, endPoint: .bottom))
                .interpolationMethod(.cardinal)
            }
            
            // Annotation for Consumed graph
            if let lastPoint = segment.points.last, lastPoint.value > 0 {
                PointMark(
                    x: .value("Zeit", lastPoint.time),
                    y: .value("Koffein (mg)", lastPoint.value)
                )
                .annotation(position: .overlay, alignment: .trailing, spacing: 5) {
                    Text("Konsum")
                        .font(.caption)
                        .padding(3)
                        .background(segment.color.opacity(0.2))
                        .foregroundColor(segment.color)
                        .cornerRadius(3)
                }
            }
        }
        .accessibilityLabel("Konsumierter Koffein")
        .accessibilityValue("Zeigt die aufsummierte Menge an Koffein, die über den Tag konsumiert wurde.")
    }

    @ChartContentBuilder
    private func projectedGraphContent(points: [ChartDataPoint]) -> some ChartContent {
        if points.count > 1 {
            // Line for projected points
            ForEach(points) { point in
                LineMark(
                    x: .value("Zeit", point.time),
                    y: .value("Prognose (mg)", point.value)
                )
            }
            .foregroundStyle(Color.blue)
            .interpolationMethod(.cardinal)
            
            // Area for projected points
            ForEach(points) { point in
                AreaMark(
                    x: .value("Zeit", point.time),
                    yStart: .value("Null", 0),
                    yEnd: .value("Prognose (mg)", point.value)
                )
            }
            .foregroundStyle(LinearGradient(gradient: Gradient(colors: [Color.blue.opacity(0.3), Color.blue.opacity(0.05)]), startPoint: .top, endPoint: .bottom))
            .interpolationMethod(.cardinal)
        }

        // Annotation for Projected graph
        if let lastRelevantPoint = points.filter({ $0.value > 1 }).last ?? points.last, 
           let firstPointTime = points.first?.time,
           lastRelevantPoint.time > firstPointTime { 
            PointMark(
                x: .value("Zeit", lastRelevantPoint.time),
                y: .value("Prognose (mg)", lastRelevantPoint.value)
            )
            .annotation(position: .overlay, alignment: .trailing, spacing: 5) {
                Text("Prognose")
                    .font(.caption)
                    .padding(3)
                    .background(Color.blue.opacity(0.2))
                    .foregroundColor(Color.blue)
                    .cornerRadius(3)
            }
        }
//        .accessibilityLabel("Prognostizierter Koffeinabbau")
//        .accessibilityValue("Zeigt die geschätzte Menge an Koffein, die sich noch im Körper befindet und abgebaut wird.")
    }

    @ChartContentBuilder
    private func dailyLimitRuleMark(limit: Double) -> some ChartContent {
        if limit > 0 {
            RuleMark(y: .value("Tageslimit", limit))
                .foregroundStyle(.red.opacity(0.8))
                .lineStyle(StrokeStyle(lineWidth: 1.5, dash: [5]))
                .annotation(position: .topTrailing, alignment: .trailing) {
                    Text("Limit: \(Int(limit)) mg")
                        .font(.caption2)
                        .padding(3)
                        .background(Color.red.opacity(0.2))
                        .foregroundColor(.red)
                        .cornerRadius(4)
                }
                .accessibilityLabel("Tageslimit")
                .accessibilityValue("\(Int(limit)) Milligramm")
        }
    }

    // MARK: - Body
    var body: some View {
        let today = Date()
        // let consumedPoints = consumedDataPoints(forDay: today)
        let localConsumedSegments = consumedDataSegments(forDay: today)
        let localProjectedPoints = projectedDataPoints(forDay: today)

        let maxConsumedValue = localConsumedSegments.flatMap { $0.points }.map { $0.value }.max() ?? 0
        let maxProjectedValue = localProjectedPoints.map { $0.value }.max() ?? 0
        let yAxisMax = max(dailyLimitMg > 0 ? dailyLimitMg : 200, max(maxConsumedValue, maxProjectedValue)) * 1.1 // Ensure dailyLimit has a floor if 0
        
        let chartStartTime = Calendar.current.startOfDay(for: today)
        let chartEndTime = chartStartTime.addingTimeInterval(36 * 3600) // X-axis to cover 36h for projection

        VStack(spacing: 16) {
            Text("Koffeinverlauf und -prognose")
                .font(.title3)
                .fontWeight(.semibold)
                .padding(.top)

            Chart {
                if displayMode == .both || displayMode == .consumed {
                    consumedGraphContent(segments: localConsumedSegments)
                }
                if displayMode == .both || displayMode == .projected {
                    projectedGraphContent(points: localProjectedPoints)
                }
                dailyLimitRuleMark(limit: dailyLimitMg)
            }
            .chartYAxisLabel("Koffein (mg)", position: .leading, alignment: .center)
            .chartXAxisLabel("Zeit", position: .bottom, alignment: .center)
            .chartYScale(domain: 0...yAxisMax)
            .chartXScale(domain: chartStartTime...chartEndTime)
            .chartXAxis {
                AxisMarks(values: .stride(by: .hour, count: 6)) { value in
                    AxisGridLine()
                    AxisTick()
                    AxisValueLabel(format: .dateTime.hour(.defaultDigits(amPM: .omitted)), centered: false)
                }
            }
            .chartYAxis {
                AxisMarks(values: .automatic(desiredCount: 5)) { value in
                    AxisGridLine()
                    AxisTick()
                    AxisValueLabel()
                }
            }
            .frame(height: 300)
            
            Picker("Ansicht wählen", selection: $displayMode) {
                ForEach(GraphDisplayMode.allCases) { mode in
                    Text(mode.rawValue).tag(mode)
                }
            }
            .pickerStyle(.segmented)
            .padding(.horizontal)

        }
        .padding()
        .background(Color(.secondarySystemBackground))
        .cornerRadius(12)
        .shadow(color: .black.opacity(0.05), radius: 3, y: 2)
    }
}

// User has commented out the #Preview block, respecting that.
//#Preview {
//    // ... preview code ...
//} 
