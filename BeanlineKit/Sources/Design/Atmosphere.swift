import CaffeineModel
import SwiftUI

// MARK: - Colors

extension Color {
    /// sRGB colour from `0xRRGGBB`.
    public init(hex: UInt32, opacity: Double = 1) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: opacity
        )
    }

    /// sRGB colour from 0–255 components, as the design canvas writes them (`rgba(...)`).
    public init(r: Double, g: Double, b: Double, a: Double = 1) {
        self.init(.sRGB, red: r / 255, green: g / 255, blue: b / 255, opacity: a)
    }
}

/// The colour roles of REDESIGN § 3.2. Two sets: one for light atmospheres (morning, day,
/// evening in light mode) and one for dark ones (night, and everything in dark mode).
public struct BeanlinePalette: Hashable, Sendable {
    public let isDark: Bool
    public let ink: Color
    public let ink2: Color
    public let line: Color
    public let sleepFill: Color
    public let sleepInk: Color
    public let alert: Color
    /// Inner capsule of the selected tab.
    public let tabSelection: Color
    public let hairline: Color
    /// Quiet fill for chips and unselected circles inside sheets.
    public let quietFill: Color
    /// Solid primary capsule ("Eintragen", "Weiter") and its label.
    public let primary: Color
    public let onPrimary: Color
    /// Opaque sheet surface.
    public let sheet: Color
    /// Opaque raised surface inside sheets (−/+ buttons, selected segment).
    public let raised: Color

    public static let light = BeanlinePalette(
        isDark: false,
        ink: Color(hex: 0x2B1A10),
        ink2: Color(hex: 0x6B4C38),
        line: Color(hex: 0x46291A),
        sleepFill: Color(r: 110, g: 80, b: 140, a: 0.09),
        sleepInk: Color(hex: 0x6A4F7D),
        alert: Color(hex: 0xA8402A),
        tabSelection: Color(r: 70, g: 41, b: 26, a: 0.08),
        hairline: Color(r: 43, g: 26, b: 16, a: 0.14),
        quietFill: Color(r: 43, g: 26, b: 16, a: 0.06),
        primary: Color(hex: 0x2B1A10),
        onPrimary: Color(hex: 0xFFF6EC),
        sheet: Color(hex: 0xFFFBF6),
        raised: Color(hex: 0xFFFFFF)
    )

    public static let dark = BeanlinePalette(
        isDark: true,
        ink: Color(hex: 0xF6EADF),
        ink2: Color(hex: 0xD9C3B4),
        line: Color(hex: 0xF1CBA4),
        sleepFill: Color(r: 196, g: 170, b: 230, a: 0.14),
        sleepInk: Color(hex: 0xD4C0EA),
        alert: Color(hex: 0xE88B70),
        tabSelection: Color(r: 255, g: 255, b: 255, a: 0.12),
        hairline: Color(r: 255, g: 255, b: 255, a: 0.14),
        quietFill: Color(r: 255, g: 255, b: 255, a: 0.09),
        primary: Color(hex: 0xF6EADF),
        onPrimary: Color(hex: 0x2B1A10),
        sheet: Color(hex: 0x261E23),
        raised: Color(hex: 0x3A3036)
    )

    public static func forDarkness(_ isDark: Bool) -> BeanlinePalette { isDark ? .dark : .light }
}

// MARK: - Atmosphere

/// The light of the day (REDESIGN § 3.1): a vertical three-stop gradient per phase that
/// cross-fades into the next phase during the last hour, plus the matching palette.
public struct Atmosphere: Hashable, Sendable {
    /// Gradient stops, top to bottom, as linear sRGB components (r, g, b) in 0…1.
    public let stops: [RGB]
    public let palette: BeanlinePalette

    public struct RGB: Hashable, Sendable {
        public var r: Double, g: Double, b: Double

        init(_ hex: UInt32) {
            r = Double((hex >> 16) & 0xFF) / 255
            g = Double((hex >> 8) & 0xFF) / 255
            b = Double(hex & 0xFF) / 255
        }

        init(r: Double, g: Double, b: Double) {
            self.r = r
            self.g = g
            self.b = b
        }

        func mixed(with other: RGB, _ t: Double) -> RGB {
            RGB(r: r + (other.r - r) * t, g: g + (other.g - g) * t, b: b + (other.b - b) * t)
        }

        public var color: Color { Color(.sRGB, red: r, green: g, blue: b) }
    }

    public var colors: [Color] { stops.map(\.color) }
    public var gradient: LinearGradient { LinearGradient(colors: colors, startPoint: .top, endPoint: .bottom) }
    /// The middle stop – used as the ring around the "now" dot and the beans' crease.
    public var middle: Color { stops[stops.count / 2].color }

    // Light mode
    static let lightStops: [DayPhase: [UInt32]] = [
        .morning: [0xFFFAF3, 0xFCEEDD, 0xF8DFC6],   // Milchschaum
        .day: [0xFBF3E8, 0xF6E3CD, 0xEFCFAE],       // goldenes Licht
        .evening: [0xF7E6DA, 0xEFD2C5, 0xE6C4B8],   // Rosé-Dämmerung
        .night: [0x2A2030, 0x3A2833, 0x523530],     // warme Dämmerung
    ]
    // Dark mode: muted, dark variants of the same light.
    static let darkStops: [DayPhase: [UInt32]] = [
        .morning: [0x2A221E, 0x30251F, 0x3A2B22],
        .day: [0x2B211A, 0x35271D, 0x433022],
        .evening: [0x2B1F25, 0x36262C, 0x44302F],
        .night: [0x1E1822, 0x2A2030, 0x3A2A2C],
    ]

    static func isDark(_ phase: DayPhase, colorScheme: ColorScheme) -> Bool {
        colorScheme == .dark || phase == .night
    }

    /// A fixed phase (previews, the add sheet's backdrop, widgets).
    public init(phase: DayPhase, colorScheme: ColorScheme) {
        self.init(blend: DayPhase.Blend(phase: phase, next: phase, fraction: 0), colorScheme: colorScheme)
    }

    /// The cross-faded light at a moment. Text flips between the light and dark palette half
    /// way through a fade between a light and a dark phase (≈ "wechselt bei ~19 Uhr").
    public init(blend: DayPhase.Blend, colorScheme: ColorScheme) {
        let table = colorScheme == .dark ? Self.darkStops : Self.lightStops
        let from = (table[blend.phase] ?? []).map(RGB.init)
        let to = (table[blend.next] ?? []).map(RGB.init)
        let t = min(max(blend.fraction, 0), 1)
        stops = zip(from, to).map { $0.mixed(with: $1, t) }
        let darkFrom = Self.isDark(blend.phase, colorScheme: colorScheme) ? 1.0 : 0.0
        let darkTo = Self.isDark(blend.next, colorScheme: colorScheme) ? 1.0 : 0.0
        palette = .forDarkness(darkFrom + (darkTo - darkFrom) * t >= 0.5)
    }

    public init(at date: Date, bedtime: Bedtime, colorScheme: ColorScheme, calendar: Calendar = .current) {
        self.init(blend: DayPhase.blend(at: date, bedtime: bedtime, calendar: calendar), colorScheme: colorScheme)
    }
}

// MARK: - Environment

extension EnvironmentValues {
    /// The current atmosphere; views read colours from `atmosphere.palette`.
    @Entry public var atmosphere = Atmosphere(phase: .day, colorScheme: .light)
}

extension View {
    /// Draws the atmosphere behind the content and makes it the environment's palette.
    /// System controls and Liquid Glass follow the atmosphere's brightness.
    public func atmosphere(_ atmosphere: Atmosphere) -> some View {
        self
            .environment(\.atmosphere, atmosphere)
            .environment(\.colorScheme, atmosphere.palette.isDark ? .dark : .light)
            .foregroundStyle(atmosphere.palette.ink)
            .background { atmosphere.gradient.ignoresSafeArea() }
    }
}

// MARK: - Typography

/// New York (Apple's serif) for what the app *says*, SF Pro for controls (REDESIGN § 3.3),
/// both scaling with Dynamic Type relative to a text style.
public struct ScaledFont: ViewModifier {
    @ScaledMetric private var size: CGFloat
    private let weight: Font.Weight
    private let design: Font.Design

    public init(size: CGFloat, relativeTo style: Font.TextStyle, weight: Font.Weight, design: Font.Design) {
        _size = ScaledMetric(wrappedValue: size, relativeTo: style)
        self.weight = weight
        self.design = design
    }

    public func body(content: Content) -> some View {
        content.font(.system(size: size, weight: weight, design: design))
    }
}

extension View {
    /// New York at `size`, scaling with Dynamic Type.
    public func serif(_ size: CGFloat, relativeTo style: Font.TextStyle = .body, weight: Font.Weight = .regular) -> some View {
        modifier(ScaledFont(size: size, relativeTo: style, weight: weight, design: .serif))
    }

    /// SF Pro at `size`, scaling with Dynamic Type.
    public func sans(_ size: CGFloat, relativeTo style: Font.TextStyle = .body, weight: Font.Weight = .regular) -> some View {
        modifier(ScaledFont(size: size, relativeTo: style, weight: weight, design: .default))
    }
}
