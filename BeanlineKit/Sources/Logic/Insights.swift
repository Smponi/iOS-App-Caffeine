import CaffeineModel
import Foundation

/// What caffeine does to the person's sleep, from their own data (REDESIGN § 5.7, § 8.7).
public enum Insights {
    /// Nights with sleep data needed before Beanline says anything about sleep (~2 weeks).
    public static let minimumNights = 14
}
