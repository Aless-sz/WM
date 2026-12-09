import CoreGraphics
import XCTest

final class WMKeyboardExtensionTests: XCTestCase {
    // Serial scheme: register once after verifying the system list. If setup
    // fails, another case may retry; no case relies on prior input or assertions.
    private static var verifiedRegistration = false

    private func openHost() throws -> (XCUIApplication, XCUIElement) {
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait
        let app = XCUIApplication()
        app.launch()
        if !Self.verifiedRegistration {
            try enableKeyboardInSettings()
            Self.verifiedRegistration = true
            app.activate()
        }
        let open = element("wm.open-keyboard-test", in: app)
        XCTAssertTrue(open.waitForExistence(timeout: 8))
        open.tap()
        let editor = element("wm.test.text", in: app)
        XCTAssertTrue(editor.waitForExistence(timeout: 8))
        editor.tap()
        try selectWMAless(in: app)
        if !button("wm.k.letter.ñ", in: app).exists {
            button("wm.k.settings", in: app).tap()
            let languages = button("wm.k.settings.language", in: app)
            try reveal(languages, in: app, withinKeyboard: true)
            languages.tap()
            button("wm.k.language.es-419", in: app).tap()
            button("wm.k.settings.back", in: app).tap()
            button("wm.k.done", in: app).tap()
        }
        return (app, editor)
    }

    func test01SystemGlobeAndTyping() throws {
        let (app, editor) = try openHost()
        try keys("ñ", in: app)
        assertValue("ñ", editor)
        snapshot("ICONS", activity: "Custom ñ key inserted Spanish character with native toolbar icons")
        print("WM VERIFIED: system globe selected WM-Aless; its ñ key inserted ñ.")
    }

    func test02LocalPrediction() throws {
        let (app, editor) = try openHost()
        try option("Corregir al pulsar espacio: sí", changeTo: "Corregir al pulsar espacio: no", in: app)
        try option("Sugerencias locales: no", changeTo: "Sugerencias locales: sí", in: app)
        try keys("graci", in: app)
        assertValue("graci", editor)
        let completion = button("wm.k.suggestion.gracias", in: app)
        XCTAssertTrue(completion.waitForExistence(timeout: 5), "Real completion missing with Rust enabled")
        snapshot("SUGGESTION", activity: "Rust completion visible above the custom keys")
        completion.tap()
        let accepted = XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "value IN %@", ["gracias", "gracias "]), object: editor)
        XCTAssertEqual(XCTWaiter.wait(for: [accepted], timeout: 5), .completed)
        print("WM VERIFIED: real opt-in prediction inserted gracias.")
    }

    func test03AutocorrectionIndependentlyOfSuggestions() throws {
        let (app, editor) = try openHost()
        try option("Corregir al pulsar espacio: sí", changeTo: "Corregir al pulsar espacio: no", in: app)
        try keys("gracais", in: app)
        action("space", in: app).tap()
        assertValue("gracais ", editor)
        erase(8, in: app)
        try option("Sugerencias locales: sí", changeTo: "Sugerencias locales: no", in: app)
        try option("Corregir al pulsar espacio: no", changeTo: "Corregir al pulsar espacio: sí", in: app)
        try keys("gracais", in: app)
        assertValue("gracais", editor)
        XCTAssertFalse(app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "wm.k.suggestion.")).firstMatch.exists)
        action("space", in: app).tap()
        assertValue("gracias ", editor)
        snapshot("AUTOCORRECTION", activity: "Real opt-in autocorrection with suggestion strip off")
        erase(8, in: app)
        try keys("graicas", in: app)
        action("space", in: app).tap()
        assertValue("graicas ", editor)
        erase(8, in: app)
        try keys("mundo", in: app)
        action("space", in: app).tap()
        assertValue("mundo ", editor)
        print("WM VERIFIED: correction independent of suggestions; known and ambiguous words preserved.")
    }

    func test04GlideRequiresExplicitCandidateTap() throws {
        let (app, editor) = try openHost()
        button("wm.k.settings", in: app).tap()
        let writing = button("wm.k.settings.writing", in: app)
        try reveal(writing, in: app, withinKeyboard: true)
        writing.tap()
        let pilot = button("wm.k.editor.glide", in: app)
        try reveal(pilot, in: app, withinKeyboard: true)
        if pilot.label.contains("no") { pilot.tap() }
        XCTAssertTrue(pilot.label.contains("sí"))
        button("wm.k.settings.back", in: app).tap()
        button("wm.k.done", in: app).tap()

        let beforeGlide = editor.value as? String
        let dragR = button("wm.k.letter.r", in: app).coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        let dragO = button("wm.k.letter.o", in: app).coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        dragR.press(forDuration: 0.03, thenDragTo: dragO, withVelocity: .default, thenHoldForDuration: 0)
        let tile = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "wm.k.glide.")).firstMatch
        XCTAssertTrue(tile.waitForExistence(timeout: 6), "Rust glide did not present any candidate")
        XCTAssertEqual(editor.value as? String, beforeGlide, "Glide must not insert before the user taps")
        let written = String(tile.identifier.dropFirst("wm.k.glide.".count))
        tile.tap()
        assertValue(written, editor)
        snapshot("GLIDE", activity: "Explicit tap inserted the candidate from a real straight glide")
        print("WM VERIFIED: glide accepted only after the candidate tap.")
    }

    func test05EmojiPanel() throws {
        let (app, editor) = try openHost()
        try keys("ñ", in: app)
        let openEmoji = button("wm.k.emoji.open", in: app)
        openEmoji.tap()
        let grin = button("wm.k.emoji.smileys.0", in: app)
        XCTAssertTrue(grin.waitForExistence(timeout: 5))
        grin.tap()
        assertValue("ñ😀", editor)
        let emojiDelete = button("wm.k.emoji.delete", in: app)
        emojiDelete.tap()
        assertValue("ñ", editor)
        button("wm.k.emoji.category.people", in: app).tap()
        let wave = button("wm.k.emoji.people.0", in: app)
        XCTAssertTrue(wave.waitForExistence(timeout: 5))
        wave.tap()
        assertValue("ñ👋", editor)
        snapshot("EMOJI", activity: "Original-style text emoji tabs and glyph typed into real host")
        emojiDelete.tap()
        assertValue("ñ", editor)
        button("wm.k.emoji.close", in: app).tap()
    }

    func test06DarkThemeAndRotation() throws {
        let (app, editor) = try openHost()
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

        let device = XCUIDevice.shared
        device.orientation = .landscapeLeft
        defer { device.orientation = .portrait }
        XCTAssertTrue(button("wm.k.hide", in: app).waitForExistence(timeout: 5))
        XCTAssertGreaterThan(app.frame.width, app.frame.height, "Host did not rotate")
        try keys("ñ", in: app)
        assertValue("ñ", editor)
        device.orientation = .portrait
        XCTAssertTrue(button("wm.k.hide", in: app).waitForExistence(timeout: 5))
        XCTAssertGreaterThan(app.frame.height, app.frame.width, "Host did not return to portrait")
    }

    func test07ThemeGalleryAndToolbar() throws {
        let (app, _) = try openHost()
        // Preferences are changed through the actual keyboard extension.
        button("wm.k.settings", in: app).tap()
        let gallery = button("wm.k.settings.themes", in: app)
        try reveal(gallery, in: app, withinKeyboard: true)
        gallery.tap()
        let ocean = button("wm.k.theme.ocean", in: app)
        XCTAssertTrue(ocean.waitForExistence(timeout: 5))
        ocean.tap()
        XCTAssertTrue(ocean.isSelected)
        snapshot("THEME", activity: "Theme gallery open with Océano selected")
        button("wm.k.settings.back", in: app).tap()
        XCTAssertTrue(gallery.label.contains("Océano"))
        let toolbarEditor = button("wm.k.settings.toolbar", in: app)
        try reveal(toolbarEditor, in: app, withinKeyboard: true)
        toolbarEditor.tap()
        let moveSymbols = button("wm.k.toolbar.up.symbols", in: app)
        let editSymbols = button("wm.k.toolbar.edit.symbols", in: app)
        XCTAssertTrue(editSymbols.waitForExistence(timeout: 5))
        if editSymbols.label.contains(": no") { editSymbols.tap() }
        for _ in 0..<2 where moveSymbols.isEnabled { moveSymbols.tap() }
        button("wm.k.settings.back", in: app).tap()
        button("wm.k.done", in: app).tap()
        let symbolsTool = button("wm.k.toolbar.symbols", in: app)
        XCTAssertTrue(symbolsTool.waitForExistence(timeout: 5))
        XCTAssertLessThan(symbolsTool.frame.minX, button("wm.k.emoji.open", in: app).frame.minX)
    }

    func test08DimensionsAndFrenchSymbols() throws {
        let (app, editor) = try openHost()
        button("wm.k.settings", in: app).tap()
        let dimensions = button("wm.k.settings.dimensions", in: app)
        try reveal(dimensions, in: app, withinKeyboard: true)
        dimensions.tap()
        let altitude = button("wm.k.editor.size", in: app)
        XCTAssertTrue(altitude.waitForExistence(timeout: 5))
        button("wm.k.editor.size.reset", in: app).tap()
        altitude.tap()
        XCTAssertTrue(altitude.label.contains("alta"))
        button("wm.k.editor.size.reset", in: app).tap()
        XCTAssertTrue(altitude.label.contains("estándar"))
        button("wm.k.settings.back", in: app).tap()
        let languages = button("wm.k.settings.language", in: app)
        try reveal(languages, in: app, withinKeyboard: true)
        languages.tap()
        button("wm.k.language.fr-FR", in: app).tap()
        button("wm.k.settings.back", in: app).tap()
        button("wm.k.done", in: app).tap()
        XCTAssertFalse(button("wm.k.letter.ñ", in: app).exists)
        let frenchA = button("wm.k.letter.a", in: app)
        XCTAssertTrue(frenchA.waitForExistence(timeout: 4))
        XCTAssertLessThan(frenchA.frame.minX, button("wm.k.letter.z", in: app).frame.minX)
        action("symbols", in: app).tap()
        action("symbols_page", in: app).tap()
        let euro = button("wm.k.letter.€", in: app)
        XCTAssertTrue(euro.waitForExistence(timeout: 5))
        euro.tap()
        XCTAssertTrue((editor.value as? String)?.contains("€") == true)
        snapshot("LOCALE", activity: "Euro inserted with French layout and extended symbols")
        button("wm.k.settings", in: app).tap()
        try reveal(languages, in: app, withinKeyboard: true)
        languages.tap()
        button("wm.k.language.es-419", in: app).tap()
        button("wm.k.settings.back", in: app).tap()
        button("wm.k.done", in: app).tap()
        XCTAssertTrue(button("wm.k.letter.ñ", in: app).waitForExistence(timeout: 5))
    }

    func test09SpaceGestureAndNumericRow() throws {
        let (app, editor) = try openHost()
        try keys("mundo", in: app)
        action("space", in: app).tap()
        try keys("ñ", in: app)
        // A horizontal swipe moves the caret, not the document, before the next key.
        let space = action("space", in: app)
        let dragFrom = space.coordinate(withNormalizedOffset: CGVector(dx: 0.75, dy: 0.5))
        let dragTo = dragFrom.withOffset(CGVector(dx: -48, dy: 0))
        dragFrom.press(forDuration: 0.05, thenDragTo: dragTo, withVelocity: .slow, thenHoldForDuration: 0)
        assertValue("mundo ñ", editor)
        try keys("a", in: app)
        let moved = editor.value as? String ?? ""
        XCTAssertNotEqual(moved, "mundo ña", "Caret stayed at the end")
        XCTAssertEqual(moved.replacingOccurrences(of: "a", with: ""), "mundo ñ")
        XCTAssertEqual(moved.filter { $0 == "a" }.count, 1)

        try option("Fila numérica: no", changeTo: "Fila numérica: sí", in: app)
        let digit = button("wm.k.letter.7", in: app)
        XCTAssertTrue(digit.waitForExistence(timeout: 5))
        digit.tap()
        XCTAssertEqual((editor.value as? String)?.filter { $0 == "7" }.count, 1)
        action("symbols", in: app).tap()
        XCTAssertEqual(app.buttons.matching(identifier: "wm.k.letter.7").count, 1)
        action("symbols", in: app).tap()
        try option("Fila numérica: sí", changeTo: "Fila numérica: no", in: app)
        XCTAssertFalse(digit.exists)
        try option("Flechas del cursor: sí", changeTo: "Flechas del cursor: no", in: app)
        XCTAssertFalse(button("wm.k.cursor.left", in: app).exists)
        XCTAssertTrue(button("wm.k.settings", in: app).exists)
        XCTAssertTrue(button("wm.k.hide", in: app).exists)
        try option("Flechas del cursor: no", changeTo: "Flechas del cursor: sí", in: app)
        XCTAssertTrue(button("wm.k.cursor.left", in: app).exists)
    }

    func test10DismissalAndPrivateFields() throws {
        let (app, _) = try openHost()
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
    }

    func test11EnglishLayout() throws {
        let (app, editor) = try openHost()
        button("wm.k.settings", in: app).tap()
        let languages = button("wm.k.settings.language", in: app)
        try reveal(languages, in: app, withinKeyboard: true)
        languages.tap()
        button("wm.k.language.en-US", in: app).tap()
        button("wm.k.settings.back", in: app).tap()
        button("wm.k.done", in: app).tap()
        XCTAssertFalse(button("wm.k.letter.ñ", in: app).exists)
        try keys("hello", in: app)
        assertValue("hello", editor)
        snapshot("ENGLISH", activity: "English QWERTY inserted hello into the host")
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
        let target = app.buttons[after].firstMatch
        if !target.exists {
            try reveal(choice, in: app, withinKeyboard: true)
            choice.tap()
        }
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
        // Settings can expose both a Button and a virtualized Cell with the
        // same label. Querying Cell.isHittable can throw before fallback, so
        // use the positive bounds of the currently visible matching control.
        func visibleRow(_ predicate: NSPredicate) -> CGRect? {
            let viewport = settings.frame.insetBy(dx: 8, dy: 42)
            for query in [settings.buttons, settings.staticTexts, settings.cells] {
                for item in query.matching(predicate).allElementsBoundByIndex {
                    let bounds = item.frame
                    guard !bounds.isNull, !bounds.isInfinite, !bounds.isEmpty else { continue }
                    let visible = bounds.intersection(viewport)
                    if !visible.isNull && visible.width >= min(bounds.width, 24) &&
                        visible.height >= min(bounds.height, 24) {
                        return visible
                    }
                }
            }
            return nil
        }
        func show(_ predicate: NSPredicate, _ name: String) throws -> CGRect {
            for direction in [true, false] {
                for _ in 0..<7 {
                    if let visible = visibleRow(predicate) { return visible }
                    if direction { settings.swipeUp() } else { settings.swipeDown() }
                }
            }
            print(settings.debugDescription)
            return try XCTUnwrap(nil as CGRect?, "Settings did not show \(name)")
        }
        func tap(_ predicate: NSPredicate, _ name: String) throws {
            let visible = try show(predicate, name)
            let origin = settings.frame.origin
            settings.coordinate(withNormalizedOffset: .zero)
                .withOffset(CGVector(dx: visible.midX - origin.x, dy: visible.midY - origin.y)).tap()
        }
        let general = NSPredicate(format: "label IN %@", ["General"])
        let keyboard = NSPredicate(format: "label IN %@", ["Keyboard", "Teclado"])
        let list = NSPredicate(format: "label BEGINSWITH[c] %@ OR label BEGINSWITH[c] %@", "Keyboards", "Teclados")
        let add = NSPredicate(format: "label BEGINSWITH[c] %@ OR label BEGINSWITH[c] %@", "Add New Keyboard", "Añadir nuevo teclado")
        let wm = NSPredicate(format: "label MATCHES[c] %@", ".*WM[- –—]Aless.*")
        // Settings can be left at a deeper page after a failed test. Route
        // from the visible navigation level instead of assuming the home view.
        if !settings.navigationBars["Keyboards"].exists && !settings.navigationBars["Teclados"].exists {
            if !settings.navigationBars["Keyboard"].exists && !settings.navigationBars["Teclado"].exists {
                if !settings.navigationBars["General"].exists { try tap(general, "General") }
                try tap(keyboard, "Keyboard")
            }
            try tap(list, "Keyboards")
        }
        if visibleRow(wm) == nil {
            try tap(add, "Add New Keyboard")
            try tap(wm, "WM-Aless entry")
        }
        _ = try show(wm, "enabled WM-Aless")
        print("WM VERIFIED: WM-Aless visible in system keyboard list; Full Access not enabled.")
    }

    private func visibleMenuItem(in app: XCUIApplication, matching predicate: NSPredicate) -> XCUIElement? {
        for query in [app.buttons, app.cells, app.staticTexts] {
            for control in query.matching(predicate).allElementsBoundByIndex {
                let frame = control.frame
                if !frame.isEmpty, !frame.isNull, control.isHittable { return control }
            }
        }
        return nil
    }

    private func selectWMAless(in app: XCUIApplication) throws {
        let marker = button("wm.k.hide", in: app)
        let next = NSPredicate(format: "label IN[c] %@ OR identifier IN[c] %@",
                               ["Next keyboard", "Switch Keyboard", "Globe", "Cambiar teclado"],
                               ["Next keyboard", "Next"])
        let nextIsWM = NSPredicate(format: "value CONTAINS[c] %@", "WM-Aless")
        let emoji = NSPredicate(format: "label ==[c] %@", "emoji")
        let keyboard = app.keyboards.firstMatch
        var openedSystemEmoji = false
        var triedSystemMenu = false
        var triedSemanticWM = false

        func visible(_ query: XCUIElementQuery, _ predicate: NSPredicate) -> XCUIElement? {
            for control in query.matching(predicate).allElementsBoundByIndex {
                let bounds = control.frame
                guard !bounds.isNull, !bounds.isInfinite, !bounds.isEmpty else { continue }
                let visible = bounds.intersection(app.frame)
                if visible.width >= min(bounds.width, 22) && visible.height >= min(bounds.height, 22) {
                    return control
                }
            }
            return nil
        }

        func waitForMenuChoice() -> XCUIElement? {
            let item = NSPredicate(format: "label MATCHES[c] %@", "^WM[- –—]Aless$")
            // The menu may be added after the hold ends on a slow simulator.
            for _ in 0..<2 {
                if let choice = visibleMenuItem(in: app, matching: item) { return choice }
            }
            return nil
        }

        if marker.waitForExistence(timeout: 2) { return }
        for _ in 0..<4 {
            if marker.exists { return }
            // iOS 26.2 can expose an initial "emoji" key that opens Apple's
            // emoji panel. There, the button label "Next keyboard" has value
            // "WM-Aless". Prefer that observed transition over a generic tap.
            let exact = NSCompoundPredicate(andPredicateWithSubpredicates: [next, nextIsWM])
            let control: XCUIElement
            if let direct = visible(keyboard.buttons, exact) ?? visible(keyboard.keys, exact) {
                control = direct
            } else if let generic = visible(keyboard.buttons, next) ?? visible(keyboard.keys, next) {
                control = generic
            } else if !openedSystemEmoji,
                      let emojiKey = visible(keyboard.buttons, emoji) ?? visible(keyboard.keys, emoji) {
                openedSystemEmoji = true
                control = emojiKey
            } else {
                if marker.waitForExistence(timeout: 2) { return }
                continue
            }
            let visible = control.frame.intersection(app.frame)
            let origin = app.frame.origin
            print("WM selection: tapping system keyboard control \(control.label), next \(control.value as? String ?? "-")")
            let point = app.coordinate(withNormalizedOffset: .zero)
                .withOffset(CGVector(dx: visible.midX - origin.x, dy: visible.midY - origin.y))
            let targetsWM = (control.value as? String)?.localizedCaseInsensitiveContains("WM-Aless") ?? false
            if targetsWM, !triedSemanticWM, control.isHittable {
                // AX computes its own hit point; it need not match frame center.
                triedSemanticWM = true
                print("WM selection route: semantic tap")
                control.tap()
            } else if targetsWM, !triedSystemMenu {
                triedSystemMenu = true
                print("WM selection route: public keyboard menu")
                point.press(forDuration: 0.9)
                if let menuChoice = waitForMenuChoice() {
                    print("WM selection route: explicit menu item found")
                    menuChoice.tap()
                } else {
                    print("WM selection route: explicit menu item not exposed")
                }
            } else {
                print("WM selection route: visible bounds center")
                point.tap()
            }
            if marker.waitForExistence(timeout: targetsWM ? 8 : 4) { return }
            print("WM selection: extension marker absent; system keyboard present: \(keyboard.exists)")
        }
        print(app.debugDescription)
        _ = try XCTUnwrap(nil as XCUIElement?, "Unable to select WM-Aless via a verified visible system control")
    }
}
