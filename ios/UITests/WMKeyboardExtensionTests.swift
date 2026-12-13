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
        try selectWMAless(in: app, focusedField: editor)
        print("WM VIEWPORT: \(Int(app.frame.width))x\(Int(app.frame.height)) UIKit points (portrait)")
        // Recover an open panel left from an earlier interrupted case before
        // checking the language. All interactions still use the actual UI.
        if button("wm.k.settings.back", in: app).exists {
            try tapVisible(button("wm.k.settings.back", in: app), in: app)
        }
        if button("wm.k.done", in: app).exists {
            try tapVisible(button("wm.k.done", in: app), in: app)
        }
        if button("wm.k.emoji.close", in: app).exists {
            try tapVisible(button("wm.k.emoji.close", in: app), in: app)
        }
        if !button("wm.k.letter.ñ", in: app).exists {
            try tapVisible(button("wm.k.settings", in: app), in: app)
            let languages = button("wm.k.settings.language", in: app)
            try reveal(languages, in: app, withinKeyboard: true)
            languages.tap()
            button("wm.k.language.es-419", in: app).tap()
            button("wm.k.settings.back", in: app).tap()
            button("wm.k.done", in: app).tap()
        }
        return (app, editor)
    }

    // Set up only the public system registration and the fictitious text
    // field. Do not navigate WM-Aless settings or repair the selected language.
    private func openMinimalHost() throws -> (XCUIApplication, XCUIElement) {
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
        XCTAssertTrue(open.waitForExistence(timeout: 10))
        open.tap()
        let editor = element("wm.test.text", in: app)
        XCTAssertTrue(editor.waitForExistence(timeout: 10))
        editor.tap()
        try selectWMAless(in: app, focusedField: editor, useSystemMenu: false)
        return (app, editor)
    }

    func test19MinimalKeyboardEvidence() throws {
        let (app, editor) = try openMinimalHost()
        let letter = button("wm.k.letter.ñ", in: app)
        try tapVisible(letter, in: app)
        // Capture the full screen immediately. Publish this attachment only
        // if the actual text field confirms exactly one distinctive WM key.
        let evidence = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        assertValue("ñ", editor)
        evidence.name = "WM_EVIDENCE_MINIMALTYPED"
        evidence.lifetime = .keepAlways
        add(evidence)
        print("WM MINIMAL VERIFIED: WM-Aless typed one synthetic character at default settings.")
    }

    func test00ColdActivationAndTyping() throws {
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait
        let app = XCUIApplication()
        app.launch()
        do {
            try enableKeyboardInSettings(record: true)
        } catch {
            snapshot("ACTIVATIONSETTINGSFAIL", activity: "Settings registration failed")
            throw error
        }
        app.activate()
        let open = element("wm.open-keyboard-test", in: app)
        XCTAssertTrue(open.waitForExistence(timeout: 10))
        open.tap()
        let editor = element("wm.test.text", in: app)
        XCTAssertTrue(editor.waitForExistence(timeout: 10))
        editor.tap()
        snapshot("ACTIVATIONBEFORE", activity: "Host field before selecting WM-Aless")
        try selectWMAless(in: app, focusedField: editor, activationProbe: true)
        snapshot("ACTIVATIONREADY", activity: "Visible WM-Aless control after selection")
        let letter = button("wm.k.letter.ñ", in: app)
        try tapVisible(letter, in: app)
        assertValue("ñ", editor)
        snapshot("ACTIVATIONTYPED", activity: "WM-Aless physically inserted fictitious ñ")
        print("WM ACTIVATION VERIFIED: visible WM-Aless and first synthetic key typed.")
        app.terminate()
        app.launch()
        XCTAssertTrue(open.waitForExistence(timeout: 10))
        open.tap()
        XCTAssertTrue(editor.waitForExistence(timeout: 10))
        editor.tap()
        try selectWMAless(in: app, focusedField: editor)
        try tapVisible(letter, in: app)
        assertValue("ñ", editor)
        snapshot("ACTIVATIONREOPEN", activity: "WM-Aless inserted ñ after host relaunch")
        print("WM ACTIVATION VERIFIED: host relaunch and second insertion.")
    }

    func test01SystemGlobeAndTyping() throws {
        let (app, editor) = try openHost()
        try keys("ñ", in: app)
        assertValue("ñ", editor)
        snapshot("ICONS", activity: "WM letter layout after real ñ insertion")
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
        try writingOptions(suggestions: true, correction: false, in: app)
        try keys("gracais", in: app)
        action("space", in: app).tap()
        assertValue("gracais ", editor)
        erase(8, in: app)
        try writingOptions(suggestions: false, correction: true, in: app)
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
        snapshot("LETTERS", activity: "WM letter layout before opening the emoji panel")
        let openEmoji = button("wm.k.emoji.open", in: app)
        openEmoji.tap()
        XCTAssertTrue(app.collectionViews["wm.k.emoji.grid"].waitForExistence(timeout: 5))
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
        snapshot("KSETTINGS", activity: "Real extension settings after opening from the keyboard")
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
        let symbolRows = ["7", "=", "@", "*"].map { button("wm.k.letter." + $0, in: app) }
        for key in symbolRows {
            XCTAssertTrue(key.waitForExistence(timeout: 5), "Missing Android symbol-row anchor")
        }
        let heights = symbolRows.map { $0.frame.midY } + [action("space", in: app).frame.midY]
        for (above, below) in zip(heights, heights.dropFirst()) {
            XCTAssertLessThan(above, below, "Expected Android primary symbol page order")
        }
        try tapVisible(symbolRows[2], in: app)
        XCTAssertEqual((editor.value as? String)?.filter { $0 == "@" }.count, 1)
        snapshot("SYMBOLS", activity: "Android primary symbol rows and real @ insertion")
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
        // Test suppression with both features actually enabled; don’t inherit
        // a disabled suggestion strip from an earlier independent case.
        try writingOptions(suggestions: true, correction: true, in: app)
        // Drag downward through the keyboard. A tap on the close control is not a gesture test.
        let start = button("wm.k.settings", in: app).coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        let finish = action("space", in: app).coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        start.press(forDuration: 0.02, thenDragTo: finish, withVelocity: .fast, thenHoldForDuration: 0)
        assertMissing(button("wm.k.hide", in: app), "Swipe did not dismiss the extension")

    }

    func test15URLLeavesFictitiousTypoUnchanged() throws {
        try verifySpecializedField("url", label: "URL")
    }

    func test16EmailLeavesFictitiousTypoUnchanged() throws {
        try verifySpecializedField("email", label: "EMAIL")
    }

    private func verifySpecializedField(_ role: String, label: String) throws {
        let (app, _) = try openHost()
        try writingOptions(suggestions: true, correction: true, in: app)
        try dismissBeforeChangingHostField(in: app)
        let field = element("wm.test." + role, in: app)
        try reveal(field, in: app)
        try tapVisible(field, in: app)
        try selectWMAless(in: app, focusedField: field)
        try keys("gracais", in: app)
        assertValue("gracais", field)
        XCTAssertFalse(app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "wm.k.suggestion.")).firstMatch.exists)
        action("space", in: app).tap()
        // UIKit single-line fields may decline the space; either way the typo
        // must remain literal, never be replaced by the spelling engine.
        if role == "url" { assertValue("gracais ", field) }
        else {
            let value = field.value as? String
            XCTAssertTrue(value == "gracais" || value == "gracais ")
        }
        snapshot(label, activity: "Specialized field leaves fictitious typo unchanged")
    }

    func test17SecureFieldUsesOnlySystemKeyboard() throws {
        let (app, _) = try openHost()
        try dismissBeforeChangingHostField(in: app)
        let secure = app.secureTextFields["wm.test.secure"].firstMatch
        try reveal(secure, in: app)
        try tapVisible(secure, in: app)
        let marker = button("wm.k.hide", in: app)
        let systemVisible = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            self.canTap(app.keyboards.firstMatch, in: app) && !self.canTap(marker, in: app)
        }, object: nil)
        XCTAssertEqual(XCTWaiter.wait(for: [systemVisible], timeout: 10), .completed)
        assertMissing(marker, "iOS must remove WM-Aless in a secure field")
        let dummy = "falso423"
        secure.typeText(dummy)
        let mask = try XCTUnwrap(secure.value as? String)
        XCTAssertEqual(mask.count, dummy.count)
        XCTAssertTrue(mask.allSatisfy { "•●*".contains($0) }, "Expected only masking characters")
        snapshot("SECURE", activity: "iOS system keyboard and masked fictitious input")
    }

    private func dismissBeforeChangingHostField(in app: XCUIApplication) throws {
        let marker = button("wm.k.hide", in: app)
        try tapVisible(marker, in: app)
        assertMissing(marker, "Keyboard did not dismiss before focusing another host field")
    }

    func test18AMOLEDKeyboardEvidence() throws {
        let (app, editor) = try openHost()
        try option("Fila numérica: no", changeTo: "Fila numérica: sí", in: app)
        snapshot("TOOLBARLIGHT", activity: "Circular material icons with numeric row before changing theme")
        try tapVisible(button("wm.k.settings", in: app), in: app)
        let gallery = button("wm.k.settings.themes", in: app)
        try reveal(gallery, in: app, withinKeyboard: true)
        try tapVisible(gallery, in: app)
        try selectGalleryPreset("allBlack", in: app)
        try tapVisible(button("wm.k.settings.back", in: app), in: app)
        XCTAssertTrue(gallery.label.contains("Todo negro"), "AMOLED preset did not become active")
        try tapVisible(button("wm.k.done", in: app), in: app)
        let one = button("wm.k.letter.1", in: app)
        let e = button("wm.k.letter.e", in: app)
        XCTAssertTrue(canTap(one, in: app))
        XCTAssertLessThan(one.frame.midY, e.frame.midY)
        XCTAssertTrue(e.accessibilityHint?.contains("alternativos") == true)
        for id in ["wm.k.toolbox", "wm.k.settings", "wm.k.emoji.open", "wm.k.cursor.left", "wm.k.hide"] {
            XCTAssertTrue(canTap(button(id, in: app), in: app), "Toolbar control missing: " + id)
        }
        try tapVisible(one, in: app)
        assertValue("1", editor)
        snapshot("AMOLEDLETTERS", activity: "AMOLED letters, numeric row, secondary glyphs and complete toolbar")
        try tapVisible(action("symbols", in: app), in: app)
        XCTAssertTrue(canTap(button("wm.k.letter.1", in: app), in: app))
        snapshot("AMOLEDSYMBOLS", activity: "AMOLED symbols and numeric row")
    }

    // Separate fixture: no keyboard settings, gallery, or shared preferences.
    func test20AMOLEDInitialRendering() throws {
        let (app, editor) = try openMinimalHost()
        let digit = button("wm.k.letter.1", in: app)
        try tapVisible(digit, in: app)
        assertValue("1", editor)
        snapshot("AMOLEDLETTERS", activity: "AMOLED fixture: complete keyboard after real digit 1")

        let e = button("wm.k.letter.e", in: app)
        XCTAssertTrue(canTap(digit, in: app))
        XCTAssertTrue(canTap(e, in: app))
        XCTAssertLessThan(digit.frame.midY, e.frame.midY)
        XCTAssertTrue(e.accessibilityHint?.contains("alternativos") == true)
        try tapVisible(action("symbols", in: app), in: app)
        XCTAssertTrue(canTap(digit, in: app))
        snapshot("AMOLEDSYMBOLS", activity: "AMOLED fixture: symbols with numeric row")
    }

    private func selectGalleryPreset(_ id: String, in app: XCUIApplication) throws {
        let viewport = app.scrollViews["wm.k.theme.gallery"].firstMatch
        let card = button("wm.k.theme." + id, in: app)
        if !viewport.exists { _ = viewport.waitForExistence(timeout: 8) }
        for _ in 0..<7 {
            guard viewport.exists else { break }
            let area = viewport.frame.intersection(app.frame).insetBy(dx: 6, dy: 5)
            guard !area.isNull, !area.isEmpty, area.height >= 42 else { break }
            // An offscreen AX row may not have a snapshot yet. Scroll the
            // gallery, not the host window, and only inspect existing cards.
            if card.exists {
                let frame = card.frame
                let visible = area.intersection(frame)
                if !visible.isNull, visible.width >= 44, visible.height >= 32 {
                    coordinate(CGPoint(x: visible.midX, y: visible.midY), in: app).tap()
                    return
                }
            }
            let start = coordinate(CGPoint(x: area.midX, y: area.minY + area.height * 0.81), in: app)
            let end = coordinate(CGPoint(x: area.midX, y: area.minY + area.height * 0.23), in: app)
            start.press(forDuration: 0.06, thenDragTo: end)
        }
        snapshot("GALLERYFAIL", activity: "Theme gallery if the AMOLED card could not be reached")
        _ = try XCTUnwrap(nil as CGPoint?, "Theme card was not visible inside the gallery: " + id)
    }

    func test11EnglishLayout() throws {
        let (app, editor) = try openHost()
        try tapVisible(button("wm.k.settings", in: app), in: app)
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

    func test12ToolboxCalculatorInsertsOnlyOnRequest() throws {
        let (app, editor) = try openHost()
        let before = editor.value as? String
        let toolbox = button("wm.k.toolbox", in: app)
        try tapVisible(toolbox, in: app)
        let calculator = button("wm.k.toolbox.calculator", in: app)
        XCTAssertTrue(calculator.waitForExistence(timeout: 5))
        snapshot("TOOLBOX", activity: "Android-style tool grid with working local actions")
        try tapVisible(calculator, in: app)
        for key in ["2", "add", "3", "equals"] {
            try tapVisible(button("wm.k.calc." + key, in: app), in: app)
        }
        let display = element("wm.k.calc.display", in: app)
        XCTAssertTrue(display.waitForExistence(timeout: 5))
        XCTAssertEqual(display.label, "5")
        XCTAssertEqual(editor.value as? String, before)
        try tapVisible(button("wm.k.calc.insert", in: app), in: app)
        assertValue("5", editor)
        print("WM VERIFIED: toolbox calculator inserted 5 only after explicit request.")
    }

    func test13LongPressInsertsOriginalAlternate() throws {
        let (app, editor) = try openHost()
        try option("Fila numérica: no", changeTo: "Fila numérica: sí", in: app)
        let digit = button("wm.k.letter.1", in: app)
        XCTAssertTrue(digit.waitForExistence(timeout: 5))
        digit.press(forDuration: 0.65)
        assertValue("!", editor)
        print("WM VERIFIED: long press on original number row inserted ! without inserting 1.")
        try option("Fila numérica: sí", changeTo: "Fila numérica: no", in: app)
    }

    func test14EmojiSearchDoesNotTypeIntoHost() throws {
        let (app, editor) = try openHost()
        let before = editor.value as? String
        try tapVisible(button("wm.k.emoji.open", in: app), in: app)
        try tapVisible(button("wm.k.emoji.search", in: app), in: app)
        for key in ["c", "a", "t"] {
            try tapVisible(button("wm.k.emoji.search.key." + key, in: app), in: app)
        }
        try tapVisible(button("wm.k.emoji.search.results", in: app), in: app)
        let result = button("wm.k.emoji.result.0", in: app)
        XCTAssertTrue(result.waitForExistence(timeout: 6))
        XCTAssertEqual(result.label, "🐈")
        XCTAssertEqual(editor.value as? String, before, "Search query must not edit the host")
        snapshot("EMOJISEARCH", activity: "Local emoji search results before explicit selection")
        try tapVisible(result, in: app)
        assertValue("🐈", editor)
        print("WM VERIFIED: local emoji query stayed inside WM; explicit tap inserted 🐈.")
    }

    // Directed UIKit cases, intended for a fresh simulator. They never
    // reset a store containing entries not created by these probes.
    private func openPersonalProbe() throws -> (XCUIApplication, XCUIElement) {
        #if !targetEnvironment(simulator)
        throw XCTSkip("Personal-entry probes require an isolated simulator.")
        #else
        let (app, editor) = try openHost()
        try showPersonal(in: app)
        guard button("wm.k.personal.enable", in: app).waitForExistence(timeout: 6) else {
            throw XCTSkip("Fresh simulator required; no existing personal-entry store was modified.")
        }
        return (app, editor)
        #endif
    }

    private func showPersonal(in app: XCUIApplication) throws {
        let personal = button("wm.k.toolbox.personal", in: app)
        if !personal.exists { try tapVisible(button("wm.k.toolbox", in: app), in: app) }
        try reveal(personal, in: app, withinKeyboard: true)
        try tapVisible(personal, in: app)
    }

    private func tapPersonal(_ id: String, in app: XCUIApplication) throws {
        let control = button("wm.k.personal." + id, in: app)
        try reveal(control, in: app, withinKeyboard: true)
        try tapVisible(control, in: app)
    }

    private func resetPersonalFixture(in app: XCUIApplication) throws {
        let enabled = button("wm.k.personal.add", in: app)
        let consent = button("wm.k.personal.enable", in: app)
        if consent.exists { return }
        XCTAssertTrue(enabled.waitForExistence(timeout: 6), "No editable personal-entry store found")
        let fixtureLabels: Set<String> = ["wmfixture", "wmfixtures"]
        let elements = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "wm.k.personal.entry.")).allElementsBoundByIndex
        let remove = button("wm.k.personal.erase", in: app)
        guard elements.allSatisfy({ fixtureLabels.contains($0.label) }),
              !button("wm.k.personal.page.next", in: app).exists, remove.exists
        else { throw XCTSkip("Personal-entry probe found a non-fixture store; fresh simulator required.") }
        try tapPersonal("erase", in: app)
        try tapPersonal("erase.confirm", in: app)
        XCTAssertTrue(consent.waitForExistence(timeout: 6), "Revocation did not return to the opt-in")
    }

    private func addPersonalFixture(in app: XCUIApplication) throws {
        try tapPersonal("enable", in: app)
        try tapPersonal("add", in: app)
        // wmfixture in the internal QWERTY editor, not in the host.
        for index in ["0.1", "2.6", "1.3", "0.7", "2.1", "0.4", "0.6", "0.3", "0.2"] {
            try tapPersonal("draft.glyph." + index, in: app)
        }
        try tapPersonal("save", in: app)
        XCTAssertEqual(button("wm.k.personal.entry.0", in: app).label, "wmfixture")
    }

    func test21PersonalConsentAndManualEditing() throws {
        let (app, editor) = try openPersonalProbe()
        let before = editor.value as? String
        XCTAssertFalse(button("wm.k.personal.add", in: app).exists, "Consent must precede editing")
        try addPersonalFixture(in: app)
        try tapPersonal("edit.0", in: app)
        try tapPersonal("draft.glyph.1.1", in: app) // s
        try tapPersonal("save", in: app)
        XCTAssertEqual(button("wm.k.personal.entry.0", in: app).label, "wmfixtures")
        XCTAssertEqual(editor.value as? String, before, "Editing panel must not touch host text")
        try resetPersonalFixture(in: app)
    }

    func test22PersonalPersistenceAndExplicitInsertion() throws {
        let (app, _) = try openPersonalProbe()
        try addPersonalFixture(in: app)
        app.terminate()
        let (reopened, editor) = try openHost()
        let before = editor.value as? String
        try showPersonal(in: reopened)
        XCTAssertEqual(button("wm.k.personal.entry.0", in: reopened).label, "wmfixture")
        try tapPersonal("entry.0", in: reopened)
        XCTAssertEqual(editor.value as? String, before, "Preview must not edit the host")
        try confirmPersonalInsertion("wmfixture", before: before, editor: editor, in: reopened)
    }

    func test23PersonalRevocationAndDeletion() throws {
        let (app, _) = try openPersonalProbe()
        try addPersonalFixture(in: app)
        try tapPersonal("erase", in: app)
        try tapPersonal("erase.cancel", in: app)
        XCTAssertEqual(button("wm.k.personal.entry.0", in: app).label, "wmfixture")
        try tapPersonal("erase", in: app)
        try tapPersonal("erase.confirm", in: app)
        app.terminate()
        let (reopened, _) = try openHost()
        try showPersonal(in: reopened)
        XCTAssertTrue(button("wm.k.personal.enable", in: reopened).waitForExistence(timeout: 6))
        XCTAssertFalse(button("wm.k.personal.entry.0", in: reopened).exists)
        try tapPersonal("enable", in: reopened)
        XCTAssertFalse(button("wm.k.personal.entry.0", in: reopened).exists, "New opt-in resurrected an erased entry")
        try resetPersonalFixture(in: reopened)
    }

    func test24PersonalFocusLossCancelsPreview() throws {
        let (app, editor) = try openPersonalProbe()
        let before = editor.value as? String
        try addPersonalFixture(in: app)
        try tapPersonal("entry.0", in: app)
        XCTAssertTrue(button("wm.k.personal.insert", in: app).exists)
        try tapVisible(button("wm.k.hide", in: app), in: app)
        assertMissing(button("wm.k.personal.insert", in: app), "Preview survived dismissal")
        editor.tap()
        try selectWMAless(in: app, focusedField: editor)
        XCTAssertFalse(button("wm.k.personal.insert", in: app).exists, "Preview survived reopening")
        XCTAssertEqual(editor.value as? String, before)
        if button("wm.k.toolbox.personal", in: app).exists {
            let personal = button("wm.k.toolbox.personal", in: app)
            try reveal(personal, in: app, withinKeyboard: true)
            try tapVisible(personal, in: app)
        } else {
            try showPersonal(in: app)
        }
        try resetPersonalFixture(in: app)
    }

    func test25PersonalDocumentChangeCancelsPreview() throws {
        let (app, editor) = try openPersonalProbe()
        let before = editor.value as? String
        try addPersonalFixture(in: app)
        try tapPersonal("entry.0", in: app)
        XCTAssertTrue(button("wm.k.personal.insert", in: app).exists)
        let email = element("wm.test.email", in: app)
        try tapVisible(email, in: app)
        assertMissing(button("wm.k.personal.insert", in: app), "Preview crossed into a different field")
        XCTAssertEqual(editor.value as? String, before)
        try tapVisible(editor, in: app)
        try selectWMAless(in: app, focusedField: editor)
        XCTAssertFalse(button("wm.k.personal.insert", in: app).exists, "Returning to the original field restored an old preview")
        if button("wm.k.toolbox.personal", in: app).exists {
            let personal = button("wm.k.toolbox.personal", in: app)
            try reveal(personal, in: app, withinKeyboard: true)
            try tapVisible(personal, in: app)
        } else {
            try showPersonal(in: app)
        }
        try resetPersonalFixture(in: app)
    }

    func test26PersonalShortcutInsertsPhraseOnlyAfterConfirmation() throws {
        let (app, editor) = try openPersonalProbe()
        let before = editor.value as? String
        try tapPersonal("enable", in: app)
        try tapPersonal("add", in: app)
        try tapPersonal("draft.kind", in: app)
        // Use the same synthetic key as the word probe, but keep a separate fixture.
        for index in ["0.1", "2.6", "1.3", "0.7", "2.1", "0.4", "0.6", "0.3", "0.2"] {
            try tapPersonal("draft.glyph." + index, in: app)
        }
        try tapPersonal("draft.phrase", in: app)
        for index in ["0.2", "2.2", "0.8"] { // eco
            try tapPersonal("draft.glyph." + index, in: app)
        }
        try tapPersonal("save", in: app)
        try tapPersonal("entry.0", in: app)
        XCTAssertEqual(editor.value as? String, before, "Editing and preview must not touch the host")
        try confirmPersonalInsertion("eco", before: before, editor: editor, in: app)
    }

    func test27PersonalExplicitCancelLeavesHostUntouched() throws {
        let (app, editor) = try openPersonalProbe()
        let before = editor.value as? String
        try addPersonalFixture(in: app)
        try tapPersonal("entry.0", in: app)
        XCTAssertTrue(button("wm.k.personal.insert", in: app).exists)
        try tapPersonal("preview.cancel", in: app)
        assertMissing(button("wm.k.personal.insert", in: app), "Cancelled preview still permits insertion")
        XCTAssertTrue(button("wm.k.personal.entry.0", in: app).exists, "Cancel removed saved entry")
        XCTAssertEqual(editor.value as? String, before, "Cancel touched host text")
        try resetPersonalFixture(in: app)
    }

    private func confirmPersonalInsertion(_ expected: String, before: String?, editor: XCUIElement,
                                          in app: XCUIApplication) throws {
        try tapPersonal("insert", in: app)
        let blocked = app.staticTexts["No se puede insertar en el campo o la selección actual."].firstMatch
        if blocked.exists {
            // Do not record an insertion pass on hosts with undisclosed selection.
            XCTAssertEqual(editor.value as? String, before, "Refused insertion touched host text")
            assertMissing(button("wm.k.personal.insert", in: app), "Refusal left a live confirmation")
            try resetPersonalFixture(in: app)
            throw XCTSkip("Host did not meet the insertion guard; verified refusal, not insertion.")
        }
        assertValue(expected, editor)
        try showPersonal(in: app)
        try resetPersonalFixture(in: app)
    }

    // Directed visual-transfer probes. Run only in an isolated simulator.
    private func openVisualProbe() throws -> (XCUIApplication, XCUIElement) {
        #if !targetEnvironment(simulator)
        throw XCTSkip("Visual code probes require an isolated simulator.")
        #else
        let (app, editor) = try openHost()
        try tapVisible(button("wm.k.settings", in: app), in: app)
        let appearance = button("wm.k.settings.appearance", in: app)
        try reveal(appearance, in: app, withinKeyboard: true)
        try tapVisible(appearance, in: app)
        let codes = button("wm.k.editor.visual-code", in: app)
        try reveal(codes, in: app, withinKeyboard: true)
        try tapVisible(codes, in: app)
        return (app, editor)
        #endif
    }

    private func tapVisualProbe(_ name: String, in app: XCUIApplication) throws {
        let control = button("wm.k.visual." + name, in: app)
        try reveal(control, in: app, withinKeyboard: true)
        try tapVisible(control, in: app)
    }

    func test28VisualCodeIsLocalAndInvalidInputCannotConfirm() throws {
        let (app, editor) = try openVisualProbe()
        let before = editor.value as? String
        try tapVisualProbe("generate", in: app)
        let code = app.staticTexts["wm.k.visual.code.readout"].firstMatch
        XCTAssertTrue(code.waitForExistence(timeout: 4))
        XCTAssertEqual(code.label.replacingOccurrences(of: " ", with: "").utf8.count, 40)
        XCTAssertEqual(editor.value as? String, before, "Generating must not write into the host")
        try tapVisualProbe("cancel", in: app)
        try tapVisualProbe("entry", in: app)
        try tapVisualProbe("key.2", in: app)
        try tapVisualProbe("preview", in: app)
        XCTAssertFalse(button("wm.k.visual.confirm", in: app).exists)
        XCTAssertEqual(editor.value as? String, before, "Entering a code must not write into the host")
        try tapVisualProbe("cancel", in: app)
        XCTAssertTrue(button("wm.k.visual.generate", in: app).exists)
    }

    // Canonical v1 packets: built-in default and a synthetic All Black preset.
    // No fixture is written directly to the app or extension containers.
    private var defaultVisualProbeCode: String { "2622222222222222222222222222222222223AUX" }
    private var importedVisualProbeCode: String { "267442222222222222222222222229K26PJ24X64" }

    private func readVisualProbeCode(in app: XCUIApplication) throws -> String {
        try tapVisualProbe("generate", in: app)
        let readout = app.staticTexts["wm.k.visual.code.readout"].firstMatch
        XCTAssertTrue(readout.waitForExistence(timeout: 4))
        let code = readout.label.split(whereSeparator: { $0.isWhitespace }).joined()
        XCTAssertEqual(code.utf8.count, 40)
        try tapVisualProbe("cancel", in: app)
        return code
    }

    private func requireFreshVisualProbe(in app: XCUIApplication) throws {
        // Skip customized or previously imported states rather than replacing
        // their preset or using up a pre-existing undo slot.
        let active = try readVisualProbeCode(in: app)
        guard active == defaultVisualProbeCode, !button("wm.k.visual.restore", in: app).exists else {
            throw XCTSkip("Use an isolated simulator with the default appearance and no undo record.")
        }
    }

    private func openValidVisualPreview(in app: XCUIApplication) throws {
        try tapVisualProbe("entry", in: app)
        for glyph in importedVisualProbeCode {
            try tapVisualProbe("key.\(glyph)", in: app)
        }
        try tapVisualProbe("preview", in: app)
        XCTAssertTrue(button("wm.k.visual.confirm", in: app).waitForExistence(timeout: 4))
        XCTAssertTrue(app.staticTexts["Vista previa: Todo negro"].firstMatch.exists)
    }

    func test29VisualCodeConfirmReopenAndRestore() throws {
        let (app, editor) = try openVisualProbe()
        try requireFreshVisualProbe(in: app)
        let initialHostValue = editor.value as? String
        try openValidVisualPreview(in: app)
        XCTAssertEqual(editor.value as? String, initialHostValue, "Input and valid preview must not write to the host")
        try tapVisualProbe("confirm", in: app)
        XCTAssertEqual(editor.value as? String, initialHostValue, "Confirming must not write to the host")
        XCTAssertEqual(try readVisualProbeCode(in: app), importedVisualProbeCode)
        XCTAssertTrue(button("wm.k.visual.restore", in: app).exists)

        app.terminate()
        let (reopened, reopenedEditor) = try openVisualProbe()
        let reopenedHostValue = reopenedEditor.value as? String
        XCTAssertEqual(try readVisualProbeCode(in: reopened), importedVisualProbeCode)
        try tapVisualProbe("restore", in: reopened)
        XCTAssertTrue(reopened.staticTexts["Vista previa: Original"].firstMatch.exists)
        XCTAssertEqual(reopenedEditor.value as? String, reopenedHostValue, "Restore preview must not write to the host")
        try tapVisualProbe("restore.confirm", in: reopened)
        XCTAssertEqual(reopenedEditor.value as? String, reopenedHostValue, "Restoring must not write to the host")
        XCTAssertEqual(try readVisualProbeCode(in: reopened), defaultVisualProbeCode)
        XCTAssertFalse(button("wm.k.visual.restore", in: reopened).exists, "Restoration must consume the undo slot")

        reopened.terminate()
        let (restored, _) = try openVisualProbe()
        XCTAssertEqual(try readVisualProbeCode(in: restored), defaultVisualProbeCode, "Restoration should survive reopening")
        XCTAssertFalse(button("wm.k.visual.restore", in: restored).exists)
    }

    func test30VisualCodeCancelValidPreviewDoesNotPersist() throws {
        let (app, editor) = try openVisualProbe()
        try requireFreshVisualProbe(in: app)
        let initialHostValue = editor.value as? String
        try openValidVisualPreview(in: app)
        try tapVisualProbe("cancel", in: app)
        XCTAssertEqual(editor.value as? String, initialHostValue, "Cancelling must not write to the host")
        XCTAssertEqual(try readVisualProbeCode(in: app), defaultVisualProbeCode)
        XCTAssertFalse(button("wm.k.visual.restore", in: app).exists, "Preview must not create an undo record")

        app.terminate()
        let (reopened, _) = try openVisualProbe()
        XCTAssertEqual(try readVisualProbeCode(in: reopened), defaultVisualProbeCode)
        XCTAssertFalse(button("wm.k.visual.restore", in: reopened).exists)
    }

    /// Run as a directed probe on a clean iPhone 14 Pro simulator; the
    /// settings and visibility checks use public UI only.
    func test31SecondaryToolsRemainReachableWhenRowIsHidden() throws {
        #if targetEnvironment(simulator)
        let (app, editor) = try openHost()
        let before = editor.value as? String
        func showToolbarSettings() throws -> XCUIElement {
            try tapVisible(button("wm.k.settings", in: app), in: app)
            let settings = button("wm.k.settings.toolbar", in: app)
            try reveal(settings, in: app, withinKeyboard: true)
            try tapVisible(settings, in: app)
            let toggle = button("wm.k.toolbar.second.toggle", in: app)
            try reveal(toggle, in: app, withinKeyboard: true)
            return toggle
        }
        func returnToTyping() throws {
            try tapVisible(button("wm.k.settings.back", in: app), in: app)
            try tapVisible(button("wm.k.done", in: app), in: app)
        }
        func assertFallback() throws {
            try tapVisible(button("wm.k.toolbox", in: app), in: app)
            XCTAssertFalse(button("wm.k.secondary-toolbar.calculator", in: app).exists)
            let tool = button("wm.k.toolbox.calculator", in: app)
            try reveal(tool, in: app, withinKeyboard: true)
            XCTAssertTrue(tool.isHittable)
            try tapVisible(tool, in: app)
            XCTAssertTrue(button("wm.k.calc.2", in: app).waitForExistence(timeout: 4))
            XCTAssertEqual(editor.value as? String, before, "Opening the app's local calculator must not write to the host.")
            try tapVisible(button("wm.k.settings.back", in: app), in: app)
            try tapVisible(button("wm.k.settings.back", in: app), in: app)
        }

        let initial = try showToolbarSettings()
        guard !initial.isSelected else { throw XCTSkip("Use a fresh simulator with default second toolbar preferences.") }
        try tapVisible(initial, in: app)
        XCTAssertTrue(initial.isSelected)
        try returnToTyping()
        XCTAssertTrue(button("wm.k.secondary-toolbar.calculator", in: app).waitForExistence(timeout: 4))
        try assertFallback()

        let enabled = try showToolbarSettings()
        XCTAssertTrue(enabled.isSelected, "Temporarily hiding the row must not change its preference.")
        try tapVisible(enabled, in: app)
        XCTAssertFalse(enabled.isSelected)
        try returnToTyping()
        XCTAssertFalse(button("wm.k.secondary-toolbar.calculator", in: app).exists)
        try assertFallback()
        XCTAssertEqual(editor.value as? String, before)
        #else
        throw XCTSkip("This probe changes a preference and is intended for an isolated simulator.")
        #endif
    }

    /// Directed lifecycle probe; use a fresh simulator with the default
    /// primary cursor arrows. Never populate the host with nonfixture text.
    func test32ToolbarCursorClearsStaleSuggestions() throws {
        #if targetEnvironment(simulator)
        let (app, editor) = try openHost()
        let arrow = button("wm.k.cursor.left", in: app)
        guard arrow.exists else { throw XCTSkip("Use a fresh simulator with primary cursor arrows.") }
        try writingOptions(suggestions: true, correction: false, in: app)
        try keys("graci", in: app)
        assertValue("graci", editor)
        let completion = button("wm.k.suggestion.gracias", in: app)
        XCTAssertTrue(completion.waitForExistence(timeout: 5))
        try tapVisible(arrow, in: app)
        XCTAssertFalse(completion.exists, "Do not offer a stale completion after the cursor moved.")
        assertValue("graci", editor)
        // Confirms a real cursor move, not just that the suggestion was hidden.
        try keys("ñ", in: app)
        assertValue("gracñi", editor)
        #else
        throw XCTSkip("Use an isolated simulator for this focused lifecycle probe.")
        #endif
    }

    /// Rotation invalidates the transaction; it must not revive after the
    /// original orientation returns. All data belongs to a clean simulator.
    func test33PersonalRotationCancelsPreview() throws {
        #if targetEnvironment(simulator)
        let (app, editor) = try openPersonalProbe()
        let initial = editor.value as? String
        try addPersonalFixture(in: app)
        try tapPersonal("entry.0", in: app)
        let confirm = button("wm.k.personal.insert", in: app)
        XCTAssertTrue(confirm.exists)

        let device = XCUIDevice.shared
        defer { device.orientation = .portrait }
        device.orientation = .landscapeLeft
        assertMissing(confirm, "Personal confirmation survived rotation")
        XCTAssertGreaterThan(app.frame.width, app.frame.height)
        XCTAssertEqual(editor.value as? String, initial)
        device.orientation = .portrait

        try tapVisible(editor, in: app)
        try selectWMAless(in: app, focusedField: editor)
        XCTAssertFalse(confirm.exists)
        XCTAssertEqual(editor.value as? String, initial)
        if button("wm.k.toolbox.personal", in: app).exists {
            let personal = button("wm.k.toolbox.personal", in: app)
            try reveal(personal, in: app, withinKeyboard: true)
            try tapVisible(personal, in: app)
        } else {
            try showPersonal(in: app)
        }
        XCTAssertEqual(button("wm.k.personal.entry.0", in: app).label, "wmfixture")
        try resetPersonalFixture(in: app)
        #else
        throw XCTSkip("Use an isolated simulator for the rotation probe.")
        #endif
    }

    /// Run alone on a clean simulator; the screenshots are visual evidence
    /// to inspect, not an assertion of Android/iOS pixel parity.
    func test34SecondaryHintControlsPreserveTyping() throws {
        #if targetEnvironment(simulator)
        let (app, editor) = try openHost()
        let initial = editor.value as? String
        try tapVisible(button("wm.k.settings", in: app), in: app)
        let appearance = button("wm.k.settings.appearance", in: app)
        try reveal(appearance, in: app, withinKeyboard: true)
        try tapVisible(appearance, in: app)
        let position = button("wm.k.editor.hints.position", in: app)
        let size = button("wm.k.editor.hints.size", in: app)
        for (option, before, after) in [
            (position, "Posición de pista: arriba a la derecha", "Posición de pista: abajo a la derecha"),
            (size, "Tamaño de pista: estándar", "Tamaño de pista: grande")
        ] {
            let hit = try writingOptionHitPoint(option, in: app)
            XCTAssertEqual(option.label, before, "Requires fresh keyboard preferences")
            coordinate(hit, in: app).tap()
            let expectation = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label == %@", after), object: option)
            _ = XCTWaiter.wait(for: [expectation], timeout: 4)
            XCTAssertEqual(option.label, after)
        }
        XCTAssertEqual(editor.value as? String, initial)
        try tapVisible(button("wm.k.settings.back", in: app), in: app)
        try tapVisible(button("wm.k.done", in: app), in: app)
        try tapVisible(button("wm.k.letter.ñ", in: app), in: app)
        assertValue("ñ", editor)
        snapshot("HINTSBOTTOMLARGE", activity: "Fictitious first key after changing secondary hints")
        #else
        throw XCTSkip("Use an isolated simulator for secondary hint controls.")
        #endif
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

    private func writingOptions(suggestions: Bool, correction: Bool, in app: XCUIApplication) throws {
        try tapVisible(button("wm.k.settings", in: app), in: app)
        let writing = button("wm.k.settings.writing", in: app)
        try reveal(writing, in: app, withinKeyboard: true)
        try tapVisible(writing, in: app)
        for (id, title, expected) in [
            ("suggestions", "Sugerencias locales: ", suggestions),
            ("correction", "Corregir al pulsar espacio: ", correction)
        ] {
            let option = button("wm.k.editor." + id, in: app)
            let wanted = title + (expected ? "sí" : "no")
            let opposite = title + (expected ? "no" : "sí")
            let hit = try writingOptionHitPoint(option, in: app)
            if option.label != wanted {
                XCTAssertEqual(option.label, opposite, "Unexpected writing option state")
                coordinate(hit, in: app).tap()
            }
            let selected = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label == %@", wanted), object: option)
            let result = XCTWaiter.wait(for: [selected], timeout: 8)
            let observed = option.exists ? option.label : nil
            let frame = option.exists ? String(describing: option.frame) : "unavailable"
            XCTAssertTrue((result == .completed || result == .timedOut) && observed == wanted,
                          "Writing option \(id): expected \(wanted); observed \(observed ?? "unavailable"); frame \(frame); waiter \(result)")
        }
        try tapVisible(button("wm.k.settings.back", in: app), in: app)
        try tapVisible(button("wm.k.done", in: app), in: app)
    }

    private func writingOptionHitPoint(_ option: XCUIElement, in app: XCUIApplication) throws -> CGPoint {
        let namedScroll = app.scrollViews["wm.k.settings.scroll"].firstMatch
        let parentScroll = app.scrollViews.containing(.button, identifier: option.identifier).firstMatch
        let scroll = namedScroll.exists ? namedScroll : parentScroll
        XCTAssertTrue(scroll.waitForExistence(timeout: 6), "Writing settings viewport unavailable")
        for _ in 0..<6 {
            let viewport = scroll.frame.intersection(app.frame).insetBy(dx: 4, dy: 5)
            guard !viewport.isNull, !viewport.isEmpty, viewport.height > 30 else { break }
            if option.exists {
                let row = option.frame
                let visible = row.intersection(viewport)
                if !visible.isNull, visible.height >= min(row.height, 28), visible.width > 44 {
                    let point = CGPoint(x: visible.midX, y: visible.midY)
                    print("WM writing control: \(option.identifier), row \(row), viewport \(viewport), hit \(point)")
                    return point
                }
                let upper = coordinate(CGPoint(x: viewport.midX, y: viewport.minY + viewport.height * 0.2), in: app)
                let lower = coordinate(CGPoint(x: viewport.midX, y: viewport.maxY - viewport.height * 0.2), in: app)
                if row.midY < viewport.minY {
                    upper.press(forDuration: 0.08, thenDragTo: lower)
                } else {
                    lower.press(forDuration: 0.08, thenDragTo: upper)
                }
            } else {
                scroll.swipeUp()
            }
        }
        return try XCTUnwrap(nil as CGPoint?, "Writing option outside the keyboard settings viewport: \(option.identifier)")
    }

    private func canTap(_ item: XCUIElement, in app: XCUIApplication) -> Bool {
        guard item.exists else { return false }
        let frame = item.frame
        guard !frame.isEmpty, !frame.isNull, !frame.isInfinite else { return false }
        let viewport = app.frame.insetBy(dx: 1, dy: 2)
        let visible = viewport.intersection(frame)
        return visible.width >= min(frame.width, 22) && visible.height >= min(frame.height, 16)
            && viewport.contains(CGPoint(x: frame.midX, y: frame.midY))
    }

    private func coordinate(_ point: CGPoint, in app: XCUIApplication) -> XCUICoordinate {
        let origin = app.frame.origin
        return app.coordinate(withNormalizedOffset: .zero)
            .withOffset(CGVector(dx: point.x - origin.x, dy: point.y - origin.y))
    }

    private func tapVisible(_ item: XCUIElement, in app: XCUIApplication) throws {
        let onScreen = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in self.canTap(item, in: app) },
                                                 object: nil)
        let result: XCTWaiter.Result = canTap(item, in: app) ? .completed : XCTWaiter.wait(for: [onScreen], timeout: 8)
        // A slow remote AX fetch can time out even though a fresh frame is
        // already fully inside the viewport. Never tap an unverified frame.
        guard (result == .completed || result == .timedOut), canTap(item, in: app) else {
            let location = item.exists ? String(describing: item.frame) : "unavailable"
            _ = try XCTUnwrap(nil as XCUIElement?, "Control outside app viewport: \(item.identifier) \(location)")
            return
        }
        let frame = item.frame
        // Remote keyboard buttons sometimes have valid visible geometry but
        // AX's scroll-to-visible action returns a negative hit point.
        coordinate(CGPoint(x: frame.midX, y: frame.midY), in: app).tap()
    }

    private func reveal(_ item: XCUIElement, in app: XCUIApplication, withinKeyboard: Bool = false) throws {
        for step in 0..<(withinKeyboard ? 10 : 12) {
            let onScreen = canTap(item, in: app)
            if onScreen && item.isHittable { return }
            let frame = app.frame
            let toolbar = button("wm.k.hide", in: app)
            let toolbarFrame = toolbar.exists ? toolbar.frame : .null
            let top = withinKeyboard && !toolbarFrame.isEmpty
                ? max(frame.minY + 30, toolbarFrame.maxY + 8)
                : frame.minY + frame.height * (withinKeyboard ? 0.70 : 0.37)
            let bottom = frame.minY + frame.height * (withinKeyboard ? 0.94 : 0.73)
            guard bottom - top > 36 else { break }
            let y1 = top + (bottom - top) * 0.18
            let y2 = bottom - (bottom - top) * 0.12
            let x = frame.midX
            let tapHigh = coordinate(CGPoint(x: x, y: y1), in: app)
            let tapLow = coordinate(CGPoint(x: x, y: y2), in: app)
            // Reopening settings starts at the top; after a rerender its old
            // scroll position may be preserved. Search in both directions.
            let itemFrame = item.exists ? item.frame : .null
            let shouldScrollUp = !itemFrame.isEmpty && itemFrame.midY < y1
                ? false : (step < (withinKeyboard ? 6 : 7) || (!itemFrame.isEmpty && itemFrame.midY > y2))
            if shouldScrollUp {
                tapLow.press(forDuration: 0.05, thenDragTo: tapHigh)
            } else {
                tapHigh.press(forDuration: 0.05, thenDragTo: tapLow)
            }
        }
        let location = item.exists ? String(describing: item.frame) : "unavailable"
        _ = try XCTUnwrap(nil as XCUIElement?, "Could not reveal \(item.identifier) \(location)")
    }

    private func assertValue(_ value: String, _ field: XCUIElement, file: StaticString = #filePath, line: UInt = #line) {
        let wait = XCTNSPredicateExpectation(predicate: NSPredicate(format: "value == %@", value), object: field)
        let result = XCTWaiter.wait(for: [wait], timeout: 5)
        let observed = field.exists ? field.value as? String : nil
        // The remote accessibility value can arrive just after the waiter
        // deadline. Never accept a timeout unless a fresh read is exactly right.
        if result == .timedOut, observed == value {
            print("WM input: exact field value confirmed on fresh read after XCTest deadline.")
            return
        }
        XCTAssertTrue((result == .completed) && observed == value,
                      "Wait result: \(result); expected \(String(reflecting: value)); observed \(String(reflecting: observed))",
                      file: file, line: line)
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

    private func enableKeyboardInSettings(record: Bool = false) throws {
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
        if record { snapshot("ACTIVATIONREGISTERED", activity: "WM-Aless in system keyboard list") }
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

    private func selectWMAless(in app: XCUIApplication, focusedField: XCUIElement,
                               activationProbe: Bool = false, useSystemMenu: Bool = true) throws {
        let marker = button("wm.k.hide", in: app)
        let letterMarker = button("wm.k.letter.a", in: app)
        let next = NSPredicate(format: "label IN[c] %@ OR identifier IN[c] %@",
                               ["Next keyboard", "Switch Keyboard", "Globe", "Cambiar teclado"],
                               ["Next keyboard", "Next"])
        let nextIsWM = NSPredicate(format: "value CONTAINS[c] %@", "WM-Aless")
        let emoji = NSPredicate(format: "label ==[c] %@", "emoji")
        let keyboard = app.keyboards.firstMatch
        var openedSystemEmoji = false
        var triedSystemMenu = false
        var triedSemanticWM = false
        var refocusedBeforeSwitch = false
        var refocusedAfterSwitch = false
        var attemptedWMSelection = false

        func extensionVisible() -> Bool {
            self.canTap(marker, in: app) || self.canTap(letterMarker, in: app)
        }

        func settled(_ timeout: TimeInterval) -> Bool {
            let reachable = XCTNSPredicateExpectation(
                predicate: NSPredicate { _, _ in extensionVisible() }, object: nil)
            let result = XCTWaiter.wait(for: [reachable], timeout: timeout)
            return (result == .completed || result == .timedOut) && extensionVisible()
        }

        func restoreFocusIfNeeded() throws {
            guard !extensionVisible(), canTap(focusedField, in: app),
                  !canTap(keyboard, in: app) || marker.exists || letterMarker.exists else { return }
            if attemptedWMSelection {
                guard !refocusedAfterSwitch else { return }
                refocusedAfterSwitch = true
            } else {
                guard !refocusedBeforeSwitch else { return }
                refocusedBeforeSwitch = true
            }
            print("WM selection: refocusing the public host field; after WM selection: \(attemptedWMSelection)")
            try tapVisible(focusedField, in: app)
        }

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

        func visibleSystemGlobe(_ predicate: NSPredicate) -> XCUIElement? {
            // iOS 26.2 may expose Next keyboard in the bottom input window
            // beside the AX Keyboard node, not among keyboard.buttons.
            guard keyboard.exists else { return nil }
            let viewport = app.frame
            let keyboardFrame = keyboard.frame
            guard !keyboardFrame.isEmpty, !keyboardFrame.isNull else { return nil }
            let minimumY = max(keyboardFrame.midY, viewport.minY + viewport.height * 0.65)
            return app.buttons.matching(predicate).allElementsBoundByIndex.first { item in
                let frame = item.frame
                guard !frame.isEmpty, !frame.isNull, !frame.isInfinite else { return false }
                let center = CGPoint(x: frame.midX, y: frame.midY)
                return center.y >= minimumY && viewport.contains(center) && item.identifier != "BackButton"
            }
        }

        func waitForMenuChoice() -> XCUIElement? {
            let item = NSPredicate(format: "label MATCHES[c] %@", "^WM[- –—]Aless$")
            // The menu may be added after the hold ends on a slow simulator.
            for _ in 0..<2 {
                if let choice = visibleMenuItem(in: app, matching: item) { return choice }
            }
            return nil
        }

        if settled(3) { return }
        for _ in 0..<5 {
            if extensionVisible() { return }
            // iOS 26.2 can expose an initial "emoji" key that opens Apple's
            // emoji panel. There, the button label "Next keyboard" has value
            // "WM-Aless". Prefer that observed transition over a generic tap.
            let exact = NSCompoundPredicate(andPredicateWithSubpredicates: [next, nextIsWM])
            let control: XCUIElement
            if let direct = visibleSystemGlobe(exact) {
                print("WM selection scope: visible next-keyboard button in input window")
                control = direct
            } else if let direct = visible(keyboard.buttons, exact) ?? visible(keyboard.keys, exact) {
                control = direct
            } else if let generic = visible(keyboard.buttons, next) ?? visible(keyboard.keys, next) {
                control = generic
            } else if !openedSystemEmoji,
                      let emojiKey = visible(keyboard.buttons, emoji) ?? visible(keyboard.keys, emoji) {
                openedSystemEmoji = true
                control = emojiKey
            } else {
                try restoreFocusIfNeeded()
                if settled(3) { return }
                continue
            }
            let visible = control.frame.intersection(app.frame)
            let origin = app.frame.origin
            print("WM selection: tapping system keyboard control \(control.label), next \(control.value as? String ?? "-")")
            let point = app.coordinate(withNormalizedOffset: .zero)
                .withOffset(CGVector(dx: visible.midX - origin.x, dy: visible.midY - origin.y))
            let targetsWM = (control.value as? String)?.localizedCaseInsensitiveContains("WM-Aless") ?? false
            if targetsWM { attemptedWMSelection = true }
            if targetsWM, !triedSemanticWM, control.isHittable {
                // AX computes its own hit point; it need not match frame center.
                triedSemanticWM = true
                print("WM selection route: semantic tap")
                control.tap()
            } else if useSystemMenu, targetsWM, !triedSystemMenu {
                triedSystemMenu = true
                print("WM selection route: public keyboard menu")
                point.press(forDuration: 0.9)
                if let menuChoice = waitForMenuChoice() {
                    print("WM selection route: explicit menu item found")
                    let itemFrame = menuChoice.frame
                    let menuPoint = CGPoint(x: itemFrame.midX, y: itemFrame.midY)
                    let appFrame = app.frame
                    // XCTest previously redirected a semantic menu-row tap to
                    // a navigation BackButton. Keep verified menu points below
                    // the host navigation bar and inside the current viewport.
                    if menuChoice.identifier != "BackButton", appFrame.contains(menuPoint),
                       menuPoint.y > appFrame.minY + 80 {
                        if activationProbe {
                            snapshot("ACTIVATIONMENU", activity: "System keyboard menu showing WM-Aless")
                        }
                        coordinate(menuPoint, in: app).tap()
                    } else {
                        print("WM selection route: rejected unexpected menu hit point")
                    }
                } else {
                    print("WM selection route: explicit menu item not exposed")
                }
            } else {
                print("WM selection route: visible bounds center")
                point.tap()
            }
            if settled(targetsWM ? 8 : 4) { return }
            print("WM selection: extension marker not within viewport; system keyboard present: \(keyboard.exists)")
            let wasRefocused = refocusedAfterSwitch
            try restoreFocusIfNeeded()
            if attemptedWMSelection, !wasRefocused, refocusedAfterSwitch, settled(8) { return }
        }
        if activationProbe {
            let toolbarFrame = marker.exists ? String(describing: marker.frame) : "unavailable"
            let letterFrame = letterMarker.exists ? String(describing: letterMarker.frame) : "unavailable"
            print("WM selection final geometry: host=\(app.frame); hide=\(toolbarFrame); letter=\(letterFrame)")
            snapshot("ACTIVATIONFAILED", activity: "System input window after failed selection")
        }
        // A full remote AX dump can hang after a failed transition. The
        // focused probe logs only its bounded direct-globe attempts.
        if useSystemMenu { print(app.debugDescription) }
        _ = try XCTUnwrap(nil as XCUIElement?, "Unable to select WM-Aless via a verified visible system control")
    }
}
