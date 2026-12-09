import CoreGraphics
import XCTest

final class WMKeyboardExtensionTests: XCTestCase {
    func testActivatedExtensionWritingAndPrivacy() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launch()
        try enableKeyboardInSettings()
        app.activate()
        let open = element("wm.open-keyboard-test", in: app)
        XCTAssertTrue(open.waitForExistence(timeout: 8))
        open.tap()

        let editor = element("wm.test.text", in: app)
        XCTAssertTrue(editor.waitForExistence(timeout: 8))
        editor.tap()
        try selectWMAless(in: app)

        try keys("ñ", in: app)
        assertValue("ñ", editor)
        snapshot("LIGHT", activity: "Custom ñ key inserted Spanish character")
        action("delete", in: app).tap()

        try option("Sugerencias locales: no", changeTo: "Sugerencias locales: sí", in: app)
        try keys("graci", in: app)
        assertValue("graci", editor)
        let completion = button("wm.k.suggestion.gracias", in: app)
        XCTAssertTrue(completion.waitForExistence(timeout: 5), "Real completion missing with Rust enabled")
        snapshot("SUGGESTION", activity: "Rust completion visible above the custom keys")
        completion.tap()
        assertValue("gracias ", editor)
        erase(8, in: app)

        try keys("gracais", in: app)
        action("space", in: app).tap()
        assertValue("gracais ", editor)
        erase(8, in: app)
        try option("Corregir al pulsar espacio: no", changeTo: "Corregir al pulsar espacio: sí", in: app)
        try keys("gracais", in: app)
        assertValue("gracais", editor)
        action("space", in: app).tap()
        assertValue("gracias ", editor)
        erase(8, in: app)
        try keys("graicas", in: app)
        action("space", in: app).tap()
        assertValue("graicas ", editor)
        erase(8, in: app)
        try keys("mundo", in: app)
        action("space", in: app).tap()
        assertValue("mundo ", editor)

        let settings = button("wm.k.settings", in: app)
        settings.tap()
        for _ in 0..<3 {
            if app.buttons["Tema: oscuro"].exists { break }
            let theme = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Tema:")).firstMatch
            XCTAssertTrue(theme.waitForExistence(timeout: 3))
            theme.tap()
        }
        XCTAssertTrue(app.buttons["Tema: oscuro"].exists)
        button("wm.k.done", in: app).tap()
        XCTAssertTrue(button("wm.k.hide", in: app).exists)
        snapshot("DARK", activity: "Custom keyboard with dark theme selected")

        // Drag downward through the keyboard. A tap on the close control is not a gesture test.
        let start = button("wm.k.settings", in: app).coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        let finish = action("space", in: app).coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        start.press(forDuration: 0.02, thenDragTo: finish, withVelocity: .fast, thenHoldForDuration: 0)
        assertMissing(button("wm.k.hide", in: app), "Swipe did not dismiss the extension")

        let url = element("wm.test.url", in: app)
        try reveal(url, in: app)
        url.tap()
        try selectWMAless(in: app)
        try keys("gracais", in: app)
        assertValue("gracais", url)
        XCTAssertFalse(app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "wm.k.suggestion.")).firstMatch.exists)
        action("space", in: app).tap()
        assertValue("gracais ", url)
        snapshot("URL", activity: "Specialized field leaves the typo unchanged")
        button("wm.k.hide", in: app).tap()

        let email = element("wm.test.email", in: app)
        try reveal(email, in: app)
        email.tap()
        try selectWMAless(in: app)
        try keys("gracais", in: app)
        XCTAssertFalse(app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "wm.k.suggestion.")).firstMatch.exists)
        assertValue("gracais", email)
        button("wm.k.hide", in: app).tap()

        let secure = app.secureTextFields["wm.test.secure"].firstMatch
        try reveal(secure, in: app)
        secure.tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 5), "Expected system keyboard in secure field")
        assertMissing(button("wm.k.hide", in: app), "Custom keyboard is not allowed in secure fields")
        secure.typeText("falso423")
        XCTAssertFalse((secure.value as? String)?.contains("falso423") == true)
        print("WM VERIFIED: enabled custom keyboard, actual ñ tap, Rust completion, unique and ambiguous autocorrect, known word, theme switch, swipe, URL, email and secure field.")
    }

    private func element(_ id: String, in app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: id).firstMatch
    }

    private func button(_ id: String, in app: XCUIApplication) -> XCUIElement {
        app.buttons[id].firstMatch
    }

    private func action(_ name: String, in app: XCUIApplication) -> XCUIElement {
        let key = button("wm.k.action." + name, in: app)
        XCTAssertTrue(key.waitForExistence(timeout: 3), "Missing custom key: \(name)")
        return key
    }

    private func erase(_ count: Int, in app: XCUIApplication) {
        for _ in 0..<count { action("delete", in: app).tap() }
    }

    private func keys(_ word: String, in app: XCUIApplication) throws {
        for char in word {
            let key = button("wm.k.letter." + String(char), in: app)
            XCTAssertTrue(key.waitForExistence(timeout: 3), "Missing custom letter: \(char)")
            key.tap()
        }
    }

    private func option(_ before: String, changeTo after: String, in app: XCUIApplication) throws {
        button("wm.k.settings", in: app).tap()
        let choice = app.buttons[before].firstMatch
        try reveal(choice, in: app, withinKeyboard: true)
        choice.tap()
        XCTAssertTrue(app.buttons[after].firstMatch.waitForExistence(timeout: 4))
        button("wm.k.done", in: app).tap()
    }

    private func reveal(_ item: XCUIElement, in app: XCUIApplication, withinKeyboard: Bool = false) throws {
        let low = app.coordinate(withNormalizedOffset: CGVector(dx: 0.52, dy: withinKeyboard ? 0.90 : 0.73))
        let high = app.coordinate(withNormalizedOffset: CGVector(dx: 0.52, dy: withinKeyboard ? 0.70 : 0.37))
        for _ in 0..<7 {
            if item.exists && item.isHittable { return }
            low.press(forDuration: 0.05, thenDragTo: high)
        }
        if !withinKeyboard {
            for _ in 0..<5 {
                if item.exists && item.isHittable { return }
                high.press(forDuration: 0.05, thenDragTo: low)
            }
        }
        _ = try XCTUnwrap(nil as XCUIElement?, "Could not reveal \(item.identifier)")
    }

    private func assertValue(_ value: String, _ field: XCUIElement, file: StaticString = #filePath, line: UInt = #line) {
        let wait = XCTNSPredicateExpectation(predicate: NSPredicate(format: "value == %@", value), object: field)
        XCTAssertEqual(XCTWaiter.wait(for: [wait], timeout: 5), .completed, "Expected \(String(reflecting: value)); observed \(String(reflecting: field.value as? String))", file: file, line: line)
    }

    private func assertMissing(_ element: XCUIElement, _ message: String) {
        let wait = XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == false OR hittable == false"), object: element)
        XCTAssertEqual(XCTWaiter.wait(for: [wait], timeout: 5), .completed, message)
    }

    private func snapshot(_ name: String, activity: String) {
        XCTContext.runActivity(named: activity) { step in
            let evidence = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
            evidence.name = "WM_EVIDENCE_" + name
            evidence.lifetime = .keepAlways
            step.add(evidence)
        }
    }

    private func enableKeyboardInSettings() throws {
        let settings = XCUIApplication(bundleIdentifier: "com.apple.Preferences")
        settings.launch()
        XCTAssertTrue(settings.wait(for: .runningForeground, timeout: 10))
        func row(_ predicate: NSPredicate) -> XCUIElement? {
            for query in [settings.cells, settings.buttons, settings.staticTexts] {
                let element = query.matching(predicate).firstMatch
                if element.exists && element.isHittable { return element }
            }
            return nil
        }
        func show(_ predicate: NSPredicate, _ name: String) throws -> XCUIElement {
            for _ in 0..<8 {
                if let visible = row(predicate) { return visible }
                settings.swipeUp()
            }
            print(settings.debugDescription)
            return try XCTUnwrap(nil as XCUIElement?, "Settings did not show \(name)")
        }
        let general = NSPredicate(format: "label IN %@", ["General"])
        let keyboard = NSPredicate(format: "label IN %@", ["Keyboard", "Teclado"])
        let list = NSPredicate(format: "label BEGINSWITH[c] %@ OR label BEGINSWITH[c] %@", "Keyboards", "Teclados")
        let add = NSPredicate(format: "label BEGINSWITH[c] %@ OR label BEGINSWITH[c] %@", "Add New Keyboard", "Añadir nuevo teclado")
        let wm = NSPredicate(format: "label MATCHES[c] %@", ".*WM[- –—]Aless.*")
        try show(general, "General").tap()
        try show(keyboard, "Keyboard").tap()
        try show(list, "Keyboards").tap()
        if row(wm) == nil {
            try show(add, "Add New Keyboard").tap()
            try show(wm, "WM-Aless entry").tap()
        }
        _ = try show(wm, "enabled WM-Aless")
        print("WM VERIFIED: WM-Aless visible in system keyboard list; Full Access not enabled.")
    }

    private func selectWMAless(in app: XCUIApplication) throws {
        let marker = button("wm.k.hide", in: app)
        if marker.waitForExistence(timeout: 3), marker.isHittable { return }
        let names = NSPredicate(format: "label IN %@ OR identifier IN %@",
                                ["Next keyboard", "Next Keyboard", "Switch Keyboard", "Globe", "Cambiar teclado"],
                                ["Next keyboard", "Next Keyboard", "Next"])
        for _ in 0..<6 {
            let candidates = [app.keyboards.buttons.matching(names).firstMatch,
                              app.keyboards.keys.matching(names).firstMatch,
                              app.buttons.matching(names).firstMatch]
            guard let globe = candidates.first(where: { $0.exists && $0.isHittable }) else { break }
            globe.tap()
            if marker.waitForExistence(timeout: 2), marker.isHittable { return }
        }
        print(app.debugDescription)
        _ = try XCTUnwrap(nil as XCUIElement?, "Unable to select real WM-Aless using the system Globe")
    }
}
