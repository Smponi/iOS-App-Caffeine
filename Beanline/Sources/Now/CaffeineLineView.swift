import Accessibility
import BeanlineKit
import CaffeineModel
import SwiftData
import SwiftUI

/// The line of the day, 05:00–01:00 over the full width (REDESIGN § 5.1, point 4): the past
/// strong, the forecast faint, the "now" dot, a bean per drink and the plum sleep zone.
/// Touch and drag to read any moment.
struct CaffeineLineView: View {
    struct Bean: Identifiable, Hashable {
        let id: PersistentIdentifier
        let date: Date
        let milligrams: Int
        let name: String
    }

    let model: CaffeineLineModel
    let status: NowStatus
    let beans: [Bean]
    /// Called when a bean is tapped (REDESIGN § 4.1: "Bohnen antippen → Eintrag").
    var onSelectBean: (PersistentIdentifier) -> Void = { _ in }

    static let chartHeight: CGFloat = 184
    private let insets = CaffeineLineModel.Insets.hero

    @Environment(\.atmosphere) private var atmosphere
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var drawn: CGFloat = 0
    @State private var revealed = false
    @State private var scrubDate: Date?
    @State private var scrubSlot: Int?

    var body: some View {
        VStack(spacing: 0) {
            GeometryReader { proxy in
                let rect = CGRect(origin: .zero, size: proxy.size)
                chart(in: rect)
                    .contentShape(.rect)
                    .gesture(scrubGesture(in: rect))
            }
            .frame(height: Self.chartHeight)
            axis
        }
        .onAppear(perform: drawIn)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Caffeine line"))
        .accessibilityValue(Text(accessibilitySummary))
        .accessibilityChartDescriptor(LineChartDescriptor(model: model, summary: accessibilitySummary))
    }

    // MARK: Drawing

    @ViewBuilder
    private func chart(in rect: CGRect) -> some View {
        let palette = atmosphere.palette
        let zone = model.sleepZoneRect(in: rect, insets: insets)
        let nowPoint = model.nowPoint(in: rect, insets: insets)
        ZStack(alignment: .topLeading) {
            Canvas { context, _ in
                context.fill(Path(zone), with: .color(palette.sleepFill))
                context.fill(model.pastArea(in: rect, insets: insets), with: .color(palette.line.opacity(revealed ? 0.07 : 0)))
                if let nowPoint {
                    var hairline = Path()
                    hairline.move(to: CGPoint(x: nowPoint.x, y: 0))
                    hairline.addLine(to: CGPoint(x: nowPoint.x, y: rect.height))
                    context.stroke(hairline, with: .color(palette.line.opacity(0.14)), lineWidth: 1)
                }
            }

            zoneLabel(in: rect, zoneTop: zone.minY)

            CaffeineLineShape(model: model, segment: .future, insets: insets)
                .stroke(palette.line.opacity(0.28), style: StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
                .opacity(revealed ? 1 : 0)
            CaffeineLineShape(model: model, segment: .past, insets: insets)
                .trim(from: 0, to: drawn)
                .stroke(palette.line, style: StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))

            if let start = markedSleepStart {
                Circle()
                    .fill(palette.sleepInk)
                    .frame(width: 8, height: 8)
                    .position(x: model.x(start, in: rect), y: zone.minY)
                    .opacity(revealed ? 1 : 0)
            }

            ForEach(beans.filter { $0.milligrams >= 20 }) { bean in
                BeanMark(fill: palette.line, crease: atmosphere.middle)
                    .position(x: model.x(bean.date, in: rect), y: model.y(model.level(at: bean.date.addingTimeInterval(72)), in: rect, insets: insets) - 14)
                    .opacity(revealed || bean.date < (model.now ?? .distantFuture) ? 1 : 0)
                    .transition(.scale(scale: 0.3).combined(with: .opacity))
            }

            if let nowPoint {
                Circle()
                    .fill(palette.line)
                    .overlay(Circle().stroke(atmosphere.middle, lineWidth: 3))
                    .frame(width: 14, height: 14)
                    .position(nowPoint)
                    .opacity(revealed ? 1 : 0)
                    .scaleEffect(revealed ? 1 : 0.4, anchor: UnitPoint(x: nowPoint.x / max(rect.width, 1), y: nowPoint.y / max(rect.height, 1)))
            }

            if let scrubDate {
                scrubOverlay(scrubDate, in: rect)
            }
        }
        .animation(.smooth, value: beans)
    }

    /// The sleep start is marked on the zone when it lies ahead and on today's line.
    private var markedSleepStart: Date? {
        guard !status.isInSleepZone, let start = status.sleepZoneStart, start > status.now, start <= model.window.end else { return nil }
        return start
    }

    @ViewBuilder
    private func zoneLabel(in rect: CGRect, zoneTop: CGFloat) -> some View {
        let text = markedSleepStart.map(Copy.sleepZone(from:)) ?? Copy.sleepZone
        let trailing = markedSleepStart.map { model.x($0, in: rect) - 10 } ?? rect.width - 24
        Text(text)
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(atmosphere.palette.sleepInk)
            .lineLimit(1)
            .fixedSize()
            .frame(width: max(trailing, 150), alignment: .trailing)
            .offset(y: min(zoneTop + 5, rect.height - 18))
            .opacity(revealed ? 1 : 0)
    }

    private var axis: some View {
        GeometryReader { proxy in
            let rect = CGRect(origin: .zero, size: proxy.size)
            ForEach([6, 12, 18, 24], id: \.self) { hour in
                Text(verbatim: String(format: "%02d", hour))
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(atmosphere.palette.ink2)
                    .position(x: model.x(model.window.start.addingTimeInterval(Double(hour - Bedtime.dayStartHour) * 3600), in: rect), y: 11)
            }
        }
        .frame(height: 22)
        .accessibilityHidden(true)
    }

    // MARK: Draw-in

    private func drawIn() {
        guard drawn < 1 else { return }
        if reduceMotion {
            drawn = 1
            revealed = true
            return
        }
        withAnimation(.easeInOut(duration: 0.6)) {
            drawn = 1
        } completion: {
            withAnimation(.easeOut(duration: 0.35)) { revealed = true }
        }
    }

    // MARK: Scrubbing

    private func scrubGesture(in rect: CGRect) -> some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { value in
                let date = model.date(atX: value.location.x, in: rect).roundedDown(toMultipleOf: 5 * 60)
                let slot = Int(date.timeIntervalSince(model.window.start) / (15 * 60))
                if slot != scrubSlot {
                    scrubSlot = slot
                    Haptics.selection()
                }
                scrubDate = date
            }
            .onEnded { value in
                if hypot(value.translation.width, value.translation.height) < 8,
                   let bean = tappedBean(at: value.location, in: rect) {
                    Haptics.selection()
                    onSelectBean(bean.id)
                }
                withAnimation(.easeOut(duration: 0.2)) {
                    scrubDate = nil
                    scrubSlot = nil
                }
            }
    }

    /// The bean closest to a tap, if the tap lands within a finger's width of it.
    private func tappedBean(at location: CGPoint, in rect: CGRect) -> Bean? {
        beans
            .filter { $0.milligrams >= 20 }
            .map { (bean: $0, distance: abs(model.x($0.date, in: rect) - location.x)) }
            .filter { $0.distance <= 22 }
            .min { $0.distance < $1.distance }?
            .bean
    }

    @ViewBuilder
    private func scrubOverlay(_ date: Date, in rect: CGRect) -> some View {
        let palette = atmosphere.palette
        let x = model.x(date, in: rect)
        let level = model.level(at: date)
        let nearby = beans.filter { abs($0.date.timeIntervalSince(date)) <= 20 * 60 }
        let drinks = nearby.map { "\($0.name) \($0.milligrams) mg" }.joined(separator: ", ")
        let text = [Copy.time(date) + " · \(Int(level.rounded())) mg", drinks].filter { !$0.isEmpty }.joined(separator: " · ")
        Path { path in
            path.move(to: CGPoint(x: x, y: 0))
            path.addLine(to: CGPoint(x: x, y: rect.height))
        }
        .stroke(palette.ink2.opacity(0.45), lineWidth: 1)
        Circle()
            .fill(palette.line)
            .frame(width: 9, height: 9)
            .position(x: x, y: model.y(level, in: rect, insets: insets))
        Text(text)
            .font(.system(size: 13, weight: .semibold).monospacedDigit())
            .foregroundStyle(palette.ink)
            .lineLimit(1)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(palette.sheet.opacity(0.92), in: .capsule)
            .overlay(Capsule().strokeBorder(palette.hairline, lineWidth: 0.5))
            .fixedSize()
            .frame(width: rect.width, alignment: .leading)
            .offset(x: min(max(x - 70, 12), rect.width - 240), y: -6)
    }

    // MARK: Accessibility

    private var accessibilitySummary: String {
        let main = Copy.lineSummary(
            level: Int(status.level.rounded()),
            peak: Int(model.peak.rounded()),
            sleepZoneStart: status.sleepZoneStart,
            isInSleepZone: status.isInSleepZone
        )
        guard !beans.isEmpty else { return main }
        let drinks = beans.map { "\(Copy.time($0.date)) \($0.name) \($0.milligrams) mg" }.formatted(.list(type: .and))
        return main + " " + String(localized: "Drinks: \(drinks).")
    }
}

/// Audio graph and data table for VoiceOver.
private struct LineChartDescriptor: AXChartDescriptorRepresentable {
    let model: CaffeineLineModel
    let summary: String

    func makeChartDescriptor() -> AXChartDescriptor {
        let start = model.window.start
        let hours = model.window.duration / 3600
        let xAxis = AXNumericDataAxisDescriptor(
            title: String(localized: "Time"),
            range: 0...hours,
            gridlinePositions: [1, 7, 13, 19]
        ) { value in
            Copy.time(start.addingTimeInterval(value * 3600))
        }
        let yAxis = AXNumericDataAxisDescriptor(
            title: String(localized: "Caffeine in milligrams"),
            range: 0...model.yMax,
            gridlinePositions: [model.threshold]
        ) { value in
            "\(Int(value.rounded())) mg"
        }
        let points = model.samples.enumerated()
            .filter { $0.offset % 6 == 0 }
            .map { AXDataPoint(x: $0.element.date.timeIntervalSince(start) / 3600, y: $0.element.level.rounded()) }
        let series = AXDataSeriesDescriptor(name: String(localized: "Caffeine in you"), isContinuous: true, dataPoints: points)
        return AXChartDescriptor(
            title: String(localized: "Caffeine today"),
            summary: summary,
            xAxis: xAxis,
            yAxis: yAxis,
            additionalAxes: [],
            series: [series]
        )
    }
}
