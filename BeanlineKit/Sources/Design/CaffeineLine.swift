import CaffeineModel
import SwiftUI

/// The sampled caffeine line of one day – the shared motif of the app, the widgets, the
/// history and the Live Activity (REDESIGN § 1).
///
/// Pure value: sampling happens once in `init`; drawing only maps samples into a rectangle.
public struct CaffeineLineModel: Hashable, Sendable {
    public let window: DateInterval
    public let samples: [CurvePoint]
    /// The boundary between the strong past and the faint forecast; `nil` draws everything strong.
    public let now: Date?
    public let nowLevel: Double?
    public let threshold: Double
    public let yMax: Double

    /// - Parameters:
    ///   - fixedYMax: A shared scale (the history uses the same scale for every day).
    public init(
        intakes: [Intake],
        window: DateInterval,
        now: Date?,
        settings: SettingsSnapshot,
        step: TimeInterval = 5 * 60,
        fixedYMax: Double? = nil
    ) {
        let curve = settings.curve
        var samples = curve.samples(from: window.start, to: window.end, step: step, intakes: intakes)
        let clampedNow = now.map { min(max($0, window.start), window.end) }
        if let clampedNow, !samples.contains(where: { $0.date == clampedNow }) {
            samples.append(CurvePoint(date: clampedNow, level: curve.level(at: clampedNow, intakes: intakes)))
            samples.sort { $0.date < $1.date }
        }
        self.window = window
        self.samples = samples
        self.now = clampedNow
        self.nowLevel = clampedNow.map { curve.level(at: $0, intakes: intakes) }
        self.threshold = Double(settings.sleepThresholdMg)
        let peak = samples.map(\.level).max() ?? 0
        self.yMax = fixedYMax ?? max(170, peak * 1.3)
    }

    public var peak: Double { samples.map(\.level).max() ?? 0 }

    // MARK: Geometry

    public struct Insets: Hashable, Sendable {
        public var top: CGFloat
        public var bottom: CGFloat
        public init(top: CGFloat, bottom: CGFloat) {
            self.top = top
            self.bottom = bottom
        }
        /// "Jetzt" (canvas: 14 + (H − 24)·…)
        public static let hero = Insets(top: 14, bottom: 10)
        /// Widgets, history, Live Activity (canvas: 3 + (H − 5)·…)
        public static let mini = Insets(top: 3, bottom: 2)
    }

    public func fraction(of date: Date) -> CGFloat {
        CGFloat(date.timeIntervalSince(window.start) / max(window.duration, 1))
    }

    public func x(_ date: Date, in rect: CGRect) -> CGFloat {
        rect.minX + fraction(of: date) * rect.width
    }

    public func y(_ level: Double, in rect: CGRect, insets: Insets) -> CGFloat {
        let usable = rect.height - insets.top - insets.bottom
        return rect.minY + insets.top + usable * CGFloat(1 - min(level, yMax) / yMax)
    }

    public func date(atX x: CGFloat, in rect: CGRect) -> Date {
        let t = min(max((x - rect.minX) / max(rect.width, 1), 0), 1)
        return window.start.addingTimeInterval(Double(t) * window.duration)
    }

    public enum Segment: Sendable {
        case all, past, future
    }

    public func path(_ segment: Segment, in rect: CGRect, insets: Insets) -> Path {
        let points: ArraySlice<CurvePoint>
        switch (segment, now) {
        case (.all, _), (.past, nil): points = samples[...]
        case (.future, nil): points = []
        case (.past, let now?): points = samples.prefix { $0.date <= now }
        case (.future, let now?): points = samples.drop { $0.date < now }
        }
        var path = Path()
        for (index, point) in points.enumerated() {
            let p = CGPoint(x: x(point.date, in: rect), y: y(point.level, in: rect, insets: insets))
            if index == 0 { path.move(to: p) } else { path.addLine(to: p) }
        }
        return path
    }

    /// The area under the past line, closed to the bottom edge.
    public func pastArea(in rect: CGRect, insets: Insets) -> Path {
        var path = self.path(.past, in: rect, insets: insets)
        guard let last = path.currentPoint, let first = samples.first else { return Path() }
        path.addLine(to: CGPoint(x: last.x, y: rect.maxY))
        path.addLine(to: CGPoint(x: x(first.date, in: rect), y: rect.maxY))
        path.closeSubpath()
        return path
    }

    public func sleepZoneRect(in rect: CGRect, insets: Insets) -> CGRect {
        let top = y(threshold, in: rect, insets: insets)
        return CGRect(x: rect.minX, y: top, width: rect.width, height: max(0, rect.maxY - top))
    }

    public func nowPoint(in rect: CGRect, insets: Insets) -> CGPoint? {
        guard let now, let nowLevel else { return nil }
        return CGPoint(x: x(now, in: rect), y: y(nowLevel, in: rect, insets: insets))
    }

    /// The level at `date`, interpolated between samples.
    public func level(at date: Date) -> Double {
        guard let after = samples.firstIndex(where: { $0.date >= date }) else { return samples.last?.level ?? 0 }
        guard after > 0 else { return samples[after].level }
        let a = samples[after - 1], b = samples[after]
        let t = b.date.timeIntervalSince(a.date) > 0 ? date.timeIntervalSince(a.date) / b.date.timeIntervalSince(a.date) : 0
        return a.level + (b.level - a.level) * t
    }
}

/// A shape for one segment of the line, so it can be stroked and trimmed (draw-in animation).
public struct CaffeineLineShape: Shape {
    public var model: CaffeineLineModel
    public var segment: CaffeineLineModel.Segment
    public var insets: CaffeineLineModel.Insets

    public init(model: CaffeineLineModel, segment: CaffeineLineModel.Segment, insets: CaffeineLineModel.Insets) {
        self.model = model
        self.segment = segment
        self.insets = insets
    }

    public func path(in rect: CGRect) -> Path {
        model.path(segment, in: rect, insets: insets)
    }
}

/// The compact line for widgets, the history, the Live Activity and the Dynamic Island:
/// sleep zone, strong past, faint forecast and optionally the "now" dot.
public struct MiniCaffeineLine: View {
    public struct Style: Sendable {
        public var line: Color
        public var sleepFill: Color
        public var lineWidth: CGFloat
        public var futureOpacity: Double
        public var dotRadius: CGFloat
        public var dotRing: Color?

        public init(line: Color, sleepFill: Color, lineWidth: CGFloat = 2, futureOpacity: Double = 0.28, dotRadius: CGFloat = 3.5, dotRing: Color? = nil) {
            self.line = line
            self.sleepFill = sleepFill
            self.lineWidth = lineWidth
            self.futureOpacity = futureOpacity
            self.dotRadius = dotRadius
            self.dotRing = dotRing
        }

        public init(palette: BeanlinePalette, lineWidth: CGFloat = 2) {
            self.init(line: palette.line, sleepFill: palette.sleepFill, lineWidth: lineWidth)
        }
    }

    let model: CaffeineLineModel
    let style: Style
    let showsDot: Bool

    public init(model: CaffeineLineModel, style: Style, showsDot: Bool = true) {
        self.model = model
        self.style = style
        self.showsDot = showsDot
    }

    public var body: some View {
        Canvas { context, size in
            let rect = CGRect(origin: .zero, size: size)
            let insets = CaffeineLineModel.Insets.mini
            let stroke = StrokeStyle(lineWidth: style.lineWidth, lineCap: .round, lineJoin: .round)
            context.fill(Path(roundedRect: model.sleepZoneRect(in: rect, insets: insets), cornerRadius: 2), with: .color(style.sleepFill))
            context.stroke(model.path(.future, in: rect, insets: insets), with: .color(style.line.opacity(style.futureOpacity)), style: stroke)
            context.stroke(model.path(.past, in: rect, insets: insets), with: .color(style.line), style: stroke)
            if showsDot, let dot = model.nowPoint(in: rect, insets: insets) {
                let r = style.dotRadius
                if let ring = style.dotRing {
                    context.fill(Path(ellipseIn: CGRect(x: dot.x - r - 2, y: dot.y - r - 2, width: 2 * r + 4, height: 2 * r + 4)), with: .color(ring))
                }
                context.fill(Path(ellipseIn: CGRect(x: dot.x - r, y: dot.y - r, width: 2 * r, height: 2 * r)), with: .color(style.line))
            }
        }
        .accessibilityHidden(true)
    }
}

/// A coffee bean: the marker for a drink on the line.
public struct BeanMark: View {
    let fill: Color
    let crease: Color

    public init(fill: Color, crease: Color) {
        self.fill = fill
        self.crease = crease
    }

    public var body: some View {
        Canvas { context, size in
            let sx = size.width / 12, sy = size.height / 16
            context.translateBy(x: size.width / 2, y: size.height / 2)
            context.rotate(by: .degrees(22))
            context.translateBy(x: -size.width / 2, y: -size.height / 2)
            context.fill(Path(ellipseIn: CGRect(x: 1.4 * sx, y: 1.4 * sy, width: 9.2 * sx, height: 13.2 * sy)), with: .color(fill))
            var crease = Path()
            crease.move(to: CGPoint(x: 6.6 * sx, y: 1.8 * sy))
            crease.addCurve(to: CGPoint(x: 5.6 * sx, y: 14.2 * sy), control1: CGPoint(x: 4.6 * sx, y: 5.5 * sy), control2: CGPoint(x: 7.8 * sx, y: 9.5 * sy))
            context.stroke(crease, with: .color(self.crease), style: StrokeStyle(lineWidth: 1.1 * sx, lineCap: .round))
        }
        .frame(width: 12, height: 16)
        .accessibilityHidden(true)
    }
}

/// The line motif as a small glyph (24 × 20 design grid): the Dynamic Island, tab bar, controls.
public struct CurveGlyph: Shape {
    public init() {}

    public func path(in rect: CGRect) -> Path {
        let scale = min(rect.width / 24, rect.height / 20)
        let dx = rect.midX - 12 * scale, dy = rect.midY - 10 * scale
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: dx + x * scale, y: dy + y * scale) }
        var path = Path()
        path.move(to: p(2, 16))
        path.addCurve(to: p(11, 4), control1: p(6, 16), control2: p(7, 4))
        path.addCurve(to: p(22, 15), control1: p(15, 4), control2: p(16, 13))
        return path
    }
}
