import SwiftUI

/// The canvas's own line icons, drawn as shapes so they share the motif of the app.
enum Glyph {
    case now, history, drinks

    var shape: some Shape {
        GlyphShape(glyph: self)
    }
}

private struct GlyphShape: Shape {
    let glyph: Glyph

    func path(in rect: CGRect) -> Path {
        // All paths are drawn in a 24 × 20 (now, history) or 24 × 24 (drinks) design grid.
        let grid = glyph == .drinks ? CGSize(width: 24, height: 24) : CGSize(width: 24, height: 20)
        let scale = min(rect.width / grid.width, rect.height / grid.height)
        let dx = rect.midX - grid.width * scale / 2, dy = rect.midY - grid.height * scale / 2
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: dx + x * scale, y: dy + y * scale) }

        var path = Path()
        switch glyph {
        case .now:
            // M2 16 C6 16 7 4 11 4 s5 9 11 11 — the caffeine line.
            path.move(to: p(2, 16))
            path.addCurve(to: p(11, 4), control1: p(6, 16), control2: p(7, 4))
            path.addCurve(to: p(22, 15), control1: p(15, 4), control2: p(16, 13))
        case .history:
            // Three lines, one per day.
            for y: CGFloat in [5, 11, 17] {
                path.move(to: p(2, y))
                path.addCurve(to: p(10, y - 3), control1: p(6, y), control2: p(7, y - 3))
                path.addCurve(to: p(22, y), control1: p(13, y - 3), control2: p(15, y))
            }
        case .drinks:
            // A cup with a handle.
            path.move(to: p(4, 9))
            path.addLine(to: p(16, 9))
            path.addLine(to: p(16, 13))
            path.addArc(center: p(10, 13), radius: 6 * scale, startAngle: .degrees(0), endAngle: .degrees(180), clockwise: false)
            path.closeSubpath()
            path.move(to: p(16, 10))
            path.addLine(to: p(17.5, 10))
            path.addArc(center: p(17.5, 12.5), radius: 2.5 * scale, startAngle: .degrees(-90), endAngle: .degrees(90), clockwise: false)
            path.addLine(to: p(16, 15))
        }
        return path
    }
}

/// The cup of the "Eingießen" sheet, from the canvas (200 × 188 design grid).
struct CupOutline: Shape {
    func path(in rect: CGRect) -> Path {
        let s = min(rect.width / 200, rect.height / 188)
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: rect.minX + x * s, y: rect.minY + y * s) }
        var path = CupBody().path(in: rect)
        // Handle: M150 52 h10 a20 20 0 0 1 0 40 h-12
        path.move(to: p(150, 52))
        path.addLine(to: p(160, 52))
        path.addArc(center: p(160, 72), radius: 20 * s, startAngle: .degrees(-90), endAngle: .degrees(90), clockwise: false)
        path.addLine(to: p(148, 92))
        // Saucer: M24 172 h140
        path.move(to: p(24, 172))
        path.addLine(to: p(164, 172))
        return path
    }
}

/// The inside of the cup (M38 34 h112 v68 c0 31 −25 56 −56 56 s−56 −25 −56 −56 z), used to clip the coffee.
struct CupBody: Shape {
    func path(in rect: CGRect) -> Path {
        let s = min(rect.width / 200, rect.height / 188)
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: rect.minX + x * s, y: rect.minY + y * s) }
        var path = Path()
        path.move(to: p(38, 34))
        path.addLine(to: p(150, 34))
        path.addLine(to: p(150, 102))
        path.addCurve(to: p(94, 158), control1: p(150, 133), control2: p(125, 158))
        path.addCurve(to: p(38, 102), control1: p(63, 158), control2: p(38, 133))
        path.closeSubpath()
        return path
    }
}
