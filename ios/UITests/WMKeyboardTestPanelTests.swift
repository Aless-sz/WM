import CoreGraphics
import XCTest

final class WMKeyboardTestPanelTests: XCTestCase {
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
        normal.typeText("azul")
        XCTAssertTrue((normal.value as? String)?.localizedCaseInsensitiveContains("azul") == true)

        let secure = app.secureTextFields["wm.test.secure"]
        reveal(secure, in: app)
        let secureEmpty = secure.value as? String
        secure.tap()
        secure.typeText("falso423")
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
