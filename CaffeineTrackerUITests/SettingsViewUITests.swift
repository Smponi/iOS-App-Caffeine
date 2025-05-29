import XCTest

final class SettingsViewUITests: XCTestCase {

    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launch()
    }

    func testDailyLimitAdjustment() throws {
        // Navigate to Settings
        app.tabBars.buttons["Einstellungen"].tap()

        // Locate the daily limit TextField and buttons
        // Note: Accessibility identifiers might be needed for more robust selection.
        // For now, we'll assume they are identifiable by their content or order.

        let dailyLimitTextField = app.textFields.element
        let initialValueString = dailyLimitTextField.value as? String ?? "0"
        var currentLimit = Int(initialValueString) ?? 0

        let incrementButton = app.buttons["plus.circle"] // Or a more specific identifier
        let decrementButton = app.buttons["minus.circle"] // Or a more specific identifier
        
        // Test incrementing
        let initialLimitForIncrementTest = currentLimit
        incrementButton.tap()
        // After tapping increment, the value in the TextField should have increased by 50
        // We need to re-fetch the TextField to get its updated value.
        // A small delay might be necessary if the UI update is not instantaneous.
        // However, XCTest usually handles this well.
        var updatedLimit = Int(app.textFields.element.value as? String ?? "0") ?? 0
        XCTAssertEqual(updatedLimit, initialLimitForIncrementTest + 50, "Daily limit should increase by 50 after tapping '+'")
        currentLimit = updatedLimit

        // Test decrementing
        let initialLimitForDecrementTest = currentLimit
        decrementButton.tap()
        // After tapping decrement, the value in the TextField should have decreased by 50
        updatedLimit = Int(app.textFields.element.value as? String ?? "0") ?? 0
        XCTAssertEqual(updatedLimit, initialLimitForDecrementTest - 50, "Daily limit should decrease by 50 after tapping '-'")
        currentLimit = updatedLimit


        // Test direct text input (if possible and makes sense for the control)
        // This part is a bit tricky as direct text input to a TextField bound to a Formatter
        // might behave differently in tests. We'll try a simple case.
        dailyLimitTextField.tap() // Ensure it has focus
        // Clear existing text. How to do this reliably can vary.
        // One common way is to tap the clear button if it exists, or type backspaces.
        // For simplicity, let's assume we can select all and type.
        // This might require specific accessibility setup on the TextField.
        
        // Let's try to delete the existing text by typing backspaces
        if let currentValueString = dailyLimitTextField.value as? String {
            let deleteString = String(repeating: XCUIKeyboardKey.delete.rawValue, count: currentValueString.count)
            dailyLimitTextField.typeText(deleteString)
        }

        dailyLimitTextField.typeText("300")
        // It's good practice to dismiss the keyboard if it appeared
        if app.keyboards.buttons["Done"].exists { // Or "Return", "Fertig", etc.
            app.keyboards.buttons["Done"].tap()
        } else {
            // As a fallback, sometimes tapping outside the textfield helps.
            // This is less reliable.
            app.staticTexts["Tageslimit"].tap() // Tap on a static element to resign focus
        }


        // Re-fetch and assert the value after direct input
        // A small delay might be needed for the UI to update after text input and keyboard dismissal
        // Forcing a short wait can sometimes help, though it's not ideal.
        // Thread.sleep(forTimeInterval: 0.5) // Use sparingly and with caution

        let finalLimitString = app.textFields.element.value as? String ?? "0"
        let finalList = Int(finalLimitString) ?? 0
        XCTAssertEqual(finalList, 300, "Daily limit should be 300 after direct text input.")
    }

    // Helper to ensure we are on the settings tab if tests are run individually or out of order
    private func navigateToSettingsIfNeeded() {
        // This is a simplified check. A more robust way would be to check
        // the existence of a unique element on the settings screen.
        if !app.navigationBars["Einstellungen"].exists {
             if app.tabBars.buttons["Einstellungen"].exists {
                app.tabBars.buttons["Einstellungen"].tap()
            } else {
                XCTFail("Could not find settings tab bar button.")
            }
        }
    }


    override func tearDownWithError() throws {
        app = nil
        super.tearDown()
    }
}

extension XCUIApplication {
    func setDailyLimit(_ limit: Int) {
        // This is a conceptual helper. Actual implementation might vary based on UI structure.
        // Ensure you are on the settings view first.
        // (Assumes a function like navigateToSettingsIfNeeded() has been called or is part of this)

        let dailyLimitTextField = textFields.element // Adjust selector if needed

        // Clear current text
        if let currentValue = dailyLimitTextField.value as? String {
            let deleteString = String(repeating: XCUIKeyboardKey.delete.rawValue, count: currentValue.count)
            dailyLimitTextField.typeText(deleteString)
        }
        
        dailyLimitTextField.typeText('''\(limit)''')

        // Dismiss keyboard if present
        if keyboards.buttons["Done"].exists { // Or "Return", "Fertig" etc.
            keyboards.buttons["Done"].tap()
        } else {
            // Fallback: tap a static element to dismiss keyboard
            staticTexts["Tageslimit"].tap() 
        }
    }
} 