import CoreGraphics
import XCTest

// Host-only checks precede the system keyboard test in the serial scheme.
final class WMAlessHostPanelTests: XCTestCase {
    func testScratchPanelTypesMasksAndClearsDummyInput() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launch()

        let open = app.descendants(matching: .any).matching(identifier: "wm.open-keyboard-test").firstMatch
        XCTAssertTrue(open.waitForExistence(timeout: 8))
        open.tap()
        XCTAssertTrue(app.navigationBars["Probar escritura"].waitForExistence(timeout: 8))

        let normal = app.descendants(matching: .any).matching(identifier: "wm.test.text").firstMatch
        XCTAssertTrue(normal.waitForExistence(timeout: 8))
        let normalEmpty = normal.value as? String
        normal.tap()
        // This host-only check must not silently type into the system emoji panel.
        let keyboard = app.keyboards.firstMatch
        XCTAssertTrue(keyboard.waitForExistence(timeout: 8), "Expected the system keyboard in the host-only test")
        for name in ["a", "z", "u", "l"] {
            let key = keyboard.keys.matching(NSPredicate(format: "label ==[c] %@", name)).firstMatch
            XCTAssertTrue(key.waitForExistence(timeout: 4), "System QWERTY key not available: \(name)")
            key.tap()
        }
        let typed = XCTNSPredicateExpectation(predicate: NSPredicate(format: "value ==[c] %@", "azul"), object: normal)
        _ = XCTWaiter.wait(for: [typed], timeout: 10)
        // AX snapshots may arrive after the waiter's last poll on a loaded runner.
        // Assert the final value, not the waiter's scheduling.
        let actual = normal.value as? String
        XCTAssertEqual(actual?.lowercased(), "azul", "Host AX value: \(String(describing: actual))")

        let secure = app.secureTextFields["wm.test.secure"]
        reveal(secure, in: app)
        let secureEmpty = secure.value as? String
        secure.tap()
        secure.typeText("falso423")
        let changed = XCTNSPredicateExpectation(predicate: NSPredicate(format: "value != %@", secureEmpty ?? ""), object: secure)
        XCTAssertEqual(XCTWaiter.wait(for: [changed], timeout: 5), .completed)
        XCTAssertFalse((secure.value as? String)?.contains("falso423") == true)

        let clear = app.buttons["wm.test.clear"]
        reveal(clear, in: app)
        clear.tap()
        reveal(normal, in: app, upward: false)
        XCTAssertEqual(normal.value as? String, normalEmpty)
        reveal(secure, in: app)
        XCTAssertEqual(secure.value as? String, secureEmpty)
    }

    func testPrivacyAndAboutScreensCanBeOpened() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launch()
        let privacy = app.descendants(matching: .any).matching(identifier: "wm.open-privacy").firstMatch
        reveal(privacy, in: app)
        privacy.tap()
        let privacyBar = app.navigationBars["Privacidad"]
        XCTAssertTrue(privacyBar.waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["No solicita acceso completo"].exists)
        privacyBar.buttons.firstMatch.tap()

        let about = app.descendants(matching: .any).matching(identifier: "wm.open-about").firstMatch
        reveal(about, in: app)
        about.tap()
        XCTAssertTrue(app.navigationBars["Acerca de"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Port de WM Keyboard de Wasi Master (MIT)."].exists)
    }

    private func reveal(_ element: XCUIElement, in app: XCUIApplication,
                        upward: Bool = true, file: StaticString = #filePath, line: UInt = #line) {
        let low = app.coordinate(withNormalizedOffset: CGVector(dx: 0.53, dy: 0.49))
        let high = app.coordinate(withNormalizedOffset: CGVector(dx: 0.53, dy: 0.29))
        for _ in 0..<9 {
            if element.exists && element.isHittable { return }
            if upward { low.press(forDuration: 0.05, thenDragTo: high) }
            else { high.press(forDuration: 0.05, thenDragTo: low) }
        }
        XCTAssertTrue(element.exists && element.isHittable, "Unable to reveal \(element.identifier)", file: file, line: line)
    }
}
