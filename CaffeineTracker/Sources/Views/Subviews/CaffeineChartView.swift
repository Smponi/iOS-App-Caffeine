import SwiftUI
import Charts

struct ChartDataPoint: Identifiable {
    let id = UUID()
    let time: Date
    let value: Double
    let type: ChartDataType // To distinguish between actual consumption and projected
}

enum ChartDataType {
    case consumed
    case projected
}

struct CaffeineChartView: View {
    // Diese Daten werden später von HomeView übergeben oder von einem ViewModel bezogen
    var entries: [ConsumptionEntry] = [] // Die tatsächlichen Konsumeinträge
    var dailyLimitMg: Double = 400.0
    
    private let calculator = CaffeineCalculator()
    
    // Erzeugt Datenpunkte für den "Konsum"-Graphen (kumulativ)
    private func consumedDataPoints(forDay date: Date) -> [ChartDataPoint] {
        let calendar = Calendar.current
        let startOfDay = calendar.startOfDay(for: date)
        let endOfDay = calendar.date(byAdding: .day, value: 1, to: startOfDay)!
        
        let relevantEntries = entries
            .filter { $0.timestamp >= startOfDay && $0.timestamp < endOfDay }
            .sorted(by: { $0.timestamp < $1.timestamp })
        
        var cumulativeCaffeine = 0.0
        var dataPoints: [ChartDataPoint] = []
        
        // Startpunkt bei 0 zu Beginn des Tages
        dataPoints.append(ChartDataPoint(time: startOfDay, value: 0, type: .consumed))
        
        for entry in relevantEntries {
            cumulativeCaffeine += Double(entry.caffeineMg)
            dataPoints.append(ChartDataPoint(time: entry.timestamp, value: cumulativeCaffeine, type: .consumed))
        }
        
        // Endpunkt, um den Graphen bis zum Ende des Tages oder bis jetzt zu zeichnen
        // Wenn der letzte Eintrag vor dem aktuellen Zeitpunkt liegt, den letzten Wert bis "jetzt" halten
        let lastTimestamp = relevantEntries.last?.timestamp ?? startOfDay
        let displayEndTime = min(Date(), endOfDay) // Zeige bis jetzt oder Ende des Tages

        if cumulativeCaffeine > 0 && lastTimestamp < displayEndTime {
             dataPoints.append(ChartDataPoint(time: displayEndTime, value: cumulativeCaffeine, type: .consumed))
        }
        
        return dataPoints
    }
    
    // Erzeugt Datenpunkte für den "prognostizierten" Koffeinabbau-Graphen
    private func projectedDataPoints(forDay date: Date, intervalMinutes: Int = 15, hoursToShow: Int = 24) -> [ChartDataPoint] {
        let calendar = Calendar.current
        let startOfDay = calendar.startOfDay(for: date)
//        let endOfDay = calendar.date(byAdding: .day, value: 1, to: startOfDay)!
        
        var dataPoints: [ChartDataPoint] = []
        let totalMinutesInDay = hoursToShow * 60
        
        let relevantEntries = entries.filter { $0.timestamp >= startOfDay }

        for i in 0...(totalMinutesInDay / intervalMinutes) {
            let currentTime = startOfDay.addingTimeInterval(TimeInterval(i * intervalMinutes * 60))
            // Begrenze die Projektion auf einen sinnvollen Zeitraum, z.B. den aktuellen Tag oder 24h ab dem ersten Konsum
            // if currentTime > endOfDay && !relevantEntries.isEmpty { break } // Nicht zu weit in die Zukunft projizieren, wenn keine Einträge da sind
            
            let caffeineInBody = calculator.totalCaffeineInBody(fromEntries: relevantEntries, at: currentTime)
            dataPoints.append(ChartDataPoint(time: currentTime, value: caffeineInBody, type: .projected))
        }
        
        return dataPoints
    }
    
    var body: some View {
        let today = Date()
        let consumedPoints = consumedDataPoints(forDay: today)
        let projectedPoints = projectedDataPoints(forDay: today)

        // Finde den Maximalwert für die Y-Achse dynamisch, aber mindestens das Tageslimit
        let maxConsumedValue = consumedPoints.map { $0.value }.max() ?? 0
        let maxProjectedValue = projectedPoints.map { $0.value }.max() ?? 0
        let yAxisMax = max(dailyLimitMg, max(maxConsumedValue, maxProjectedValue)) * 1.1 // 10% Puffer

        Chart {
            // Graph 1: Konsum (kumulativ)
            ForEach(consumedPoints) { point in
                LineMark(
                    x: .value("Zeit", point.time),
                    y: .value("Koffein (mg)", point.value)
                )
                .foregroundStyle(.blue)
                .interpolationMethod(.stepEnd) // Treppenstufen-Chart für Konsum
                
                AreaMark(
                    x: .value("Zeit", point.time),
                    yStart: .value("Null", 0),
                    yEnd: .value("Koffein (mg)", point.value)
                )
                .foregroundStyle(LinearGradient(gradient: Gradient(colors: [.blue.opacity(0.5), .blue.opacity(0.1)]), startPoint: .top, endPoint: .bottom))
                .interpolationMethod(.stepEnd)
            }
            .accessibilityLabel("Konsumierter Koffein")
            .accessibilityValue("Zeigt die aufsummierte Menge an Koffein, die über den Tag konsumiert wurde.")

            // Graph 2: Prognostizierter Koffeinabbau
            ForEach(projectedPoints) { point in
                LineMark(
                    x: .value("Zeit", point.time),
                    y: .value("Prognose (mg)", point.value)
                )
                .foregroundStyle(.green)
                .interpolationMethod(.cardinal) // Glattere Kurve für Abbau
                
                AreaMark(
                    x: .value("Zeit", point.time),
                    yStart: .value("Null", 0),
                    yEnd: .value("Prognose (mg)", point.value)
                )
                .foregroundStyle(LinearGradient(gradient: Gradient(colors: [.green.opacity(0.4), .green.opacity(0.05)]), startPoint: .top, endPoint: .bottom))
                 .interpolationMethod(.cardinal)
            }
            .accessibilityLabel("Prognostizierter Koffeinabbau")
            .accessibilityValue("Zeigt die geschätzte Menge an Koffein, die sich noch im Körper befindet und abgebaut wird.")

            // Linie für Tageslimit
            if dailyLimitMg > 0 {
                RuleMark(y: .value("Tageslimit", dailyLimitMg))
                    .foregroundStyle(.red)
                    .lineStyle(StrokeStyle(lineWidth: 1.5, dash: [5]))
                    .annotation(position: .topTrailing, alignment: .trailing) {
                        Text("Limit: \(Int(dailyLimitMg)) mg")
                            .font(.caption2)
                            .padding(2)
                            .background(Color.red.opacity(0.1))
                            .foregroundColor(.red)
                            .cornerRadius(3)
                    }
                    .accessibilityLabel("Tageslimit")
                    .accessibilityValue("\(Int(dailyLimitMg)) Milligramm")
            }
        }
        .chartYScale(domain: 0...yAxisMax)
        // X-Achse für den aktuellen Tag konfigurieren (z.B. von Tagesbeginn bis Mitternacht)
        .chartXScale(domain: Calendar.current.startOfDay(for: today)...Calendar.current.date(byAdding: .day, value: 1, to: Calendar.current.startOfDay(for: today))!)
        .chartXAxis {
            AxisMarks(values: .stride(by: .hour, count: 4)) { value in // Alle 4 Stunden eine Markierung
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
        .frame(height: 250) // Höhe des Charts
        .padding()
        .background(Color(.secondarySystemBackground))
        .cornerRadius(12)
        .shadow(color: .black.opacity(0.05), radius: 3, y: 2)
    }
}

//#Preview {
//    // Beispiel-Daten für die Vorschau
//    let calendar = Calendar.current
//    let now = Date()
//    let startOfDay = calendar.startOfDay(for: now)
//
//    // Ensure ConsumptionEntry is available for preview
//    // If it's a SwiftData model, it might need specific setup or a mock for previews.
//    // Using the placeholder definition if the main one isn't directly usable here.
//    // For this preview to work, ConsumptionEntry struct needs to be accessible.
//    // Let's assume the placeholder is sufficient for previewing chart structure.
//
//    let previewEntries: [ConsumptionEntry] = [
//        ConsumptionEntry(timestamp: startOfDay.addingTimeInterval(8 * 3600), caffeineMg: 100), // 8:00
//        ConsumptionEntry(timestamp: startOfDay.addingTimeInterval(12 * 3600), caffeineMg: 75),  // 12:00
//        ConsumptionEntry(timestamp: startOfDay.addingTimeInterval(16 * 3600), caffeineMg: 150) // 16:00
//    ]
//    
//    ScrollView {
//        VStack {
//            Text("Koffein Chart Vorschau").font(.title).padding()
//            CaffeineChartView(entries: previewEntries, dailyLimitMg: 400)
//            
//            Text("Ohne Einträge").font(.headline).padding(.top)
//            CaffeineChartView(entries: [], dailyLimitMg: 300)
//
//            Text("Hoher Konsum").font(.headline).padding(.top)
//             let manyEntries: [ConsumptionEntry] = [
//                ConsumptionEntry(timestamp: startOfDay.addingTimeInterval(7 * 3600), caffeineMg: 100),
//                ConsumptionEntry(timestamp: startOfDay.addingTimeInterval(8 * 3600), caffeineMg: 100),
//                ConsumptionEntry(timestamp: startOfDay.addingTimeInterval(10 * 3600), caffeineMg: 200),
//                ConsumptionEntry(timestamp: startOfDay.addingTimeInterval(13 * 3600), caffeineMg: 50),
//                ConsumptionEntry(timestamp: startOfDay.addingTimeInterval(15 * 3600), caffeineMg: 120),
//            ]
//            CaffeineChartView(entries: manyEntries, dailyLimitMg: 400)
//        }
//        .padding()
//    }
//    .preferredColorScheme(.dark)
//} 
