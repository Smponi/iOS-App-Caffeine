import Foundation

class CaffeineCalculator {
    // Konstanten für das Koffein-Modell
    private let absorptionRateKa: Double // h^-1
    private let eliminationRateKel: Double // h^-1

    init(absorptionRateKa: Double = 1.2, eliminationRateKel: Double = 0.14) {
        self.absorptionRateKa = absorptionRateKa
        self.eliminationRateKel = eliminationRateKel
    }

    /// Berechnet die Koffeinmenge im Blut zu einem bestimmten Zeitpunkt nach der Einnahme.
    /// - Parameters:
    ///   - doseMg: Die eingenommene Dosis in Milligramm.
    ///   - timeHours: Die Zeit seit der Einnahme in Stunden.
    /// - Returns: Die geschätzte Koffeinmenge im Blut in Milligramm.
    func caffeineAmountInBody(doseMg: Double, timeHours: Double) -> Double {
        guard doseMg > 0 else { return 0 }
        guard timeHours >= 0 else { return 0 } // Zeit kann nicht negativ sein

        // A(t) = D * (ka / (ka - kel)) * (e^(-kel*t) - e^(-ka*t))
        if absorptionRateKa == eliminationRateKel {
            // Sonderfall: Wenn ka und kel gleich sind, um eine Division durch Null zu vermeiden.
            // Dies ist pharmakokinetisch unwahrscheinlich für dieses Modell, aber mathematisch eine Absicherung.
            // Die Formel vereinfacht sich zu A(t) = D * ka * t * e^(-ka*t)
            // Diese Vereinfachung ist spezifisch und muss ggf. validiert werden für das Koffeinmodell.
            // Für dieses spezifische Modell wird angenommen, dass ka != kel.
            // Wenn sie sehr nahe beieinander liegen, kann es zu numerischer Instabilität kommen.
            // Da die Konstanten fest sind und sich unterscheiden, ist dies hier primär eine theoretische Absicherung.
            // In der Praxis würde man erwarten, dass ka > kel.
            // Wenn ka und kel identisch sind, wäre die ursprüngliche Formel nicht definiert.
            // Eine typische alternative Behandlung für ka=kel wäre D * ka * t * exp(-ka*t)
             print("Warnung: Absorptionsrate (ka) und Eliminationsrate (kel) sind gleich. Das Modell ist für diesen Fall möglicherweise nicht optimal.")
             return doseMg * absorptionRateKa * timeHours * exp(-absorptionRateKa * timeHours)
        }
        
        let factor = absorptionRateKa / (absorptionRateKa - eliminationRateKel)
        let amount = doseMg * factor * (exp(-eliminationRateKel * timeHours) - exp(-absorptionRateKa * timeHours))
        
        // Sicherstellen, dass das Ergebnis nicht negativ wird aufgrund von Fließkomma-Ungenauigkeiten bei sehr kleinen Werten.
        return max(0, amount)
    }

    /// Berechnet die verbleibende Koffeinmenge für eine Liste von Konsumeinträgen zu einem bestimmten Zeitpunkt.
    /// - Parameters:
    ///   - entries: Eine Liste von `ConsumptionEntry`-Objekten.
    ///   - currentTime: Der aktuelle Zeitpunkt, für den die Berechnung durchgeführt werden soll.
    /// - Returns: Die geschätzte gesamte Koffeinmenge im Körper.
    func totalCaffeineInBody(fromEntries entries: [ConsumptionEntry], at currentTime: Date) -> Double {
        entries.reduce(0.0) { total, entry in
            let timeSinceConsumptionHours = currentTime.timeIntervalSince(entry.timestamp) / 3600.0 // Umrechnung von Sekunden in Stunden
            if timeSinceConsumptionHours >= 0 {
                return total + caffeineAmountInBody(doseMg: Double(entry.caffeineMg), timeHours: timeSinceConsumptionHours)
            }
            return total
        }
    }
} 