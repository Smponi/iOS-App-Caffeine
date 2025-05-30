import XCTest
@testable import CaffeineTracker // Zugriff auf interne Typen, falls CaffeineCalculator nicht public ist

// Mock-Struktur für ConsumptionEntry, da die eigentliche Struktur in SwiftData liegt
// und hier für Tests einfacher zu handhaben ist.
struct MockConsumptionEntry {
    let caffeineMg: Int
    let timestamp: Date
}

// Erweitere CaffeineCalculator, um mit MockConsumptionEntry für Tests zu arbeiten,
// oder stelle sicher, dass die `ConsumptionEntry` Definition hier verfügbar ist.
// Für diesen Test gehen wir davon aus, dass `ConsumptionEntry` entweder public ist
// oder wir eine testbare Schnittstelle/Protokoll verwenden.
// Da wir direkten Zugriff auf ConsumptionEntry in der App haben (auch wenn es ein SwiftData Model ist),
// werden wir es hier direkt verwenden, aber mit dem Wissen, dass es für Tests evtl. gemockt werden müsste,
// wenn es Abhängigkeiten gäbe, die wir nicht in den Test ziehen wollen.
// Für die `totalCaffeineInBody` Methode in `CaffeineCalculator` muss `ConsumptionEntry` bekannt sein.
// Wenn `CaffeineTracker` das Hauptmodul ist, sollte dies funktionieren.

class CaffeineCalculatorTests: XCTestCase {
    let calculator = CaffeineCalculator() // Standardwerte ka=1.2, kel=0.14

    func testCaffeineAmount_singleDose_peakTime() {
        // Testet die Koffeinmenge zu einem Zeitpunkt, der nahe dem Peak liegt.
        // Der Peak ist nicht trivial exakt zu berechnen ohne Ableitung, aber wir erwarten einen signifikanten Wert.
        let dose = 100.0 // mg
        let timeHours = 1.0 // h
        let expectedAmount = dose * (1.2 / (1.2 - 0.14)) * (exp(-0.14 * timeHours) - exp(-1.2 * timeHours))
        let calculatedAmount = calculator.caffeineAmountInBody(doseMg: dose, timeHours: timeHours)
        XCTAssertEqual(calculatedAmount, expectedAmount, accuracy: 0.001, "Koffeinmenge nach 1h sollte korrekt berechnet werden.")
    }

    func testCaffeineAmount_singleDose_longAfterPeak() {
        // Testet die Koffeinmenge lange nach der Einnahme, wo sie deutlich abgebaut sein sollte.
        let dose = 100.0
        let timeHours = 10.0 // h
        let expectedAmount = dose * (1.2 / (1.2 - 0.14)) * (exp(-0.14 * timeHours) - exp(-1.2 * timeHours))
        let calculatedAmount = calculator.caffeineAmountInBody(doseMg: dose, timeHours: timeHours)
        XCTAssertEqual(calculatedAmount, expectedAmount, accuracy: 0.001, "Koffeinmenge nach 10h sollte korrekt berechnet werden.")
    }

    func testCaffeineAmount_zeroDose() {
        XCTAssertEqual(calculator.caffeineAmountInBody(doseMg: 0, timeHours: 5.0), 0.0, "Bei null Dosis sollte kein Koffein vorhanden sein.")
    }

    func testCaffeineAmount_negativeTime() {
        XCTAssertEqual(calculator.caffeineAmountInBody(doseMg: 100, timeHours: -1.0), 0.0, "Negative Zeit sollte zu null Koffein führen.")
    }

    func testCaffeineAmount_edgeCase_ka_equals_kel() {
        let specificCalculator = CaffeineCalculator(absorptionRateKa: 0.14, eliminationRateKel: 0.14)
        let dose = 100.0
        let timeHours = 1.0
        // Erwarteter Wert basierend auf der alternativen Formel: D * ka * t * exp(-ka*t)
        let expectedAmount = dose * 0.14 * timeHours * exp(-0.14 * timeHours)
        let calculatedAmount = specificCalculator.caffeineAmountInBody(doseMg: dose, timeHours: timeHours)
        XCTAssertEqual(calculatedAmount, expectedAmount, accuracy: 0.001, "Koffeinberechnung für ka=kel sollte die spezielle Formel verwenden.")
    }

    func testTotalCaffeine_noEntries() {
        let amount = calculator.totalCaffeineInBody(fromEntries: [], at: Date())
        XCTAssertEqual(amount, 0.0, "Keine Einträge sollten zu null Gesamtkoffein führen.")
    }

//    func testTotalCaffeine_singleEntry_now() {
//        let now = Date()
//        // Wir verwenden hier die tatsächliche ConsumptionEntry-Struktur.
//        // Stellen Sie sicher, dass das Projekt so konfiguriert ist, dass Tests darauf zugreifen können.
//        // Ggf. muss 'CaffeineTracker' als @testable import oder die Model-Definitionen 
//        // explizit dem Test-Target hinzugefügt werden.
//        let entry = ConsumptionEntry(timestamp: now, caffeineMg: 100)
//        let amount = calculator.totalCaffeineInBody(fromEntries: [entry], at: now)
//        // Zum Zeitpunkt t=0 ist e^(-kel*0) - e^(-ka*0) = 1 - 1 = 0. Daher sollte der Betrag 0 sein.
//        XCTAssertEqual(amount, 0.0, accuracy: 0.001, "Ein einzelner Eintrag genau jetzt sollte 0 Koffein ergeben (da t=0).")
//    }
//
//    func testTotalCaffeine_singleEntry_afterSomeTime() {
//        let now = Date()
//        let consumptionTime = now.addingTimeInterval(-2 * 3600) // Vor 2 Stunden
//        let entry = ConsumptionEntry(timestamp: consumptionTime, caffeineMg: 150)
//        
//        let expectedAmount = calculator.caffeineAmountInBody(doseMg: 150, timeHours: 2.0)
//        let amount = calculator.totalCaffeineInBody(fromEntries: [entry], at: now)
//        XCTAssertEqual(amount, expectedAmount, accuracy: 0.001, "Gesamtkoffein für einen Eintrag nach 2 Stunden.")
//    }
//
//    func testTotalCaffeine_multipleEntries() {
//        let now = Date()
//        let entry1Time = now.addingTimeInterval(-3 * 3600) // Vor 3 Stunden
//        let entry1 = ConsumptionEntry(timestamp: entry1Time, caffeineMg: 100)
//        let caffeine1 = calculator.caffeineAmountInBody(doseMg: 100, timeHours: 3.0)
//
//        let entry2Time = now.addingTimeInterval(-1 * 3600) // Vor 1 Stunde
//        let entry2 = ConsumptionEntry(timestamp: entry2Time, caffeineMg: 50)
//        let caffeine2 = calculator.caffeineAmountInBody(doseMg: 50, timeHours: 1.0)
//
//        let expectedTotalAmount = caffeine1 + caffeine2
//        let totalAmount = calculator.totalCaffeineInBody(fromEntries: [entry1, entry2], at: now)
//        XCTAssertEqual(totalAmount, expectedTotalAmount, accuracy: 0.001, "Gesamtkoffein für mehrere Einträge.")
//    }
//    
//    func testTotalCaffeine_entryInTheFuture() {
//        let now = Date()
//        let futureTime = now.addingTimeInterval(2 * 3600) // In 2 Stunden
//        let entry = ConsumptionEntry(timestamp: futureTime, caffeineMg: 100)
//        
//        let amount = calculator.totalCaffeineInBody(fromEntries: [entry], at: now)
//        // Einträge in der Zukunft sollten nicht zur aktuellen Koffeinmenge beitragen.
//        XCTAssertEqual(amount, 0.0, accuracy: 0.001, "Einträge in der Zukunft sollten ignoriert werden.")
//    }
}

// Damit `ConsumptionEntry` in Tests verwendet werden kann, falls es nicht im Haupt-Target ist
// oder nicht public ist und wir `@testable import` nicht verwenden können/wollen
// für dieses spezifische Struct (was bei SwiftData-Modellen der Fall sein kann bzgl. Initializern etc.).
// In diesem Fall haben wir `@testable import CaffeineTracker` verwendet, was den Zugriff ermöglichen sollte.
// Falls nicht, müsste man die Definition von ConsumptionEntry dem Test-Target hinzufügen oder mocken.

// Minimaldefinition von ConsumptionEntry, falls die oben nicht zugänglich ist.
// struct ConsumptionEntry: Hashable { // Minimal, um Tests zu kompilieren
//    var timestamp: Date
//    var caffeineMg: Int
//    // Fügen Sie andere notwendige Eigenschaften hinzu, wenn die Hauptdefinition nicht zugänglich ist
//} 
