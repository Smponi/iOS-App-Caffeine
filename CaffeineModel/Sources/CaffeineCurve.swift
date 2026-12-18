import Foundation

/// The caffeine model: linear absorption followed by exponential elimination.
///
/// For every intake *i* with amount *mgᵢ* and elapsed time *Δtᵢ*:
///
///     active(t) = Σ mgᵢ · min(1, Δtᵢ / 45 min) · 0.5^(Δtᵢ / halfLife)
///
/// Intakes that lie in the future relative to `t` (Δt ≤ 0) contribute nothing.
/// All arithmetic uses absolute time (`Date`), so midnight and daylight-saving
/// transitions have no effect on the result.
///
/// Reference: `docs/REDESIGN.md` § 7.
public struct CaffeineCurve: Hashable, Sendable {
    /// Duration of the linear absorption phase.
    public static let absorptionDuration: TimeInterval = 45 * 60
    /// The half-lives a person can choose from (3 h fast … 7 h slow).
    public static let halfLifeRange: ClosedRange<TimeInterval> = (3 * 3600)...(7 * 3600)
    /// Default half-life (5 h).
    public static let defaultHalfLife: TimeInterval = 5 * 3600

    /// Elimination half-life, always within ``halfLifeRange``.
    public let halfLife: TimeInterval

    public init(halfLife: TimeInterval = CaffeineCurve.defaultHalfLife) {
        guard halfLife.isFinite else {
            self.halfLife = Self.defaultHalfLife
            return
        }
        self.halfLife = min(max(halfLife, Self.halfLifeRange.lowerBound), Self.halfLifeRange.upperBound)
    }

    public init(halfLifeHours: Double) {
        self.init(halfLife: halfLifeHours * 3600)
    }

    /// Active caffeine contributed by a single intake at `date`.
    @inlinable
    public func contribution(of intake: Intake, at date: Date) -> Double {
        let elapsed = date.timeIntervalSince(intake.date)
        guard elapsed > 0, intake.milligrams > 0 else { return 0 }
        let absorbed = min(1, elapsed / Self.absorptionDuration)
        return intake.milligrams * absorbed * exp2(-elapsed / halfLife)
    }

    /// Total active caffeine at `date`.
    public func level(at date: Date, intakes: some Sequence<Intake>) -> Double {
        intakes.reduce(0) { $0 + contribution(of: $1, at: date) }
    }

    /// Caffeine that has been consumed but is still being absorbed ("im Anflug").
    ///
    /// Matches the design reference: the unabsorbed share `mg · (1 − Δt / 45 min)` of every
    /// intake consumed within the last 45 minutes. Future intakes are not counted.
    public func pending(at date: Date, intakes: some Sequence<Intake>) -> Double {
        intakes.reduce(0) { sum, intake in
            let elapsed = date.timeIntervalSince(intake.date)
            guard elapsed >= 0, elapsed < Self.absorptionDuration, intake.milligrams > 0 else { return sum }
            return sum + intake.milligrams * (1 - elapsed / Self.absorptionDuration)
        }
    }

    /// Evenly spaced samples of the curve, including both ends.
    public func samples(
        from start: Date,
        to end: Date,
        step: TimeInterval,
        intakes: [Intake]
    ) -> [CurvePoint] {
        guard end > start, step > 0 else { return [CurvePoint(date: start, level: level(at: start, intakes: intakes))] }
        let count = Int((end.timeIntervalSince(start) / step).rounded(.up))
        var points: [CurvePoint] = []
        points.reserveCapacity(count + 1)
        for index in 0...count {
            let date = min(start.addingTimeInterval(Double(index) * step), end)
            points.append(CurvePoint(date: date, level: level(at: date, intakes: intakes)))
        }
        return points
    }

    /// The moment after which every intake is past its absorption phase. From then on the
    /// curve can only fall (sum of decaying exponentials), which the forecast relies on.
    func settledDate(after date: Date, intakes: some Sequence<Intake>) -> Date {
        intakes.reduce(date) { latest, intake in
            guard intake.milligrams > 0 else { return latest }
            return max(latest, intake.date.addingTimeInterval(Self.absorptionDuration))
        }
    }
}

/// A sampled point of the caffeine curve.
public struct CurvePoint: Hashable, Sendable {
    public var date: Date
    public var level: Double

    public init(date: Date, level: Double) {
        self.date = date
        self.level = level
    }
}
