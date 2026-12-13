import UIKit

#if WM_UI_FIXTURE_AMOLED && (!DEBUG || !targetEnvironment(simulator))
#error("The WM AMOLED UI fixture is restricted to Debug iOS Simulator builds.")
#endif
#if DEBUG
import os
#endif

private struct WMKey: Decodable {
    struct Action: Decodable { let type: String }
    let label: String
    var action: Action? = nil
    var width: Double? = nil
    var longPress: [String]? = nil
}
private struct WMLayout: Decodable {
    struct Layout: Decodable {
        struct Layer: Decodable { let rows: [[WMKey]] }
        let layers: [String: Layer]
    }
    let layout: Layout
}

final class KeyboardViewController: UIInputViewController, UIGestureRecognizerDelegate {
    private lazy var alternatesPopup = WMAlternatesPopup(host: view, theme: { [weak self] in
        guard let self else { return nil }
        return WMAlternatesPopup.Style(
            surface: self.palette?.popupFill ?? (self.dark ? UIColor(white: 0.19, alpha: 1) : .white),
            ink: self.palette?.text ?? (self.dark ? .white : .black),
            selected: self.palette?.modifier ?? (self.dark ? UIColor(white: 0.37, alpha: 1) : UIColor(white: 0.80, alpha: 1)),
            selectedInk: self.palette?.modifierText ?? (self.dark ? .white : .black),
            cornerRadius: CGFloat(self.shapeOverrides.radius(for: .popup, baseKeyRadius: self.corners.radius)),
            animate: self.animateKeys)
    }, displayed: { [weak self] glyph in
        guard let self, self.shifted, !self.symbols else { return glyph }
        return glyph.uppercased()
    }, onOpen: { [weak self] in self?.invalidateGlide(cancelTouch: true) },
       onInsert: { [weak self] glyph in self?.insert(glyph) })

    #if DEBUG
    // Lifecycle/geometry only. Never log document text, context or preferences.
    private let activationLog = Logger(subsystem: "com.aless.wm.ios.keyboard", category: "WMActivation")
    private var didLogVisibleBounds = false
    #endif

    private var alternateHoldTiming = WMAlternateHoldTiming.standard
    private let panelReveal = WMPanelReveal()
    private var renderedPanel: String?

    private var glideOptIn = false
    private var glide: WMGlideGesture?
    private var glideLetters: [(button: UIButton, label: String, holds: [String])] = []
    private let glideQueue = DispatchQueue(label: "wm.ios.glide", qos: .userInitiated)
    private var glideBusy = false
    private var glideEpoch: UInt64 = 0
    private var suggestionEpoch: UInt64 = 0
    private var showingGlideCandidates = false
    private var lastKeyboardSize = CGSize.zero
    private weak var toolbarView: UIView?
    private weak var spaceKeyView: UIView?
    private var spanishLetters: [[WMKey]] = []
    private var language = WMKeyboardLanguage.esLatam
    private var extendedSymbols = false
    private var shifted = false
    private var symbols = false
    private var dark = false
    private var themeMode: WMThemeMode = .system
    private var themePreset: WMThemePreset = .automatic
    private var themeOverrides = WMThemeOverrides()
    private var shapeOverrides = WMThemeShapeOverrides()
    private var pressedOverrides = WMThemePressedOverrides()
    private var palette: WMThemePalette?
    private var visualRecord: WMVisualCodeRecord?
    private var legacyVisualFallback: WMStoredVisualPreset?
    private var visualAction = UUID()
    private var visualStore: WMVisualCodeStore? {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            .map { WMVisualCodeStore(applicationSupport: $0) }
    }
    private var visualDraft = WMVisualCodeDraft()
    private enum VisualCodePanel { case menu, entry, output(String), preview(WMVisualPresetCode), restore(WMStoredVisualPreset) }
    private var visualCodePanel = VisualCodePanel.menu
    private var visualNotice: String?
    private var spaceCursor = WMSpaceCursor()
    private var draggingSpace = false
    private var cursorDrag = true
    private var toolbarOrder = WMToolbarOrder()
    private var secondaryToolbar = WMSecondaryToolbar()
    private var secondaryToolbarRendered = false
    private var toolboxFolder = WMToolboxFolder()
    private enum ToolboxFolderPanel { case collapsed, expanded, editing }
    private var toolboxFolderPanel: ToolboxFolderPanel = .collapsed
    private var toolboxFolderDraft: Set<WMToolboxOrder.Item> = []
    private var toolboxOrder = WMToolboxOrder()
    private var swipeToHide = true
    private var toolbarSwipeAction = WMToolbarSwipeAction.hide
    private var toolbarSwipe: WMToolbarSwipeGesture?
    private var numberRow = false
    private var hideSwipe: UISwipeGestureRecognizer?
    private weak var settingsScroll: UIScrollView?
    private var accent = 0
    private var corners: WMKeyCorners = .standard
    private var sizing = WMKeyboardDimensions()
    private var keyboardHeight: NSLayoutConstraint?
    private var stackLeft: NSLayoutConstraint?
    private var stackRight: NSLayoutConstraint?
    private var keyOutline = false
    private var largeKeyLabels = false
    private var cornerHints = true
    private var keyHintStyle = WMKeyHintStyle()
    private var strongerKeyContrast = false
    private var animateKeys = true
    private var punctuationSpace = true
    private enum SettingsPanel { case root, toolbox, toolboxOrder, toolboxCalculator, toolboxCursor, toolboxPersonal, toolbar, themes, themeEditor, themeRGB, visualCode, dimensions, writing, language }
    private var settingsPanel = SettingsPanel.root
    private var confirmingToolbarReset = false
    private var showingSettings = false
    private var showingEmoji = false
    private var emojiCategory = WMEmojiCategory.smileys
    private var suggestionsEnabled = false
    private var correctionEnabled = false
    private var suggestionBar: UIStackView?
    private var editingLocally = false
    private var renderedSwitchKey: Bool?
    private var renderedEmojiAllowed: Bool?
    private let prefs = UserDefaults.standard
    private var accentColor: UIColor {
        [UIColor.systemBlue, .systemPurple, .systemTeal, .systemOrange][accent % 4]
    }
    private func persist() {
        prefs.set(glideOptIn, forKey: "wm.glideOptIn")
        prefs.set(language.rawValue, forKey: "wm.keyboardLanguage")
        prefs.set(toolbarOrder.order.map { $0.rawValue }, forKey: "wm.toolbarOrder")
        prefs.set(toolboxOrder.stored, forKey: "wm.toolboxOrder")
        prefs.set(toolboxFolder.stored, forKey: "wm.toolboxFolder")
        prefs.set(secondaryToolbar.stored, forKey: "wm.secondaryToolbar.v1")
        prefs.set(toolbarOrder.active.map { $0.rawValue }, forKey: "wm.toolbarEnabled")
        prefs.set(swipeToHide, forKey: "wm.swipeToHide")
        prefs.set(toolbarSwipeAction.rawValue, forKey: "wm.toolbarSwipeDown")
        prefs.set(numberRow, forKey: "wm.numberRow")
        prefs.set(cursorDrag, forKey: "wm.cursorDrag")
        prefs.set(alternateHoldTiming.rawValue, forKey: "wm.alternateHoldTiming")
        persistVisualEdit()
        prefs.set(pressedOverrides.stored, forKey: "wm.pressedOverrides")
        prefs.set(themeMode.rawValue, forKey: "wm.themeMode")
        prefs.set(accent, forKey: "wm.accent")
        prefs.set(strongerKeyContrast, forKey: "wm.strongerKeyContrast")
        prefs.set(largeKeyLabels, forKey: "wm.largeKeyLabels")
        prefs.set(cornerHints, forKey: "wm.cornerHints")
        prefs.set(keyHintStyle.position.rawValue, forKey: "wm.keyHintPosition")
        prefs.set(keyHintStyle.size.rawValue, forKey: "wm.keyHintSize")
        prefs.set(keyOutline, forKey: "wm.keyOutline")
        prefs.set(corners.rawValue, forKey: "wm.keyCorners")
        prefs.set(sizing.size.rawValue, forKey: "wm.keyboardSize")
        if let compactPreset = sizing.compactSizeOverride {
            prefs.set(compactPreset.rawValue, forKey: "wm.compactKeyboardSizeOverride")
        } else {
            prefs.removeObject(forKey: "wm.compactKeyboardSizeOverride")
        }
        prefs.set(sizing.expandedSpacing, forKey: "wm.expandedSpacing")
        prefs.set(sizing.insetSides, forKey: "wm.insetSides")
        prefs.set(animateKeys, forKey: "wm.animation")
        prefs.set(punctuationSpace, forKey: "wm.punctuationSpace")
        prefs.set(suggestionsEnabled, forKey: "wm.localSuggestions")
        prefs.set(correctionEnabled, forKey: "wm.localCorrection")
    }
    private var visualSnapshot: WMStoredVisualPreset {
        WMStoredVisualPreset(family: themePreset, colors: themeOverrides, shapes: shapeOverrides)
    }

    private func reflectVisual(_ snapshot: WMStoredVisualPreset) {
        themePreset = snapshot.family
        themeOverrides = snapshot.colors
        shapeOverrides = snapshot.shapes
    }

    private func persistVisualEdit() {
        guard var next = visualRecord else {
            if let legacyVisualFallback { reflectVisual(legacyVisualFallback) }
            return
        }
        guard next.active != visualSnapshot else { return }
        let old = next.active
        next.edited(visualSnapshot)
        if !commitVisual(next) { reflectVisual(old) }
    }

    @discardableResult
    private func commitVisual(_ next: WMVisualCodeRecord) -> Bool {
        guard visualRecord != nil, let visualStore else {
            visualNotice = "No se pudo abrir el archivo de apariencia."
            return false
        }
        do {
            try visualStore.save(next)
            visualRecord = next
            reflectVisual(next.active)
            visualNotice = nil
            return true
        } catch {
            visualNotice = "No se pudo guardar la apariencia. No se aplicó el cambio."
            return false
        }
    }

    #if DEBUG && targetEnvironment(simulator) && WM_UI_FIXTURE_AMOLED
    private var initialRenderedTheme: WMThemePreset { .allBlack }
    private var renderedNumberRow: Bool { true }
    #else
    private var initialRenderedTheme: WMThemePreset { themePreset }
    private var renderedNumberRow: Bool { numberRow }
    #endif

    private var stack = UIStackView()

    override func viewDidLoad() {
        super.viewDidLoad()
        #if DEBUG
        activationLog.notice("WM activation: viewDidLoad begin")
        #endif
        let priorDark = Bundle.main.bundleIdentifier.flatMap { prefs.persistentDomain(forName: $0)?["wm.dark"] as? Bool }
        themePreset = prefs.string(forKey: "wm.themePreset").flatMap(WMThemePreset.init(rawValue:)) ?? .automatic
        themeOverrides = WMThemeOverrides(stored: prefs.dictionary(forKey: "wm.themeOverrides") as? [String: String] ?? [:])
        shapeOverrides = WMThemeShapeOverrides(stored: prefs.dictionary(forKey: "wm.shapeOverrides") as? [String: Int] ?? [:])
        legacyVisualFallback = visualSnapshot
        if let visualStore {
            do {
                if let saved = try visualStore.load() {
                    visualRecord = saved
                    reflectVisual(saved.active)
                } else {
                    // Read legacy preferences for one-way migration. Keep them
                    // intact until a new visual transaction is saved successfully.
                    visualRecord = WMVisualCodeRecord(active: visualSnapshot)
                }
            } catch {
                // Do not overwrite an unreadable visual record or silently import.
                visualNotice = "No se pudo leer el archivo de apariencia."
            }
        }
        pressedOverrides = WMThemePressedOverrides(stored: prefs.dictionary(forKey: "wm.pressedOverrides") as? [String: String] ?? [:])
        themeMode = WMThemeMode.restore(prefs.string(forKey: "wm.themeMode"), legacyDark: priorDark)
        prefs.register(defaults: ["wm.accent": 0, "wm.rounded": true,
                                  "wm.animation": true, "wm.cornerHints": true, "wm.punctuationSpace": true, "wm.cursorDrag": true, "wm.toolbarCursorArrows": true, "wm.numberRow": false, "wm.swipeToHide": true])
        glideOptIn = prefs.bool(forKey: "wm.glideOptIn")
        cursorDrag = prefs.bool(forKey: "wm.cursorDrag")
        alternateHoldTiming = WMAlternateHoldTiming.restore(prefs.object(forKey: "wm.alternateHoldTiming") as? Int)
        toolboxOrder = WMToolboxOrder(stored: prefs.stringArray(forKey: "wm.toolboxOrder"))
        toolboxFolder = WMToolboxFolder(stored: prefs.stringArray(forKey: "wm.toolboxFolder"))
        secondaryToolbar = WMSecondaryToolbar(stored: prefs.stringArray(forKey: "wm.secondaryToolbar.v1"))
        toolbarOrder = WMToolbarOrder(order: prefs.stringArray(forKey: "wm.toolbarOrder"),
                                      enabled: prefs.stringArray(forKey: "wm.toolbarEnabled"),
                                      legacyCursor: prefs.bool(forKey: "wm.toolbarCursorArrows"))
        swipeToHide = prefs.bool(forKey: "wm.swipeToHide")
        toolbarSwipeAction = .restore(prefs.string(forKey: "wm.toolbarSwipeDown"), legacyHide: swipeToHide)
        numberRow = prefs.bool(forKey: "wm.numberRow")
        dark = themeMode.resolvesDark(systemDark: traitCollection.userInterfaceStyle == .dark)
        accent = max(0, min(3, prefs.integer(forKey: "wm.accent")))
        corners = prefs.string(forKey: "wm.keyCorners").flatMap(WMKeyCorners.init(rawValue:))
            ?? (prefs.bool(forKey: "wm.rounded") ? .standard : .square)
        sizing.size = prefs.string(forKey: "wm.keyboardSize").flatMap(WMKeyboardSize.init(rawValue:)) ?? .standard
        sizing.compactSizeOverride = prefs.string(forKey: "wm.compactKeyboardSizeOverride").flatMap(WMKeyboardSize.init(rawValue:))
        sizing.expandedSpacing = prefs.bool(forKey: "wm.expandedSpacing")
        sizing.insetSides = prefs.bool(forKey: "wm.insetSides")
        strongerKeyContrast = prefs.bool(forKey: "wm.strongerKeyContrast")
        largeKeyLabels = prefs.bool(forKey: "wm.largeKeyLabels")
        cornerHints = prefs.bool(forKey: "wm.cornerHints")
        keyHintStyle = .restore(position: prefs.string(forKey: "wm.keyHintPosition"),
                                size: prefs.string(forKey: "wm.keyHintSize"))
        keyOutline = prefs.bool(forKey: "wm.keyOutline")
        animateKeys = prefs.bool(forKey: "wm.animation")
        punctuationSpace = prefs.bool(forKey: "wm.punctuationSpace")
        suggestionsEnabled = prefs.bool(forKey: "wm.localSuggestions")
        correctionEnabled = prefs.bool(forKey: "wm.localCorrection")
        let storedLanguage = prefs.string(forKey: "wm.keyboardLanguage").flatMap(WMKeyboardLanguage.init(rawValue:)) ?? .esLatam
        switchLayout(to: storedLanguage)
        if let url = Bundle.main.url(forResource: "es_latam.wmlayout", withExtension: "json"),
           let data = try? Data(contentsOf: url),
           let model = try? JSONDecoder().decode(WMLayout.self, from: data) {
            spanishLetters = model.layout.layers["letters"]?.rows ?? []
        }
        if spanishLetters.isEmpty {
            spanishLetters = [
                "qwertyuiop".map { WMKey(label: String($0)) },
                "asdfghjklñ".map { WMKey(label: String($0)) },
                [key("⇧", "shift", 1.5)] + "zxcvbnm".map { WMKey(label: String($0)) } + [key("⌫", "delete", 1.5)],
                bottomRow(french: false)
            ]
        }
        let height = view.heightAnchor.constraint(equalToConstant: CGFloat(sizing.height(compactVertical: traitCollection.verticalSizeClass == .compact)))
        keyboardHeight = height
        height.priority = UILayoutPriority(750)
        height.isActive = true
        let swipe = UISwipeGestureRecognizer(target: self, action: #selector(hideKeyboard))
        swipe.direction = .down
        swipe.delegate = self
        view.addGestureRecognizer(swipe)
        hideSwipe = swipe
        let toolbarSwipe = WMToolbarSwipeGesture(target: self, action: #selector(toolbarSwiped(_:)))
        toolbarSwipe.cancelsTouchesInView = true
        toolbarSwipe.delaysTouchesBegan = false
        toolbarSwipe.delaysTouchesEnded = false
        toolbarSwipe.delegate = self
        view.addGestureRecognizer(toolbarSwipe)
        self.toolbarSwipe = toolbarSwipe
        let glide = WMGlideGesture(target: self, action: #selector(finishedGlide(_:)))
        glide.cancelsTouchesInView = true
        glide.delaysTouchesBegan = false
        glide.delaysTouchesEnded = false
        glide.boardAtStart = { [weak self] in self?.currentGlideBoard() }
        view.addGestureRecognizer(glide)
        self.glide = glide
        render()
        #if DEBUG
        activationLog.notice("WM activation: initial render finished")
        #endif
        #if DEBUG && targetEnvironment(simulator) && WM_UI_FIXTURE_AMOLED
        activationLog.notice("WM fixture: AMOLED allBlack; numeric row enabled for default keyboard type")
        #endif
    }
    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        guard isViewLoaded else { return }
        updateKeyboardHeight()
        let resolved = initialRenderedTheme.isAlwaysDark || themeMode.resolvesDark(systemDark: traitCollection.userInterfaceStyle == .dark)
        guard resolved != dark else { return }
        dark = resolved
        render()
    }

    private func updateKeyboardHeight() {
        let baseHeight = sizing.height(compactVertical: traitCollection.verticalSizeClass == .compact)
        let extra = secondaryToolbarRendered ? WMSecondaryToolbar.rowHeight + sizing.rowGap : 0
        keyboardHeight?.constant = CGFloat(baseHeight + extra)
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        #if DEBUG
        if !didLogVisibleBounds, view.bounds.width > 0, view.bounds.height > 0 {
            didLogVisibleBounds = true
            let width = Int(view.bounds.width)
            let height = Int(view.bounds.height)
            activationLog.notice("WM activation: nonzero layout \(width, privacy: .public)x\(height, privacy: .public) pt")
        }
        #endif
        if view.bounds.size != lastKeyboardSize {
            let hadLayout = lastKeyboardSize.width > 0 && lastKeyboardSize.height > 0
            lastKeyboardSize = view.bounds.size
            if hadLayout {
                invalidateTransientPresentation()
            } else {
                panelReveal.cancel()
                alternatesPopup.dismiss()
                invalidateGlide(cancelTouch: true)
            }
        }
        let inset = CGFloat(sizing.edgeInset(availableWidth: Double(view.bounds.width)))
        if stackLeft?.constant != inset { stackLeft?.constant = inset }
        if stackRight?.constant != -inset { stackRight?.constant = -inset }
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        toolbarSwipe?.isEnabled = allowsToolbarSwipe
        glide?.isEnabled = glideAllowed
        // The folder UI was reset on disappearance; do not reuse its old
        // arranged subviews if the system kept this controller loaded.
        if settingsPanel == .visualCode || (showingSettings && settingsPanel == .toolbox)
            || personalPanelNeedsRefresh || renderedHostControlsChanged || showingEmoji {
            personalPanelNeedsRefresh = false
            showingEmoji = false
            render()
        } else { refreshSuggestions() }
    }

    #if DEBUG
    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        activationLog.notice("WM activation: viewDidAppear")
    }
    #endif

    override func textWillChange(_ textInput: UITextInput?) {
        cancelPersonalEntriesForHostChange()
        clearTransientInputBeforeHostChange()
        super.textWillChange(textInput)
    }

    override func selectionWillChange(_ textInput: UITextInput?) {
        cancelPersonalEntriesForHostChange()
        clearTransientInputBeforeHostChange()
        super.selectionWillChange(textInput)
    }

    private func clearTransientInputBeforeHostChange() {
        guard isViewLoaded, !editingLocally, !draggingSpace else { return }
        alternatesPopup.dismiss()
        invalidateGlide(cancelTouch: true)
        clearSuggestions()
    }

    override func textDidChange(_ textInput: UITextInput?) {
        super.textDidChange(textInput)
        cancelPersonalEntriesForHostChange()
        if refreshCancelledPersonalPanel() { return }
        guard isViewLoaded, !editingLocally, !draggingSpace else { return }
        alternatesPopup.dismiss()
        invalidateGlide(cancelTouch: true)
        if renderedHostControlsChanged { render() }
        else { refreshSuggestions() }
    }

    override func selectionDidChange(_ textInput: UITextInput?) {
        super.selectionDidChange(textInput)
        cancelPersonalEntriesForHostChange()
        if refreshCancelledPersonalPanel() { return }
        guard isViewLoaded, !editingLocally, !draggingSpace else { return }
        alternatesPopup.dismiss()
        invalidateGlide(cancelTouch: true)
        // The host may report only a selection event when switching fields.
        // Update trait-bound controls and discard stale candidates without
        // deriving a new token (no surrounding-text reads on this path).
        if renderedHostControlsChanged { render(refreshContext: false) }
        else { clearSuggestions() }
    }

    private var renderedHostControlsChanged: Bool {
        renderedSwitchKey != needsInputModeSwitchKey || renderedEmojiAllowed != allowsEmoji
    }

    override func didReceiveMemoryWarning() {
        super.didReceiveMemoryWarning()
        invalidateTransientPresentation()
    }

    /// End actions tied to the old keyboard geometry or discarded views.
    /// Do not form new suggestions or read surrounding text on this path.
    private func invalidateTransientPresentation() {
        let cancelledPersonal = cancelPersonalEntriesForHostChange()
        let cancelledVisual: Bool
        if showingSettings, settingsPanel == .visualCode {
            switch visualCodePanel {
            case .menu:
                cancelledVisual = false
            default:
                clearVisualCode()
                cancelledVisual = true
            }
        } else {
            cancelledVisual = false
        }

        guard isViewLoaded else { return }
        panelReveal.cancel()
        alternatesPopup.dismiss()
        invalidateGlide(cancelTouch: true)
        clearSuggestions()

        guard cancelledPersonal || cancelledVisual else { return }
        // Remove stale controls from both touch and accessibility now, but
        // rebuild outside viewDidLayoutSubviews to avoid reentrant layout.
        settingsScroll?.accessibilityElementsHidden = true
        settingsScroll?.isHidden = true
        settingsScroll = nil
        let visualToken = visualAction
        DispatchQueue.main.async { [weak self] in
            guard let self, self.viewIfLoaded?.window != nil, self.showingSettings else { return }
            if self.personalPanelNeedsRefresh, self.settingsPanel == .toolbox {
                self.personalPanelNeedsRefresh = false
                self.render(refreshContext: false)
            } else if cancelledVisual, self.settingsPanel == .visualCode, self.visualAction == visualToken {
                self.render(refreshContext: false)
            }
        }
    }

    override func viewWillDisappear(_ animated: Bool) {
        cancelPersonalEntriesForHostChange()
        super.viewWillDisappear(animated)
        toolbarSwipe?.isEnabled = false
        resetToolboxFolderPanel()
        clearVisualCode()
        panelReveal.cancel()
        renderedPanel = nil
        alternatesPopup.dismiss()
        invalidateGlide(cancelTouch: true)
        glide?.isEnabled = false
        draggingSpace = false
        clearSuggestions()
    }

    @objc private func hideKeyboard() {
        cancelPersonalEntriesForHostChange()
        clearVisualCode()
        dismissKeyboard()
    }

    private var allowsToolbarSwipe: Bool {
        toolbarSwipeAction.accepts(ordinarySurface: !showingSettings && !showingEmoji)
    }

    @objc private func toolbarSwiped(_ recognizer: WMToolbarSwipeGesture) {
        guard recognizer.state == .ended, allowsToolbarSwipe, view.window != nil else { return }
        switch toolbarSwipeAction {
        case .hide:
            hideKeyboard()
        case .toolbox:
            showingSettings = true
            openSettingsPanel(.toolbox)
        case .off: break
        }
    }

    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
        if gestureRecognizer === toolbarSwipe {
            guard allowsToolbarSwipe, let toolbarView, toolbarView.window === view.window else { return false }
            return toolbarView.bounds.contains(touch.location(in: toolbarView))
        }
        if gestureRecognizer === hideSwipe {
            guard let spaceKeyView else { return false }
            return spaceKeyView.bounds.contains(touch.location(in: spaceKeyView))
        }
        return true
    }

    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer,
                           shouldRequireFailureOf otherGestureRecognizer: UIGestureRecognizer) -> Bool {
        // A tool/scroll recognizer inside the toolbar gets first refusal.
        guard gestureRecognizer === toolbarSwipe, let toolbarView, let owner = otherGestureRecognizer.view
        else { return false }
        return owner === toolbarView || owner.isDescendant(of: toolbarView)
    }

    private var glideAllowed: Bool {
        guard WMNativeSuggestions.available, !showingSettings, !showingEmoji, !shifted else { return false }
        let proxy = textDocumentProxy
        return WMGlideSession.allowsCapture(optedIn: glideOptIn, spanish: language == .esLatam,
                    normalField: proxy.keyboardType == .default, secure: proxy.isSecureTextEntry == true,
                    letterLayer: !symbols)
    }

    private func invalidateGlide(cancelTouch: Bool = false) {
        glideEpoch &+= 1
        if showingGlideCandidates { clearSuggestions() }
        if cancelTouch, let glide, glide.isEnabled {
            glide.isEnabled = false
            glide.isEnabled = glideAllowed
        }
    }

    private func currentGlideBoard() -> WMGlideGesture.Board? {
        guard glideAllowed, !glideBusy, view.window != nil else { return nil }
        let letters = glideLetters.compactMap { item -> WMGlideGesture.Letter? in
            let rect = item.button.convert(item.button.bounds, to: view)
            guard !rect.isEmpty, !rect.isNull, !rect.isInfinite else { return nil }
            return .init(label: item.label, frame: rect, alternates: item.holds)
        }
        guard (3...27).contains(letters.count) else { return nil }
        let widths = letters.map { $0.frame.width }.sorted()
        let width = widths[widths.count / 2]
        guard (8...200).contains(width) else { return nil }
        let bounds = letters.reduce(CGRect.null) { $0.union($1.frame) }
        return .init(letters: letters, width: width, bounds: bounds)
    }

    @objc private func finishedGlide(_ gesture: WMGlideGesture) {
        guard gesture.state == .ended, let request = gesture.takeRequest(),
              glideAllowed, !glideBusy, view.window != nil else { return }
        invalidateGlide()
        clearSuggestions()
        glideBusy = true
        let generation = glideEpoch
        let document = textDocumentProxy.documentIdentifier
        glideQueue.async { [weak self] in
            let candidates = WMNativeGlide.suggestions(points: request.points, centers: request.centers, width: request.width)
            DispatchQueue.main.async { [weak self] in
                guard let self else { return }
                self.glideBusy = false
                guard self.glideEpoch == generation, self.glideAllowed,
                      self.view.window != nil, self.textDocumentProxy.documentIdentifier == document,
                      !candidates.isEmpty, let bar = self.suggestionBar else { return }
                self.showingGlideCandidates = true
                for candidate in candidates {
                    bar.addArrangedSubview(self.suggestionButton(candidate, accessibilityLabel: "Deslizamiento: " + candidate,
                                                        identifier: "wm.k.glide." + candidate) { [weak self] in
                        guard let self, self.glideEpoch == generation, self.glideAllowed,
                              self.textDocumentProxy.documentIdentifier == document else { return }
                        self.invalidateGlide()
                        self.editDocument { self.textDocumentProxy.insertText(candidate) }
                        self.refreshSuggestions()
                    })
                }
                bar.isHidden = false
                DispatchQueue.main.asyncAfter(deadline: .now() + 8) { [weak self] in
                    guard let self, self.glideEpoch == generation else { return }
                    self.invalidateGlide()
                }
            }
        }
    }

    func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
        guard let pan = gestureRecognizer as? UIPanGestureRecognizer else { return true }
        let velocity = pan.velocity(in: view)
        return WMSpaceCursor.isHorizontal(x: Double(velocity.x), y: Double(velocity.y))
    }

    @objc private func moveSpaceCursor(_ pan: UIPanGestureRecognizer) {
        switch pan.state {
        case .began:
            invalidateGlide(cancelTouch: true)
            spaceCursor = WMSpaceCursor()
            draggingSpace = true
            clearSuggestions()
        case .changed, .ended:
            let delta = spaceCursor.advance(to: Double(pan.translation(in: view).x))
            if delta != 0 { editDocument { textDocumentProxy.adjustTextPosition(byCharacterOffset: delta) } }
            if pan.state == .ended {
                draggingSpace = false
                refreshSuggestions()
            }
        case .cancelled, .failed:
            draggingSpace = false
            refreshSuggestions()
        default: break
        }
    }

    private func moveFromToolbar(by offset: Int) {
        guard view.window != nil, !showingSettings, !showingEmoji else { return }
        // The keyboard caused the move and host callbacks may be deferred.
        invalidateGlide(cancelTouch: true)
        alternatesPopup.dismiss()
        clearSuggestions()
        editDocument { textDocumentProxy.adjustTextPosition(byCharacterOffset: offset) }
    }

    private func currentToken(for purpose: WMContextPurpose) -> WMSuggestionPolicy.Snapshot? {
        let options = WMLocalWritingOptions(suggestions: suggestionsEnabled, correction: correctionEnabled)
        guard options.enables(purpose), WMNativeSuggestions.available(for: language.suggestionLanguage), !symbols, !showingSettings, !showingEmoji else { return nil }
        let proxy = textDocumentProxy
        guard proxy.keyboardType == .default, proxy.isSecureTextEntry != true,
              proxy.autocorrectionType != .no else { return nil }
        // Capture only the category, and only if the policy evaluates right
        // context. Never log typed text, selected text, or candidate contents.
        func rightContext() -> String? {
            let right = proxy.documentContextAfterInput
            #if DEBUG
            if case .correction = purpose {
                let category = right.map { $0.isEmpty ? "empty" : "nonempty" } ?? "unavailable"
                activationLog.notice("WM correction: right context \(category, privacy: .public)")
            }
            #endif
            return right
        }
        return WMSuggestionPolicy.snapshot(after: rightContext(),
                                           selection: proxy.selectedText,
                                           before: proxy.documentContextBeforeInput,
                                           purpose: purpose,
                                           language: language.suggestionLanguage)
    }

    private func suggestionButton(_ title: String, accessibilityLabel: String, identifier: String,
                                  action: @escaping () -> Void) -> UIButton {
        let control = button(title, accessibilityLabel: accessibilityLabel, identifier: identifier, action: action)
        if let fill = palette?.suggestionFill { control.backgroundColor = fill }
        return control
    }

    private func clearSuggestions() {
        suggestionEpoch &+= 1
        showingGlideCandidates = false
        guard let bar = suggestionBar else { return }
        for child in bar.arrangedSubviews { child.removeFromSuperview() }
        bar.isHidden = !glideAllowed
    }

    private func refreshSuggestions() {
        clearSuggestions()
        guard let bar = suggestionBar, let context = currentToken(for: .suggestions) else { return }
        let candidates = WMNativeSuggestions.candidates(for: context.token, language: language.suggestionLanguage).filter {
            !context.appendOnly || WMSuggestionPolicy.explicitSuffix($0, to: context) != nil
        }
        guard !candidates.isEmpty else { return }
        bar.isHidden = false
        let generation = suggestionEpoch
        for candidate in candidates {
            // Only candidates reach the UI; do not retain the document token.
            bar.addArrangedSubview(suggestionButton(candidate, accessibilityLabel: "Sugerencia: " + candidate,
                                                 identifier: "wm.k.suggestion." + candidate) { [weak self] in
                guard let self, self.suggestionEpoch == generation, self.viewIfLoaded?.window != nil,
                      let live = self.currentToken(for: .suggestions),
                      WMNativeSuggestions.candidates(for: live.token, language: self.language.suggestionLanguage).contains(candidate) else { return }
                if live.appendOnly {
                    guard let suffix = WMSuggestionPolicy.explicitSuffix(candidate, to: live) else { return }
                    self.editDocument { self.textDocumentProxy.insertText(suffix) }
                    self.refreshSuggestions()
                    return
                }
                self.editDocument {
                    let proxy = self.textDocumentProxy
                    for _ in live.token { proxy.deleteBackward() }
                    proxy.insertText(candidate + (live.atEnd ? " " : ""))
                }
                self.refreshSuggestions()
            })
        }
    }

    private func key(_ title: String, _ action: String, _ width: Double = 1) -> WMKey {
        WMKey(label: title, action: .init(type: action), width: width)
    }
    private func switchLayout(to choice: WMKeyboardLanguage) {
        language = choice
        primaryLanguage = choice.rawValue
        shifted = false
        symbols = false
        extendedSymbols = false
        showingEmoji = false
        clearSuggestions()
    }

    private func bottomRow(french: Bool? = nil) -> [WMKey] {
        let french = french ?? (language == .french)
        let period = french ? WMKeyboardLanguage.frenchHolds["."] : ["…", ",", "?", "!", ":", ";", "।"]
        let comma = WMKey(label: ",", longPress: ["!", "?"])
        let globe = key("🌐", "language_switch")
        var row = [key(symbols ? "ABC" : "?123", "symbols", 1.5)]
        if symbols && allowsEmoji {
            row += [key("☺", "emoji"), comma, globe]
            row.append(key(" ", "space", needsInputModeSwitchKey ? 3 : 4))
        } else {
            row += [comma, globe, key(" ", "space", 4)]
        }
        row += [WMKey(label: ".", longPress: period), key("⏎", "enter", 1.5)]
        return row
    }

    private func rows() -> [[WMKey]] {
        func textKey(_ symbol: WMKeyboardLanguage.SymbolKey) -> WMKey {
            WMKey(label: symbol.title, longPress: symbol.holds.isEmpty ? nil : symbol.holds)
        }
        let showNumberRow = renderedNumberRow && textDocumentProxy.keyboardType == .default
        if !symbols {
            let letters: [[WMKey]]
            if language != .esLatam {
                let layout = language == .french ? WMKeyboardLanguage.frenchRows : WMKeyboardLanguage.englishRows
                let holds = language == .french ? WMKeyboardLanguage.frenchHolds : WMKeyboardLanguage.englishHolds
                var rows = layout.map { line in
                    line.map { letter -> WMKey in
                        let label = String(letter)
                        return WMKey(label: label, longPress: holds[label])
                    }
                }
                rows[2].insert(key("⇧", "shift", 1.5), at: 0)
                rows[2].append(key("⌫", "delete", 1.5))
                rows.append(bottomRow())
                letters = rows
            } else {
                letters = spanishLetters
            }
            return showNumberRow ? [WMKeyboardLanguage.digitRow.map(textKey)] + letters : letters
        }
        var rows = language.symbolGrid(extended: extendedSymbols, numberRow: showNumberRow).map { $0.map(textKey) }
        rows[rows.count - 1].insert(key(extendedSymbols ? "?123" : "=\\<", "symbols_page", 1.5), at: 0)
        rows[rows.count - 1].append(key("⌫", "delete", 1.5))
        rows.append(bottomRow())
        return rows
    }
    private func button(_ title: String, accessibilityLabel: String? = nil, identifier: String? = nil, icon: String? = nil,
                        keyFace: Bool = false, action: @escaping () -> Void) -> UIButton {
        let b: UIButton = keyFace ? WMHintKeyButton(type: .system) : UIButton(type: .system)
        b.setTitle(title, for: .normal)
        b.titleLabel?.font = .systemFont(ofSize: 19, weight: .medium)
        b.titleLabel?.adjustsFontSizeToFitWidth = true
        b.titleLabel?.minimumScaleFactor = 0.65
        b.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        if let accessibilityLabel { b.accessibilityLabel = accessibilityLabel }
        b.accessibilityIdentifier = identifier
        b.setTitleColor(palette?.text ?? (dark ? .white : .black), for: .normal)
        b.backgroundColor = palette?.key ?? (dark ? UIColor(white: 0.25, alpha: 1) : .white)
        if let icon, let artwork = toolbarArtwork(icon) {
            b.accessibilityLabel = accessibilityLabel ?? title
            b.setTitle(nil, for: .normal)
            b.setImage(artwork, for: .normal)
            b.tintColor = palette?.text ?? (dark ? .white : .black)
        }
        b.layer.cornerRadius = CGFloat(corners.radius)
        b.layer.masksToBounds = true
        if animateKeys && !UIAccessibility.isReduceMotionEnabled {
            b.addAction(UIAction { [weak b] _ in
                UIView.animate(withDuration: 0.07) { b?.transform = CGAffineTransform(scaleX: 0.93, y: 0.93) }
            }, for: .touchDown)
            b.addAction(UIAction { [weak b] _ in
                UIView.animate(withDuration: 0.12) { b?.transform = .identity }
            }, for: [.touchUpInside, .touchUpOutside, .touchCancel, .touchDragExit])
        }
        b.addAction(UIAction { _ in action() }, for: .touchUpInside)
        return b
    }
    private func toolbarArtwork(_ icon: String) -> UIImage? {
        let original = ["square.grid.2x2": "grid", "face.smiling": "emoji", "gearshape": "settings",
                        "delete.left": "backspace", "return.left": "return", "chevron.down": "hide",
                        "arrow.left": "left", "arrow.right": "right", "globe": "globe",
                        "plus.forwardslash.minus": "calculate", "number": "functions",
                        "arrow.left.and.right": "cursor", "slider.horizontal.3": "tune"]
        if let name = original[icon], let image = UIImage(named: "wm-" + name) {
            return image.withRenderingMode(.alwaysTemplate)
        }
        return UIImage(systemName: icon, withConfiguration: UIImage.SymbolConfiguration(pointSize: 18, weight: .medium))
    }

    private func drawToolCircle(behind control: UIButton) -> UIView {
        control.backgroundColor = .clear
        let tile = UIView()
        tile.isAccessibilityElement = false
        let face = UIView()
        face.isUserInteractionEnabled = false
        face.isAccessibilityElement = false
        face.translatesAutoresizingMaskIntoConstraints = false
        let diameter = CGFloat(WMKeyboardDimensions.preferredToolDiameter)
        let toolRadius = shapeOverrides[.tool].map { CGFloat($0) } ?? diameter / 2
        if toolRadius > 0, let colors = themeOverrides.colors(for: .toolbar) {
            control.tintColor = colors.ink
            control.setTitleColor(colors.ink, for: .normal)
        }
        face.backgroundColor = themeOverrides.colors(for: .toolbar)?.fill ?? palette?.toolFill ?? (dark ? UIColor(white: 0.15, alpha: 1) : UIColor(white: 0.91, alpha: 1))
        face.layer.cornerRadius = toolRadius
        face.isHidden = toolRadius == 0
        // UIKit owns the button's internal title/image order. Keep the
        // decoration behind the whole button, not inside its content view.
        tile.addSubview(face)
        tile.addSubview(control)
        control.translatesAutoresizingMaskIntoConstraints = false
        let preferredHeight = face.heightAnchor.constraint(equalToConstant: diameter)
        preferredHeight.priority = .defaultHigh
        NSLayoutConstraint.activate([
            preferredHeight,
            face.heightAnchor.constraint(lessThanOrEqualTo: tile.heightAnchor),
            face.widthAnchor.constraint(lessThanOrEqualTo: tile.widthAnchor),
            face.centerXAnchor.constraint(equalTo: tile.centerXAnchor),
            face.centerYAnchor.constraint(equalTo: tile.centerYAnchor),
            face.widthAnchor.constraint(equalTo: face.heightAnchor),
            control.leadingAnchor.constraint(equalTo: tile.leadingAnchor),
            control.trailingAnchor.constraint(equalTo: tile.trailingAnchor),
            control.topAnchor.constraint(equalTo: tile.topAnchor),
            control.bottomAnchor.constraint(equalTo: tile.bottomAnchor),
        ])
        return tile
    }

    private func configureSwitchKey(_ button: UIButton) {
        button.accessibilityLabel = "Cambiar teclado"
        if let globe = toolbarArtwork("globe") {
            button.setTitle(nil, for: .normal)
            button.setImage(globe, for: .normal)
            button.tintColor = palette?.modifierText ?? (dark ? .white : .label)
        }
        button.addTarget(self, action: #selector(handleInputModeList(from:with:)), for: .allTouchEvents)
    }

    private var allowsEmoji: Bool {
        let proxy = textDocumentProxy
        return proxy.keyboardType == .default && proxy.isSecureTextEntry != true
    }

    private func editFromEmoji(_ action: () -> Void) {
        guard allowsEmoji else {
            showingEmoji = false
            render()
            return
        }
        editDocument(action)
    }

    private func render(closingTo closeTarget: String? = nil, refreshContext: Bool = true) {
        alternatesPopup.dismiss()
        dark = initialRenderedTheme.isAlwaysDark || themeMode.resolvesDark(systemDark: traitCollection.userInterfaceStyle == .dark)
        invalidateGlide(cancelTouch: true)
        glideLetters = []
        spaceKeyView = nil
        glide?.isEnabled = glideAllowed
        palette = initialRenderedTheme == .automatic ? nil : initialRenderedTheme.palette(dark: dark)
        let emojiAllowed = allowsEmoji
        renderedEmojiAllowed = emojiAllowed
        if showingEmoji && !emojiAllowed { showingEmoji = false }
        secondaryToolbarRendered = secondaryToolbar.shown(
            ordinaryField: emojiAllowed, typingSurface: !showingSettings && !showingEmoji)
        updateKeyboardHeight()
        let panel = showingSettings ? String(describing: settingsPanel) : (showingEmoji ? "emoji" : nil)
        let previousPanel = renderedPanel
        renderedPanel = panel
        let panelChanged = panel != previousPanel
        let openerID: String?
        switch panel ?? "" {
        case "root": openerID = "wm.k.settings"
        case "toolbox": openerID = "wm.k.toolbox"
        case "toolboxCalculator": openerID = "wm.k.toolbox.calculator"
        case "toolboxCursor": openerID = "wm.k.toolbox.cursor"
        case "toolboxPersonal": openerID = "wm.k.toolbox.personal"
        case "emoji": openerID = previousPanel == "toolbox" ? "wm.k.toolbox.emoji" : "wm.k.emoji.open"
        case "toolbar": openerID = previousPanel == "toolbox" ? "wm.k.toolbox.customize" : "wm.k.settings.toolbar"
        case "themes": openerID = "wm.k.settings.themes"
        case "themeEditor": openerID = "wm.k.settings.appearance"
        case "visualCode": openerID = "wm.k.editor.visual-code"
        case "dimensions", "writing", "language": openerID = panel.map { "wm.k.settings." + $0 }
        default: openerID = nil
        }
        let motionAllowed = panelChanged && animateKeys && !UIAccessibility.isReduceMotionEnabled
        let outgoing = motionAllowed && closeTarget != nil && previousPanel != nil
            ? WMPanelReveal.bounds(of: stack.arrangedSubviews.dropFirst().first, in: view) : nil
        let animatePanel = motionAllowed && panel != nil && outgoing == nil
        let opener = animatePanel ? openerID.flatMap { WMPanelReveal.origin(for: $0, in: view, among: stack) } : nil
        panelReveal.cancel()
        defer {
            if let outgoing {
                view.layoutIfNeeded()
                let target = closeTarget.flatMap { WMPanelReveal.origin(for: $0, in: view, among: stack) }
                panelReveal.close(from: outgoing, to: target, in: view, enabled: animateKeys)
            } else if animatePanel, stack.arrangedSubviews.count > 1 {
                view.layoutIfNeeded()
                panelReveal.reveal(stack.arrangedSubviews[1], from: opener, in: view, enabled: animateKeys)
            }
        }
        let showSwitchKey = needsInputModeSwitchKey
        draggingSpace = false
        renderedSwitchKey = showSwitchKey
        let settingsOffset = settingsScroll?.contentOffset
        settingsScroll = nil
        suggestionBar = nil
        hideSwipe?.isEnabled = swipeToHide && !showingSettings && !showingEmoji
        toolbarSwipe?.isEnabled = false // Discard intent tied to the outgoing toolbar.
        toolbarSwipe?.isEnabled = allowsToolbarSwipe
        stack.removeFromSuperview()
        stack = UIStackView()
        stack.axis = .vertical
        stack.spacing = CGFloat(sizing.rowGap)
        stack.translatesAutoresizingMaskIntoConstraints = false
        view.backgroundColor = themeOverrides.colors(for: .board)?.fill ?? palette?.board ?? (dark ? UIColor(white: 0.12, alpha: 1) : UIColor(white: 0.86, alpha: 1))
        view.addSubview(stack)
        let inset = CGFloat(sizing.edgeInset(availableWidth: Double(view.bounds.width)))
        let left = stack.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: inset)
        let right = stack.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -inset)
        stackLeft = left
        stackRight = right
        NSLayoutConstraint.activate([
            left, right,
            stack.topAnchor.constraint(equalTo: view.topAnchor, constant: 5),
            stack.bottomAnchor.constraint(equalTo: view.bottomAnchor, constant: -5)])
        let toolbar = UIStackView()
        toolbarView = toolbar
        toolbar.spacing = 5
        toolbar.distribution = .fillEqually
        func addTool(_ control: UIButton) {
            toolbar.addArrangedSubview(!showingSettings && !showingEmoji ? drawToolCircle(behind: control) : control)
        }
        let nested = showingSettings && settingsPanel != .root
        let backTitle = nested ? "Volver" : (showingSettings ? "Teclado" : "Ajustes")
        let backID = nested ? "wm.k.settings.back" : (showingSettings ? "wm.k.done" : "wm.k.settings")
        let settingsControl = button(backTitle, identifier: backID, icon: showingSettings ? nil : "gearshape") { [weak self] in
            guard let self else { return }
            let closeTarget: String?
            switch self.showingSettings ? self.settingsPanel : nil {
            case .root?: closeTarget = "wm.k.settings"
            case .toolbox?: closeTarget = "wm.k.toolbox"
            case .toolboxCalculator?: closeTarget = "wm.k.toolbox.calculator"
            case .toolboxCursor?: closeTarget = "wm.k.toolbox.cursor"
            case .toolboxOrder?: closeTarget = "wm.k.toolbox.order"
            case .toolboxPersonal?: closeTarget = "wm.k.toolbox.personal"
            case .toolbar?: closeTarget = "wm.k.settings.toolbar"
            case .themes?: closeTarget = "wm.k.settings.themes"
            case .themeEditor?: closeTarget = "wm.k.settings.appearance"
            case .themeRGB?: closeTarget = "wm.k.editor.rgb.open"
            case .visualCode?: closeTarget = "wm.k.editor.visual-code"
            case .dimensions?: closeTarget = "wm.k.settings.dimensions"
            case .writing?: closeTarget = "wm.k.settings.writing"
            case .language?: closeTarget = "wm.k.settings.language"
            case nil: closeTarget = nil
            }
            let fromTool = self.settingsPanel == .toolboxCalculator || self.settingsPanel == .toolboxCursor || self.settingsPanel == .toolboxOrder || self.settingsPanel == .toolboxPersonal
            if self.settingsPanel == .toolboxPersonal { self.closePersonalEntries() }
            if self.settingsPanel == .visualCode { self.clearVisualCode() }
            if self.settingsPanel == .toolbox { self.resetToolboxFolderPanel() }
            if !nested || self.settingsPanel == .toolbox { self.showingSettings.toggle() }
            self.confirmingToolbarReset = false
            self.settingsScroll = nil
            self.settingsPanel = fromTool ? .toolbox : ((self.settingsPanel == .themeRGB || self.settingsPanel == .visualCode) ? .themeEditor : .root)
            self.showingEmoji = false
            self.render(closingTo: closeTarget)
        }
        if showingSettings || showingEmoji {
            addTool(settingsControl)
        } else {
            addTool(button("Herramientas", identifier: "wm.k.toolbox",
                                              icon: "square.grid.2x2") { [weak self] in
                guard let self else { return }
                self.showingSettings = true
                self.openSettingsPanel(.toolbox)
            })
        }
        if !showingSettings && !showingEmoji {
            for tool in secondaryToolbar.primaryItems(
                toolbarOrder.active, ordinaryField: emojiAllowed, rowVisible: secondaryToolbarRendered
            ) {
                switch tool {
                case .emoji where emojiAllowed:
                    addTool(button("☺︎", accessibilityLabel: "Emojis", identifier: "wm.k.emoji.open", icon: "face.smiling") { [weak self] in
                        self?.showingEmoji = true
                        self?.shifted = false
                        self?.render()
                    })
                case .cursor:
                    addTool(button("←", accessibilityLabel: "Mover cursor a la izquierda", identifier: "wm.k.cursor.left", icon: "arrow.left") { [weak self] in self?.moveFromToolbar(by: -1) })
                    addTool(button("→", accessibilityLabel: "Mover cursor a la derecha", identifier: "wm.k.cursor.right", icon: "arrow.right") { [weak self] in self?.moveFromToolbar(by: 1) })
                case .symbols:
                    addTool(button(symbols ? "ABC" : "123",
                                                      accessibilityLabel: symbols ? "Volver a letras" : "Mostrar números y símbolos",
                                                      identifier: "wm.k.toolbar.symbols") { [weak self] in
                        self?.symbols.toggle()
                        self?.extendedSymbols = false
                        self?.render()
                    })
                default: break
                }
            }
            addTool(settingsControl)
        }
        if showingSettings && showSwitchKey {
            let switchKey = button("🌐") {}
            configureSwitchKey(switchKey)
            addTool(switchKey)
        }
        addTool(button("Ocultar", accessibilityLabel: "Ocultar teclado", identifier: "wm.k.hide", icon: "chevron.down") { [weak self] in self?.hideKeyboard() })
        stack.addArrangedSubview(toolbar)
        toolbar.heightAnchor.constraint(equalToConstant: showingSettings ? 36 : 40).isActive = true
        if secondaryToolbarRendered { addSecondaryToolbar() }
        if showingSettings {
            if settingsPanel == .toolboxPersonal {
                renderPersonalEntries(offset: settingsOffset)
                return
            }
            if settingsPanel == .toolbox || settingsPanel == .toolboxCalculator || settingsPanel == .toolboxCursor || settingsPanel == .toolboxOrder {
                renderToolbox(offset: settingsOffset)
                return
            }
            if settingsPanel == .toolbar {
                renderToolbarSettings(offset: settingsOffset)
                return
            }
            if settingsPanel == .themes {
                renderThemeGallery(offset: settingsOffset)
                return
            }
            if settingsPanel == .visualCode {
                renderVisualCode(offset: settingsOffset)
                return
            }
            if settingsPanel == .themeRGB {
                renderThemeRGBEditor(offset: settingsOffset)
                return
            }
            if settingsPanel == .language {
                renderLanguageSettings(offset: settingsOffset)
                return
            }
            if settingsPanel == .dimensions || settingsPanel == .themeEditor || settingsPanel == .writing {
                renderDetailedSettings(settingsPanel, offset: settingsOffset)
                return
            }
            var settings: [(String, () -> Void)] = [
                ("Tema: " + themeMode.label, { [weak self] in
                    guard let self else { return }
                    self.themeMode = self.themeMode.next
                    self.dark = self.themeMode.resolvesDark(systemDark: self.traitCollection.userInterfaceStyle == .dark)
                }),
                ("Acento: " + ["azul", "morado", "turquesa", "naranja"][accent], { [weak self] in guard let self else { return }; self.accent = (self.accent + 1) % 4 }),
                ("Esquinas: " + corners.label, { [weak self] in
                    guard let self else { return }; self.corners = self.corners.next
                }),
                (animateKeys ? "Animación: sí" : "Animación: no", { [weak self] in self?.animateKeys.toggle() }),
                (punctuationSpace ? "Espacio tras signos: sí" : "Espacio tras signos: no", { [weak self] in self?.punctuationSpace.toggle() })
            ]
            if WMNativeSuggestions.available {
                settings.append(("Sugerencias locales: " + (suggestionsEnabled ? "sí" : "no"),
                                 { [weak self] in self?.suggestionsEnabled.toggle() }))
                settings.append(("Corregir al pulsar espacio: " + (correctionEnabled ? "sí" : "no"),
                                 { [weak self] in self?.correctionEnabled.toggle() }))
            }
            settings.append(("Borde de teclas: " + (keyOutline ? "sí" : "no"), { [weak self] in self?.keyOutline.toggle() }))
            settings.append(("Deslizar espacio: " + (cursorDrag ? "sí" : "no"), { [weak self] in self?.cursorDrag.toggle() }))
            settings.append(("Fila numérica: " + (numberRow ? "sí" : "no"), { [weak self] in self?.numberRow.toggle() }))
            settings.append(("Flechas del cursor: " + (toolbarOrder.enabled.contains(.cursor) ? "sí" : "no"), { [weak self] in self?.toolbarOrder.toggle(.cursor) }))
            if themePreset != .automatic {
                // The previous four-color override is retained for Original.
                settings.removeAll { $0.0.hasPrefix("Acento:") }
            }
            settings.append(("Ocultar desde espacio: " + (swipeToHide ? "sí" : "no"), { [weak self] in self?.swipeToHide.toggle() }))
            settings.append(("Restablecer apariencia", { [weak self] in
                guard let self else { return }
                self.themePreset = .automatic
                self.themeOverrides = WMThemeOverrides()
                self.shapeOverrides = WMThemeShapeOverrides()
                self.pressedOverrides = WMThemePressedOverrides()
                self.themeMode = .system
                self.dark = self.themeMode.resolvesDark(systemDark: self.traitCollection.userInterfaceStyle == .dark)
                self.accent = 0
                self.corners = .standard
                self.keyOutline = false
                self.largeKeyLabels = false
                self.strongerKeyContrast = false
                self.cornerHints = true
                self.keyHintStyle = WMKeyHintStyle()
                self.animateKeys = true
            }))
            var controls: [UIView] = settings.map { title, change in
                button(title) { [weak self] in change(); self?.persist(); self?.render() }
            }
            controls.append(button("Galería de temas · " + themePreset.title, identifier: "wm.k.settings.themes") { [weak self] in
                self?.openSettingsPanel(.themes)
            })
            controls.append(button("Personalizar barra", identifier: "wm.k.settings.toolbar") { [weak self] in
                self?.openSettingsPanel(.toolbar)
            })
            for (title, panel, id) in [("Editor de tema", SettingsPanel.themeEditor, "appearance"),
                                       ("Dimensiones", SettingsPanel.dimensions, "dimensions"),
                                       ("Escritura y gestos", SettingsPanel.writing, "writing"),
                                       ("Idiomas", SettingsPanel.language, "language")] {
                controls.append(button(title, identifier: "wm.k.settings." + id) { [weak self] in
                    self?.openSettingsPanel(panel)
                })
            }
            addSettingsScroll(controls, offset: settingsOffset)
            return
        }
        if showingEmoji {
            let panel = WMEmojiPanel(category: emojiCategory, makeButton: { [weak self] title, label, identifier, handler in
                self?.button(title, accessibilityLabel: label, identifier: identifier, action: handler) ?? UIButton(type: .system)
            }, selectCategory: { [weak self] category in
                self?.emojiCategory = category
                self?.render()
            }, insertGlyph: { [weak self] glyph in
                guard let self else { return }
                self.editFromEmoji { self.textDocumentProxy.insertText(glyph) }
            })
            stack.addArrangedSubview(panel)
            let actions = UIStackView()
            actions.spacing = 5
            actions.distribution = .fillEqually
            actions.addArrangedSubview(button("ABC", accessibilityLabel: "Volver a las letras", identifier: "wm.k.emoji.close") { [weak self] in
                self?.showingEmoji = false
                self?.symbols = false
                self?.render(closingTo: "wm.k.emoji.open")
            })
            if showSwitchKey {
                let switchKey = button("🌐") {}
                configureSwitchKey(switchKey)
                actions.addArrangedSubview(switchKey)
            }
            actions.addArrangedSubview(button("espacio", identifier: "wm.k.emoji.space") { [weak self] in
                guard let self else { return }
                self.editFromEmoji { self.textDocumentProxy.insertText(" ") }
            })
            actions.addArrangedSubview(button("⌫", accessibilityLabel: "Borrar", identifier: "wm.k.emoji.delete") { [weak self] in
                guard let self else { return }
                self.editFromEmoji { self.textDocumentProxy.deleteBackward() }
            })
            stack.addArrangedSubview(actions)
            actions.heightAnchor.constraint(equalToConstant: 36).isActive = true
            return
        }
        if glideAllowed || (suggestionsEnabled && WMNativeSuggestions.available(for: language.suggestionLanguage)) {
            let suggestions = UIStackView()
            suggestions.spacing = 4
            suggestions.distribution = .fillEqually
            suggestions.isHidden = !glideAllowed
            stack.addArrangedSubview(suggestions)
            let height = suggestions.heightAnchor.constraint(equalToConstant: 32)
            height.priority = .defaultHigh
            height.isActive = true
            suggestionBar = suggestions
        }
        var previous: UIStackView?
        for keys in rows() {
            let row = UIStackView()
            row.spacing = CGFloat(sizing.columnGap)
            stack.addArrangedSubview(row)
            if let previous { row.heightAnchor.constraint(equalTo: previous.heightAnchor).isActive = true }
            previous = row
            var first: (UIButton, CGFloat)?
            for item in keys {
                let action = item.action?.type
                if action == "language_switch" && !showSwitchKey { continue }
                let title = item.action?.type == "space" ? language.spacebarTitle : (shifted && item.action == nil && !symbols ? item.label.uppercased() : item.label)
                let identifier = action.map { "wm.k.action." + $0 } ?? ("wm.k.letter." + item.label)
                let icon: String?
                switch action {
                case "shift": icon = shifted ? "shift.fill" : "shift"
                case "delete": icon = "delete.left"
                case "enter": icon = "return.left"
                case "emoji": icon = "face.smiling"
                default: icon = nil
                }
                let b = button(title, identifier: identifier, icon: icon, keyFace: !(item.longPress ?? []).isEmpty) { [weak self] in
                    self?.press(item)
                }
                b.titleLabel?.font = .systemFont(ofSize: action == nil ? 23 : 16, weight: .regular)
                if ["shift", "delete", "enter", "symbols", "symbols_page", "emoji", "language_switch"].contains(item.action?.type ?? "") {
                    if action == "enter" {
                        b.backgroundColor = palette?.enter ?? accentColor
                        b.setTitleColor(palette?.enterText ?? .white, for: .normal)
                        b.tintColor = palette?.enterText ?? .white
                    } else {
                        let ink = palette?.modifierText ?? (dark ? UIColor(white: 0.92, alpha: 1) : UIColor(white: 0.19, alpha: 1))
                        b.backgroundColor = palette?.modifier ?? (dark ? UIColor(white: 0.105, alpha: 1) : UIColor(white: 0.78, alpha: 1))
                        b.setTitleColor(ink, for: .normal)
                        b.tintColor = ink
                    }
                }
                if action == "space", let palette {
                    b.backgroundColor = palette.space
                    b.setTitleColor(palette.spaceText, for: .normal)
                }
                let shapeRole = WMThemeShapeRole.keyRole(action: action)
                b.layer.cornerRadius = CGFloat(shapeOverrides.radius(for: shapeRole, baseKeyRadius: corners.radius))
                let colorRole: WMThemeColorRole?
                switch action {
                case "enter": colorRole = .enter
                case "space": colorRole = .space
                case "shift", "delete", "symbols", "symbols_page", "emoji", "language_switch": colorRole = .modifiers
                case nil: colorRole = .letters
                default: colorRole = nil
                }
                if let colorRole, let colors = themeOverrides.colors(for: colorRole) {
                    b.backgroundColor = colors.fill
                    b.setTitleColor(colors.ink, for: .normal)
                    b.tintColor = colors.ink
                }
                switch action {
                case "language_switch": configureSwitchKey(b)
                case "shift":
                    b.accessibilityLabel = "Mayúsculas"
                    if shifted { b.accessibilityTraits.insert(.selected) }
                case "space":
                    b.accessibilityLabel = "espacio"
                    spaceKeyView = b
                    if cursorDrag {
                        let pan = UIPanGestureRecognizer(target: self, action: #selector(moveSpaceCursor(_:)))
                        pan.maximumNumberOfTouches = 1
                        pan.delegate = self
                        b.addGestureRecognizer(pan)
                        b.accessibilityHint = "Desliza a los lados para mover el cursor."
                    }
                case "emoji":
                    b.accessibilityLabel = "Emojis"
                    b.isEnabled = emojiAllowed
                case "delete": b.accessibilityLabel = "Borrar"
                case "enter": b.accessibilityLabel = "Salto de línea"
                case "symbols": b.accessibilityLabel = symbols ? "Mostrar letras" : "Mostrar números y símbolos"
                case "symbols_page": b.accessibilityLabel = extendedSymbols ? "Símbolos principales" : "Más caracteres especiales"
                default: break
                }
                if largeKeyLabels && action == nil {
                    b.titleLabel?.font = .systemFont(ofSize: 23, weight: .semibold)
                }
                if strongerKeyContrast, action == nil || action == "space" {
                    b.backgroundColor = dark ? .black : .white
                    b.setTitleColor(dark ? .white : .black, for: .normal)
                    b.layer.borderWidth = 1
                    b.layer.borderColor = (dark ? UIColor(white: 0.65, alpha: 1) : UIColor(white: 0.40, alpha: 1)).cgColor
                }
                if keyOutline {
                    b.layer.borderWidth = 1
                    b.layer.borderColor = UIColor(white: dark ? 0.72 : 0.35, alpha: 1).cgColor
                }
                if action == nil, WMGlideSession.normalizedKey(item.label) != nil {
                    glideLetters.append((b, item.label, item.longPress ?? []))
                }
                if let values = item.longPress, !values.isEmpty {
                    alternatesPopup.register(b, glyphs: values, timing: alternateHoldTiming)
                    b.accessibilityHint = "Mantén pulsado para ver caracteres alternativos."
                    if cornerHints, let hint = values.first, hint.count <= 2 {
                        let ink = b.titleColor(for: .normal)?.withAlphaComponent(strongerKeyContrast ? 1 : 0.62)
                        (b as? WMHintKeyButton)?.configureHint(hint, style: keyHintStyle, ink: ink)
                    }
                }
                // UIKit resolves .highlighted itself and restores .normal on release
                // or cancellation (including glide and long-press recognizers).
                if !strongerKeyContrast || (action != nil && action != "space") {
                    let previewRole = WMThemePressedRole.keyRole(action: action)
                    if let colors = pressedOverrides[previewRole].colors {
                        b.setBackgroundImage(WMThemePressedArtwork.fill(pressedOverrides[previewRole]), for: .highlighted)
                        b.setTitleColor(colors.ink, for: .highlighted)
                        if let image = b.image(for: .normal) {
                            b.adjustsImageWhenHighlighted = false
                            b.setImage(image.withTintColor(colors.ink, renderingMode: .alwaysOriginal), for: .highlighted)
                        }
                    }
                }
                row.addArrangedSubview(b)
                let w = CGFloat(item.width ?? 1)
                if let first { b.widthAnchor.constraint(equalTo: first.0.widthAnchor, multiplier: w / first.1).isActive = true }
                else { first = (b, w) }
            }
        }
        if refreshContext { refreshSuggestions() }
        else { clearSuggestions() }
    }
    private func renderToolbox(offset: CGPoint?) {
        if settingsPanel == .toolboxOrder {
            renderToolboxOrder(offset: offset)
            return
        }
        if settingsPanel == .toolboxCalculator, allowsEmoji {
            let calculator = WMKeyboardCalculatorView(
                ink: palette?.text ?? (dark ? UIColor.white : UIColor.black),
                fill: palette?.key ?? (dark ? UIColor(white: 0.18, alpha: 1) : UIColor.white),
                accent: palette?.accent ?? accentColor,
                cornerRadius: CGFloat(corners.radius),
                insertResult: { [weak self] value in
                    guard let self, self.settingsPanel == .toolboxCalculator, self.allowsEmoji else { return }
                    self.editDocument { self.textDocumentProxy.insertText(value) }
                    self.showingSettings = false
                    self.settingsPanel = .root
                    self.render()
                })
            addSettingsScroll([calculator], offset: offset)
            return
        }
        if settingsPanel == .toolboxCursor, allowsEmoji {
            let left = button("Izquierda", identifier: "wm.k.toolbox.cursor.left", icon: "arrow.left") { [weak self] in
                guard let self, self.allowsEmoji else { return }
                self.textDocumentProxy.adjustTextPosition(byCharacterOffset: -1)
            }
            let right = button("Derecha", identifier: "wm.k.toolbox.cursor.right", icon: "arrow.right") { [weak self] in
                guard let self, self.allowsEmoji else { return }
                self.textDocumentProxy.adjustTextPosition(byCharacterOffset: 1)
            }
            let wordLeft = button("Palabra anterior", identifier: "wm.k.toolbox.cursor.word-left") { [weak self] in
                self?.moveToolboxCursorByWord(.backward)
            }
            let wordRight = button("Palabra siguiente", identifier: "wm.k.toolbox.cursor.word-right") { [weak self] in
                self?.moveToolboxCursorByWord(.forward)
            }
            for key in [wordLeft, wordRight] {
                key.accessibilityHint = "Usa solamente el contexto inmediato para seguir la palabra."
            }
            addSettingsScroll([toolboxRow([left, right]), toolboxRow([wordLeft, wordRight])], offset: offset)
            return
        }
        let ordinary = allowsEmoji
        let visible = secondaryToolbar.toolboxItems(
            toolboxOrder.visible(ordinaryField: ordinary), ordinaryField: ordinary,
            rowVisible: secondaryToolbarRendered)
        if !ordinary { resetToolboxFolderPanel() }
        if settingsPanel == .toolbox, ordinary, toolboxFolderPanel == .editing {
            renderToolboxFolderEditor(offset: offset)
            return
        }
        func tile(_ item: WMToolboxOrder.Item) -> UIView {
            switch item {
            case .emoji:
                return toolboxTile(item.title, icon: "face.smiling", id: item.rawValue) { [weak self] in
                    guard let self, self.allowsEmoji else { return }
                    self.resetToolboxFolderPanel()
                    self.settingsPanel = .root
                    self.showingSettings = false
                    self.showingEmoji = true
                    self.shifted = false
                    self.render()
                }
            case .calculator:
                return toolboxTile(item.title, icon: "plus.forwardslash.minus", id: item.rawValue) { [weak self] in
                    guard let self, self.allowsEmoji else { return }
                    self.openSettingsPanel(.toolboxCalculator)
                }
            case .cursor:
                return toolboxTile(item.title, icon: "arrow.left.and.right", id: item.rawValue) { [weak self] in
                    guard let self, self.allowsEmoji else { return }
                    self.openSettingsPanel(.toolboxCursor)
                }
            case .symbols:
                return toolboxTile(item.title, icon: "number", id: item.rawValue) { [weak self] in
                    guard let self else { return }
                    self.resetToolboxFolderPanel()
                    self.settingsPanel = .root
                    self.showingSettings = false
                    self.symbols = true
                    self.extendedSymbols = false
                    self.render()
                }
            }
        }
        var tools: [UIView] = []
        for cell in toolboxFolder.cells(visible: visible, ordinaryField: ordinary) {
            switch cell {
            case let .tool(item):
                tools.append(tile(item))
            case let .folder(members):
                let expanded = toolboxFolderPanel == .expanded
                tools.append(toolboxTile(expanded ? "Cerrar carpeta" : "Abrir carpeta", icon: "folder", id: "folder.open") { [weak self] in
                    guard let self, self.settingsPanel == .toolbox, self.allowsEmoji else { return }
                    self.toolboxFolderPanel = self.toolboxFolderPanel == .expanded ? .collapsed : .expanded
                    self.render()
                })
                if expanded { tools += members.map(tile) }
            }
        }
        if settingsPanel == .toolbox, ordinary {
            tools.append(toolboxTile("Editar carpeta", icon: "folder.badge.plus", id: "folder.edit") { [weak self] in
                guard let self, self.settingsPanel == .toolbox, self.allowsEmoji else { return }
                self.toolboxFolderDraft = Set(self.toolboxFolder.members)
                self.toolboxFolderPanel = .editing
                self.settingsScroll = nil
                self.render()
            })
        }
        if allowsPersonalEntries {
            tools.append(toolboxTile("Entradas personales", icon: "book.closed", id: "personal") { [weak self] in
                self?.openPersonalEntries()
            })
        }
        tools.append(toolboxTile("Editar barra", icon: "slider.horizontal.3", id: "customize") { [weak self] in
            self?.openSettingsPanel(.toolbar)
        })
        tools.append(toolboxTile("Orden del panel", icon: "arrow.up.arrow.down", id: "order") { [weak self] in
            self?.openSettingsPanel(.toolboxOrder)
        })
        let rows = stride(from: 0, to: tools.count, by: 3).map { index in
            let slice = Array(tools[index..<min(index + 3, tools.count)])
            return toolboxRow(slice + (slice.count..<3).map { _ in UIView() })
        }
        addSettingsScroll(rows, offset: offset)
    }

    private func resetToolboxFolderPanel() {
        toolboxFolderPanel = .collapsed
        toolboxFolderDraft = []
    }

    private func renderToolboxFolderEditor(offset: CGPoint?) {
        func action(_ title: String, _ id: String, _ work: @escaping (KeyboardViewController) -> Void) -> UIButton {
            button(title, identifier: "wm.k.toolbox.folder." + id) { [weak self] in
                guard let self, self.settingsPanel == .toolbox, self.toolboxFolderPanel == .editing,
                      self.allowsEmoji, self.view.window != nil else { return }
                work(self)
            }
        }
        let members = toolboxOrder.items
        var rows: [UIView] = members.map { item in
            let included = toolboxFolderDraft.contains(item)
            let control = action((included ? "Quitar " : "Añadir ") + item.title, "member." + item.rawValue) { keyboard in
                if !keyboard.toolboxFolderDraft.insert(item).inserted { keyboard.toolboxFolderDraft.remove(item) }
                keyboard.render()
            }
            if included { control.accessibilityTraits.insert(.selected) }
            return control
        }
        let save = action("Guardar carpeta", "save") { keyboard in
            let selected = members.filter { keyboard.toolboxFolderDraft.contains($0) }
            guard selected.count >= 2 else { return }
            keyboard.toolboxFolder = WMToolboxFolder(stored: selected.map(\.rawValue))
            keyboard.persist()
            keyboard.resetToolboxFolderPanel()
            keyboard.settingsScroll = nil
            keyboard.render()
        }
        save.isEnabled = toolboxFolderDraft.count >= 2
        rows.append(save)
        if !toolboxFolder.members.isEmpty {
            rows.append(action("Disolver carpeta", "dissolve") { keyboard in
                keyboard.toolboxFolder = WMToolboxFolder()
                keyboard.persist()
                keyboard.resetToolboxFolderPanel()
                keyboard.settingsScroll = nil
                keyboard.render()
            })
        }
        rows.append(action("Cancelar", "cancel") { keyboard in
            keyboard.resetToolboxFolderPanel()
            keyboard.settingsScroll = nil
            keyboard.render()
        })
        addSettingsScroll(rows, offset: offset)
    }

    // This route does not read surrounding text and never calls deleteBackward.
    private var personalSession: WMPersonalSessionFence?
    private var personalPanelNeedsRefresh = false
    private var personalCatalog: WMPersonalEntries?
    private var personalPreviewID: String?
    private var personalDraft: PersonalDraft?
    private var personalStatus: String?
    private var personalErasing = false
    private var personalUnreadable = false
    private var personalPage = 0
    private static let personalPageSize = 8

    private struct PersonalDraft {
        var previous: String?
        var kind: WMPersonalEntries.Kind = .word
        var key = ""
        var phrase = ""
        var editingPhrase = false
        var punctuation = false
        var uppercase = false
    }

    private var personalStore: WMPersonalEntryStore? {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            .map { WMPersonalEntryStore(applicationSupport: $0, scope: .keyboardExtension) }
    }

    private var allowsPersonalEntries: Bool {
        let proxy = textDocumentProxy
        guard proxy.keyboardType == .default, proxy.isSecureTextEntry == false else { return false }
        let type = proxy.textContentType
        return type != .password && type != .newPassword && type != .oneTimeCode
            && type != .emailAddress && type != .URL && type != .username
    }

    private func closePersonalEntries() {
        personalSession = nil
        personalCatalog = nil
        personalPreviewID = nil
        personalDraft = nil
        personalStatus = nil
        personalErasing = false
        personalUnreadable = false
        personalPage = 0
    }

    @discardableResult
    private func cancelPersonalEntriesForHostChange() -> Bool {
        guard settingsPanel == .toolboxPersonal else { return false }
        closePersonalEntries()
        settingsPanel = .toolbox
        // Redact immediately, including the accessibility subtree. Redraw
        // only in a did-change/appear callback, not during host transition.
        settingsScroll?.accessibilityElementsHidden = true
        settingsScroll?.isHidden = true
        settingsScroll = nil
        personalPanelNeedsRefresh = true
        return true
    }

    private func refreshCancelledPersonalPanel() -> Bool {
        guard personalPanelNeedsRefresh, isViewLoaded, view.window != nil else { return false }
        personalPanelNeedsRefresh = false
        render()
        return true
    }

    private func openPersonalEntries() {
        guard view.window != nil, allowsPersonalEntries, let store = personalStore else { return }
        closePersonalEntries()
        personalPanelNeedsRefresh = false
        personalSession = WMPersonalSessionFence(document: textDocumentProxy.documentIdentifier)
        do { personalCatalog = try store.load() }
        catch {
            personalUnreadable = true
            personalStatus = "No se pudieron leer las entradas. Puedes borrarlas."
        }
        openSettingsPanel(.toolboxPersonal)
    }

    private func personalSessionIsCurrent(action: UUID? = nil) -> Bool {
        guard showingSettings, settingsPanel == .toolboxPersonal, let session = personalSession
        else { return false }
        return session.accepts(action ?? session.action,
            document: textDocumentProxy.documentIdentifier,
            visible: view.window != nil, normal: allowsPersonalEntries)
    }

    private func renderPersonalEntries(offset: CGPoint?) {
        guard personalSessionIsCurrent() else {
            closePersonalEntries()
            addSettingsScroll([personalLabel("Este campo no admite entradas personales.")], offset: nil)
            return
        }
        personalSession?.renewActions()
        let label = personalLabel
        var rows: [UIView] = [label("Entradas del teclado · no se sincronizan con la app")]
        if let personalStatus { rows.append(label(personalStatus)) }
        if personalErasing {
            rows.append(label("Se eliminarán las palabras, los atajos y el consentimiento del teclado."))
            rows.append(personalButton("Confirmar borrado", "erase.confirm") { owner in
                owner.changePersonalStore { store in
                    try store.disableAndErase()
                    owner.personalCatalog = nil
                    owner.personalErasing = false
                    owner.personalUnreadable = false
                    owner.personalStatus = nil
                }
            })
            rows.append(personalButton("Cancelar", "erase.cancel") { $0.personalErasing = false; $0.render() })
        } else if let draft = personalDraft, personalCatalog != nil {
            rows += personalEditor(draft)
        } else if let catalog = personalCatalog {
            if let id = personalPreviewID, let entry = catalog.entries.first(where: { $0.id == id }) {
                rows.append(label(entry.phrase ?? entry.key))
                rows.append(personalButton("Insertar en este campo", "insert") { owner in
                    guard owner.personalPreviewID == entry.id,
                          owner.personalCatalog?.entries.contains(entry) == true else { return }
                    let output = entry.phrase ?? entry.key
                    // Rechecked by personalButton, and again before the only host mutation.
                    let proxy = owner.textDocumentProxy
                    guard owner.personalSessionIsCurrent(),
                          WMPersonalEntries.allowsExplicitUse(normal: owner.allowsPersonalEntries,
                              secure: proxy.isSecureTextEntry, selected: proxy.selectedText)
                    else {
                        owner.personalPreviewID = nil
                        owner.personalStatus = "No se puede insertar en el campo o la selección actual."
                        owner.render()
                        return
                    }
                    owner.closePersonalEntries()
                    owner.showingSettings = false
                    owner.settingsPanel = .root
                    owner.editDocument { proxy.insertText(output) }
                    owner.render()
                })
                rows.append(personalButton("Cancelar vista previa", "preview.cancel") { $0.personalPreviewID = nil; $0.render() })
            } else {
                rows.append(personalButton("Añadir palabra o atajo", "add") {
                    $0.personalStatus = nil
                    $0.personalDraft = PersonalDraft()
                    $0.settingsScroll = nil
                    $0.render()
                })
                let pageSize = Self.personalPageSize
                let pageCount = max(1, (catalog.entries.count + pageSize - 1) / pageSize)
                personalPage = min(personalPage, pageCount - 1)
                let start = personalPage * pageSize
                let end = min(start + pageSize, catalog.entries.count)
                if pageCount > 1 {
                    rows.append(label("Página \(personalPage + 1) de \(pageCount)"))
                    var paging: [UIView] = []
                    if personalPage > 0 {
                        paging.append(personalButton("Anterior", "page.previous") {
                            $0.personalPage -= 1; $0.settingsScroll = nil; $0.render()
                        })
                    }
                    if personalPage + 1 < pageCount {
                        paging.append(personalButton("Siguiente", "page.next") {
                            $0.personalPage += 1; $0.settingsScroll = nil; $0.render()
                        })
                    }
                    rows.append(toolboxRow(paging))
                }
                for index in start..<end {
                    let entry = catalog.entries[index]
                    let open = personalButton(entry.key, "entry.\(index)") {
                        $0.personalPreviewID = entry.id
                        $0.settingsScroll = nil
                        $0.render()
                    }
                    let edit = personalButton("Editar", "edit.\(index)", accessibilityLabel: "Editar " + entry.key) {
                        $0.personalDraft = PersonalDraft(previous: entry.id, kind: entry.kind, key: entry.key, phrase: entry.phrase ?? "")
                        $0.settingsScroll = nil
                        $0.render()
                    }
                    rows.append(toolboxRow([open, edit]))
                }
                rows.append(personalButton("Desactivar y borrar todo", "erase") { $0.personalErasing = true; $0.settingsScroll = nil; $0.render() })
            }
        } else if !personalUnreadable {
            rows.append(label("Guarda solo lo que agregues aquí. No guardes contraseñas. No aprende de lo que escribes."))
            rows.append(personalButton("Aceptar y guardar en este teclado", "enable") { owner in
                owner.changePersonalStore { owner.personalCatalog = try $0.enable() }
            })
        } else {
            rows.append(personalButton("Borrar entradas ilegibles", "erase") { $0.personalErasing = true; $0.settingsScroll = nil; $0.render() })
        }
        addSettingsScroll(rows, offset: offset)
    }

    private func personalLabel(_ content: String) -> UILabel {
        let label = UILabel()
        label.text = content
        label.numberOfLines = 0
        label.font = .preferredFont(forTextStyle: .footnote)
        label.textColor = palette?.text ?? (dark ? .white : .black)
        return label
    }

    private func personalButton(_ title: String, _ id: String, accessibilityLabel: String? = nil,
                                _ action: @escaping (KeyboardViewController) -> Void) -> UIButton {
        let issued = personalSession?.action
        return button(title, accessibilityLabel: accessibilityLabel, identifier: "wm.k.personal." + id) { [weak self] in
            guard let self, let issued else { return }
            guard self.personalSessionIsCurrent() else {
                self.cancelPersonalEntriesForHostChange()
                _ = self.refreshCancelledPersonalPanel()
                return
            }
            guard self.personalSessionIsCurrent(action: issued) else { return }
            action(self)
        }
    }

    private func changePersonalStore(_ action: (WMPersonalEntryStore) throws -> Void) {
        guard personalSessionIsCurrent(), let store = personalStore else { return }
        do {
            try action(store)
            personalStatus = nil
        } catch let failure as WMPersonalEntries.Failure {
            switch failure {
            case .invalid: personalStatus = "Entrada inválida. Revisa el tipo, los caracteres y la longitud."
            case .duplicate: personalStatus = "Ya existe una entrada con ese nombre."
            case .full: personalStatus = "Alcanzaste el límite de entradas."
            default: personalStatus = "No se pudo cambiar el almacén del teclado."
            }
        } catch {
            personalStatus = "No se pudo cambiar el almacén del teclado."
        }
        render()
    }

    /// The editable strings live in the panel, not in a system UITextField. No host writes while editing.
    private func personalEditor(_ draft: PersonalDraft) -> [UIView] {
        let kind = personalButton(draft.kind == .word ? "Tipo: palabra" : "Tipo: atajo", "draft.kind") { owner in
            guard var current = owner.personalDraft else { return }
            current.kind = current.kind == .word ? .shortcut : .word
            current.editingPhrase = false
            owner.personalDraft = current
            owner.render()
        }
        var rows: [UIView] = [kind]
        rows.append(personalButton((draft.editingPhrase ? "Nombre: " : "Editando nombre: ") + draft.key, "draft.key") {
            $0.personalDraft?.editingPhrase = false; $0.render()
        })
        if draft.kind == .shortcut {
            rows.append(personalButton((draft.editingPhrase ? "Editando texto: " : "Texto: ") + draft.phrase, "draft.phrase") {
                $0.personalDraft?.editingPhrase = true; $0.render()
            })
        }
        rows.append(toolboxRow([
            personalButton(draft.punctuation ? "Letras" : "123", "draft.layout") {
                $0.personalDraft?.punctuation.toggle(); $0.render()
            },
            personalButton(draft.uppercase ? "Minúsculas" : "Mayúsculas", "draft.case") {
                $0.personalDraft?.uppercase.toggle(); $0.render()
            },
            personalButton("Borrar", "draft.backspace") { $0.changePersonalDraft(nil) }
        ]))
        let keyRows = draft.punctuation
            ? ["1234567890", "_-.,!?¿¡", "'’():;@/"]
            : ["qwertyuiop", "asdfghjklñ", "zxcvbnmç", "áéíóúüàèì", "òùâêîôûëïö"]
        for (rowIndex, letters) in keyRows.enumerated() {
            rows.append(toolboxRow(letters.enumerated().map { column, letter in
                let glyph = draft.uppercase ? String(letter).uppercased() : String(letter)
                return personalButton(glyph, "draft.glyph.\(rowIndex).\(column)") { $0.changePersonalDraft(glyph) }
            }))
        }
        if draft.editingPhrase {
            rows.append(personalButton("Espacio", "draft.space") { $0.changePersonalDraft(" ") })
        }
        rows.append(personalButton("Guardar entrada", "save") { owner in
            owner.changePersonalStore { store in
                guard let current = owner.personalDraft, var revised = owner.personalCatalog else { return }
                if let id = current.previous { revised.delete(id: id) }
                try revised.add(current.kind, key: current.key, phrase: current.kind == .shortcut ? current.phrase : nil)
                try store.save(revised)
                owner.personalCatalog = revised
                owner.personalDraft = nil
                owner.settingsScroll = nil
            }
        })
        if draft.previous != nil {
            rows.append(personalButton("Eliminar entrada", "remove") { owner in
                owner.changePersonalStore { store in
                    guard let id = owner.personalDraft?.previous, var revised = owner.personalCatalog else { return }
                    revised.delete(id: id)
                    try store.save(revised)
                    owner.personalCatalog = revised
                    owner.personalDraft = nil
                    owner.settingsScroll = nil
                }
            })
        }
        rows.append(personalButton("Cancelar edición", "draft.cancel") {
            $0.personalDraft = nil
            $0.personalStatus = nil
            $0.settingsScroll = nil
            $0.render()
        })
        return rows
    }

    private func changePersonalDraft(_ glyph: String?) {
        guard var draft = personalDraft else { return }
        let phrase = draft.editingPhrase && draft.kind == .shortcut
        var buffer = phrase ? draft.phrase : draft.key
        if let glyph {
            let limit = phrase ? 256 : (draft.kind == .shortcut ? 24 : 192)
            guard buffer.utf8.count + glyph.utf8.count <= limit else { return }
            buffer += glyph
        } else if !buffer.isEmpty {
            buffer.removeLast()
        }
        if phrase { draft.phrase = buffer } else { draft.key = buffer }
        personalDraft = draft
        render()
    }

    private final class ToolboxOrderHold: UILongPressGestureRecognizer {
        var item: WMToolboxOrder.Item = .symbols
        var expected: [WMToolboxOrder.Item] = []
    }

    private func renderToolboxOrder(offset: CGPoint?) {
        let expected = toolboxOrder.items
        let rows: [UIView] = expected.map { item in
            let label = UILabel()
            label.text = item.title
            label.textColor = palette?.text ?? (dark ? UIColor.white : UIColor.black)
            label.font = .systemFont(ofSize: 13, weight: .medium)
            label.adjustsFontSizeToFitWidth = true
            label.minimumScaleFactor = 0.78
            label.accessibilityIdentifier = "wm.k.toolbox.order.item." + item.rawValue
            let controls: [UIView] = [true, false].map { earlier in
                let move = button(earlier ? "↑" : "↓",
                                  accessibilityLabel: (earlier ? "Subir " : "Bajar ") + item.title,
                                  identifier: "wm.k.toolbox.order." + (earlier ? "up." : "down.") + item.rawValue) { [weak self] in
                    guard let self else { return }
                    self.toolboxOrder.move(item, earlier: earlier)
                    self.persist()
                    self.render()
                }
                move.isEnabled = toolboxOrder.canMove(item, earlier: earlier)
                move.alpha = move.isEnabled ? 1 : 0.35
                return move
            }
            let grip = UILabel()
            grip.text = "≡"
            grip.textAlignment = .center
            grip.textColor = label.textColor
            grip.isUserInteractionEnabled = true
            // Screen-reader and switch navigation use the explicit arrows.
            grip.isAccessibilityElement = false
            grip.accessibilityIdentifier = "wm.k.toolbox.order.grip." + item.rawValue
            let hold = ToolboxOrderHold(target: self, action: #selector(toolboxOrderHeld(_:)))
            hold.item = item
            hold.expected = expected
            hold.minimumPressDuration = 0.28
            hold.allowableMovement = 9
            hold.numberOfTouchesRequired = 1
            grip.addGestureRecognizer(hold)
            return toolboxRow([grip, label] + controls)
        }
        let reset = button("Restablecer orden", identifier: "wm.k.toolbox.order.reset") { [weak self] in
            guard let self else { return }
            self.toolboxOrder = WMToolboxOrder()
            self.persist()
            self.render()
        }
        addSettingsScroll(rows + [reset], offset: offset)
    }

    @objc private func toolboxOrderHeld(_ sender: UILongPressGestureRecognizer) {
        guard let gesture = sender as? ToolboxOrderHold, let grip = gesture.view, let row = grip.superview,
              let list = row.superview as? UIStackView else { return }
        let rows = Array(list.arrangedSubviews.prefix(gesture.expected.count))
        func mark(_ target: UIView?) {
            for row in rows {
                row.layer.borderWidth = row === target ? 2 : 0
                row.layer.cornerRadius = CGFloat(corners.radius)
                row.layer.borderColor = (palette?.accent ?? accentColor).cgColor
            }
        }
        guard showingSettings, settingsPanel == .toolboxOrder, let window = view.window,
              list.window === window, let scroll = settingsScroll, list.isDescendant(of: scroll),
              toolboxOrder.items == gesture.expected else { mark(nil); return }
        let point = gesture.location(in: view)
        let clip = scroll.convert(scroll.bounds, to: view).intersection(view.bounds)
        let target = rows.firstIndex {
            !$0.isHidden && $0.convert($0.bounds, to: view).intersection(clip).contains(point)
        }
        switch gesture.state {
        case .began, .changed:
            mark(target.map { rows[$0] })
        case .ended:
            mark(nil)
            if let target, toolboxOrder.drop(gesture.item, onto: gesture.expected[target], expecting: gesture.expected) {
                persist()
                render()
            }
        default:
            mark(nil)
        }
    }

    private func moveToolboxCursorByWord(_ direction: WMToolboxWordCursor.Direction) {
        guard settingsPanel == .toolboxCursor, showingSettings, view.window != nil else { return }
        let proxy = textDocumentProxy
        guard let offset = WMToolboxWordCursor.offset(direction, normal: proxy.keyboardType == .default,
                                                       secure: proxy.isSecureTextEntry, selected: proxy.selectedText,
                                                       before: proxy.documentContextBeforeInput,
                                                       after: proxy.documentContextAfterInput) else { return }
        proxy.adjustTextPosition(byCharacterOffset: offset)
    }

    private func toolboxRow(_ tiles: [UIView]) -> UIStackView {
        let row = UIStackView(arrangedSubviews: tiles)
        row.spacing = 6
        row.distribution = .fillEqually
        return row
    }

    private func toolboxTile(_ title: String, icon: String, id: String, action: @escaping () -> Void) -> UIView {
        let tile = button(title, identifier: "wm.k.toolbox." + id, action: action)
        var configuration = UIButton.Configuration.plain()
        configuration.title = title
        configuration.image = toolbarArtwork(icon)
        configuration.imagePlacement = .top
        configuration.imagePadding = 4
        configuration.contentInsets = NSDirectionalEdgeInsets(top: 7, leading: 2, bottom: 7, trailing: 2)
        configuration.baseForegroundColor = palette?.text ?? (dark ? .white : .black)
        configuration.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { incoming in
            var transformed = incoming
            transformed.font = .systemFont(ofSize: 13, weight: .medium)
            return transformed
        }
        tile.configuration = configuration
        tile.heightAnchor.constraint(greaterThanOrEqualToConstant: 58).isActive = true
        return tile
    }

    private func openSettingsPanel(_ panel: SettingsPanel) {
        settingsScroll = nil
        if panel != .toolbox { resetToolboxFolderPanel() }
        settingsPanel = panel
        render()
    }

    private func addSettingsScroll(_ rows: [UIView], offset: CGPoint?) {
        let scroll = UIScrollView()
        scroll.accessibilityIdentifier = "wm.k.settings.scroll"
        scroll.alwaysBounceVertical = true
        let controls = UIStackView()
        controls.axis = .vertical
        controls.spacing = 4
        controls.translatesAutoresizingMaskIntoConstraints = false
        scroll.addSubview(controls)
        NSLayoutConstraint.activate([
            controls.leadingAnchor.constraint(equalTo: scroll.contentLayoutGuide.leadingAnchor),
            controls.trailingAnchor.constraint(equalTo: scroll.contentLayoutGuide.trailingAnchor),
            controls.topAnchor.constraint(equalTo: scroll.contentLayoutGuide.topAnchor),
            controls.bottomAnchor.constraint(equalTo: scroll.contentLayoutGuide.bottomAnchor),
            controls.widthAnchor.constraint(equalTo: scroll.frameLayoutGuide.widthAnchor)
        ])
        for row in rows {
            row.heightAnchor.constraint(greaterThanOrEqualToConstant: 38).isActive = true
            controls.addArrangedSubview(row)
        }
        stack.addArrangedSubview(scroll)
        settingsScroll = scroll
        if let offset {
            view.layoutIfNeeded()
            let maxY = max(0, scroll.contentSize.height - scroll.bounds.height)
            scroll.setContentOffset(CGPoint(x: 0, y: min(max(0, offset.y), maxY)), animated: false)
        }
    }

    private func renderLanguageSettings(offset: CGPoint?) {
        let rows: [UIView] = WMKeyboardLanguage.allCases.map { choice in
            let title = choice.title + (WMNativeSuggestions.available(for: choice.suggestionLanguage) ? "" : " · sin diccionario")
            let row = button(title, identifier: "wm.k.language." + choice.rawValue) { [weak self] in
                self?.switchLayout(to: choice)
                self?.persist()
                self?.render()
            }
            if language == choice { row.accessibilityTraits.insert(.selected) }
            return row
        }
        addSettingsScroll(rows, offset: offset)
    }

    private func renderDetailedSettings(_ panel: SettingsPanel, offset: CGPoint?) {
        typealias Setting = (title: String, id: String, change: (KeyboardViewController) -> Void)
        var settings: [Setting] = []
        switch panel {
        case .dimensions:
            settings = [
                ("Altura: " + sizing.size.label, "size", { $0.sizing.size = $0.sizing.size.next }),
                ("Separación amplia: " + (sizing.expandedSpacing ? "sí" : "no"), "gap", { $0.sizing.expandedSpacing.toggle() }),
                ("Márgenes laterales: " + (sizing.insetSides ? "sí" : "no"), "inset", { $0.sizing.insetSides.toggle() }),
                ("Altura en vista baja: " + sizing.compactSizeLabel, "size.compact", { $0.sizing.cycleCompactSize() }),
                ("Restablecer dimensiones", "size.reset", { $0.sizing = WMKeyboardDimensions() })
            ]
        case .themeEditor:
            settings = [
                ("Esquinas: " + corners.label, "corners", { $0.corners = $0.corners.next }),
                ("Borde de teclas: " + (keyOutline ? "sí" : "no"), "outline", { $0.keyOutline.toggle() }),
                ("Animación: " + (animateKeys ? "sí" : "no"), "motion", { $0.animateKeys.toggle() }),
                ("Pistas de caracteres: " + (cornerHints ? "sí" : "no"), "hints", { $0.cornerHints.toggle() }),
                ("Posición de pista: " + keyHintStyle.position.label, "hints.position",
                 { $0.keyHintStyle.position = $0.keyHintStyle.position.next }),
                ("Tamaño de pista: " + keyHintStyle.size.label, "hints.size",
                 { $0.keyHintStyle.size = $0.keyHintStyle.size.next }),
                ("Letras grandes: " + (largeKeyLabels ? "sí" : "no"), "keyfont", { $0.largeKeyLabels.toggle() }),
                ("Contraste reforzado: " + (strongerKeyContrast ? "sí" : "no"), "contrast", { $0.strongerKeyContrast.toggle() }),
                ("Restablecer estilo de teclas", "style.reset", { $0.corners = .standard; $0.shapeOverrides = WMThemeShapeOverrides(); $0.keyOutline = false; $0.largeKeyLabels = false; $0.strongerKeyContrast = false; $0.cornerHints = true; $0.keyHintStyle = WMKeyHintStyle(); $0.animateKeys = true })
            ]
        case .writing:
            settings = [
                ("Espacio tras signos: " + (punctuationSpace ? "sí" : "no"), "punctuation", { $0.punctuationSpace.toggle() }),
                ("Deslizar espacio: " + (cursorDrag ? "sí" : "no"), "drag", { $0.cursorDrag.toggle() }),
                ("Ocultar desde espacio: " + (swipeToHide ? "sí" : "no"), "swipe", { $0.swipeToHide.toggle() }),
                ("Deslizar barra hacia abajo: " + toolbarSwipeAction.title, "toolbar.swipe",
                 { $0.toolbarSwipeAction = $0.toolbarSwipeAction.next })
            ]
            if WMNativeSuggestions.available {
                settings += [
                    ("Deslizamiento experimental: " + (glideOptIn ? "sí" : "no"), "glide", { $0.glideOptIn.toggle() }),
                    ("Sugerencias locales: " + (suggestionsEnabled ? "sí" : "no"), "suggestions", { $0.suggestionsEnabled.toggle() }),
                    ("Corregir al pulsar espacio: " + (correctionEnabled ? "sí" : "no"), "correction", { $0.correctionEnabled.toggle() })
                ]
            }
            settings.append(("Pulsación para alternativos: " + alternateHoldTiming.label, "alternate.timing",
                             { $0.alternateHoldTiming = $0.alternateHoldTiming.next }))
        default: return
        }
        if panel == .themeEditor {
            settings.append(("Colores RGB personalizados", "rgb.open", { $0.openSettingsPanel(.themeRGB) }))
            settings.append(("Códigos visuales", "visual-code", { $0.openSettingsPanel(.visualCode) }))
            settings += WMThemeColorRole.allCases.map { role in
                (role.label + ": " + themeOverrides.label(for: role), "color." + role.rawValue,
                 { $0.themeOverrides.cycle(role) })
            }
            settings.append(("Restablecer colores", "color.reset", { $0.themeOverrides = WMThemeOverrides() }))
            settings += WMThemeShapeRole.allCases.map { role in
                let value = shapeOverrides[role].map { "\($0) pt" } ?? "heredado"
                return ("Radio · " + role.label + ": " + value, "shape." + role.rawValue,
                        { $0.shapeOverrides.cycle(role) })
            }
            settings.append(("Restablecer radios", "shape.reset", { $0.shapeOverrides = WMThemeShapeOverrides() }))
            settings += WMThemePressedRole.allCases.map { role in
                ("Al pulsar · " + role.label + ": " + pressedOverrides[role].label, "press." + role.rawValue,
                 { $0.pressedOverrides.cycle(role) })
            }
            settings.append(("Restablecer colores de pulsación", "press.reset", { $0.pressedOverrides = WMThemePressedOverrides() }))
        }
        var rows: [UIView] = settings.map { entry in
            let row = button(entry.title, identifier: "wm.k.editor." + entry.id) { [weak self] in
                guard let self else { return }
                entry.change(self)
                self.persist()
                self.render()
            }
            if entry.id.hasPrefix("shape."), entry.id != "shape.reset" {
                row.accessibilityHint = "Cambia el radio y actualiza la vista previa."
            } else if entry.id == "hints.position" || entry.id == "hints.size" {
                row.accessibilityHint = "Cambia la pista visual, no el carácter ni su menú de alternativos."
            } else if entry.id == "alternate.timing" {
                row.accessibilityHint = "Cambia el tiempo para mostrar el menú de caracteres alternativos."
            } else if entry.id == "size.compact" {
                row.accessibilityHint = "Cambia la altura solo cuando iOS asigna una vista compacta, como al girar algunos iPhone."
            } else if entry.id.hasPrefix("press."), entry.id != "press.reset" {
                row.accessibilityHint = "Cambia el color de la tecla solo mientras está pulsada."
            }
            return row
        }
        if panel == .themeEditor {
            let sample = themePreset.palette(dark: dark, originalAccent: accentColor)
            rows.insert(sample.editorPreview(overrides: themeOverrides, shapes: shapeOverrides, baseKeyRadius: corners.radius,
                                             dark: dark, strongerContrast: strongerKeyContrast), at: 0)
            rows.insert(sample.pressedEditorPreview(overrides: themeOverrides, pressed: pressedOverrides,
                                                    shapes: shapeOverrides, baseKeyRadius: corners.radius,
                                                    dark: dark, strongerContrast: strongerKeyContrast), at: 1)
        }
        addSettingsScroll(rows, offset: offset)
    }

    private func clearVisualCode() {
        visualDraft = WMVisualCodeDraft()
        visualCodePanel = .menu
        visualAction = UUID()
        if visualRecord != nil { visualNotice = nil }
    }

    private func visualLine(_ text: String, monospaced: Bool = false) -> UILabel {
        let label = UILabel()
        label.numberOfLines = 0
        label.text = text
        label.font = monospaced ? .monospacedSystemFont(ofSize: 16, weight: .semibold) : .preferredFont(forTextStyle: .footnote)
        label.textColor = palette?.text ?? (dark ? .white : .black)
        label.textAlignment = .center
        return label
    }

    private func visualButton(_ title: String, _ id: String,
                              _ action: @escaping (KeyboardViewController) -> Void) -> UIButton {
        let actionToken = visualAction
        return button(title, identifier: "wm.k.visual." + id) { [weak self] in
            guard let self, self.showingSettings, self.settingsPanel == .visualCode,
                  self.visualAction == actionToken, self.view.window != nil else { return }
            action(self)
        }
    }

    private func renderVisualCode(offset: CGPoint?) {
        visualAction = UUID()
        var rows: [UIView] = []
        if let visualNotice { rows.append(visualLine(visualNotice)) }
        switch visualCodePanel {
        case .menu:
            rows.append(visualLine("Código v1 local: solo tema, RGB opaco y radios. No incluye texto, atajos ni ajustes de escritura."))
            rows.append(visualButton("Generar código", "generate") { owner in
                guard let code = owner.visualSnapshot.wire else {
                    owner.visualNotice = "Esta apariencia no se puede expresar en v1."
                    owner.render()
                    return
                }
                owner.visualCodePanel = .output(code.code)
                owner.settingsScroll = nil
                owner.render()
            })
            rows.append(visualButton("Introducir a mano", "entry") { owner in
                owner.clearVisualCode()
                owner.visualCodePanel = .entry
                owner.settingsScroll = nil
                owner.render()
            })
            if let saved = visualRecord?.previous {
                rows.append(visualButton("Restaurar apariencia anterior", "restore") { owner in
                    guard owner.visualRecord?.previous == saved else { return }
                    owner.visualCodePanel = .restore(saved)
                    owner.settingsScroll = nil
                    owner.render()
                })
            }
        case let .output(code):
            rows.append(visualLine("Anota estos 40 caracteres, en orden. Los espacios son solo separadores."))
            let readout = visualLine(WMVisualCodeDraft.groups(code).joined(separator: " "), monospaced: true)
            readout.accessibilityIdentifier = "wm.k.visual.code.readout"
            rows.append(readout)
        case .entry:
            let length = visualDraft.text.utf8.count
            rows.append(visualLine("\(length)/\(WMVisualPresetCode.characterCount)"))
            rows.append(visualLine(WMVisualCodeDraft.groups(visualDraft.text).joined(separator: " "), monospaced: true))
            let keys = WMVisualCodeDraft.keys
            for first in stride(from: 0, to: keys.count, by: 8) {
                rows.append(toolboxRow(keys[first..<min(first + 8, keys.count)].map { key in
                    visualButton(String(key), "key." + String(key)) { owner in
                        guard case .entry = owner.visualCodePanel else { return }
                        owner.visualDraft.append(key)
                        owner.visualNotice = nil
                        owner.render()
                    }
                }))
            }
            rows.append(toolboxRow([
                visualButton("Borrar carácter", "backspace") { owner in
                    guard case .entry = owner.visualCodePanel else { return }
                    owner.visualDraft.backspace()
                    owner.visualNotice = nil
                    owner.render()
                },
                visualButton("Revisar código", "preview") { owner in
                    guard case .entry = owner.visualCodePanel else { return }
                    if let preview = owner.visualDraft.preview {
                        owner.visualCodePanel = .preview(preview)
                        owner.visualNotice = nil
                        owner.settingsScroll = nil
                    } else {
                        owner.visualNotice = "Código incompleto o inválido. Revisa los 40 caracteres."
                    }
                    owner.render()
                }
            ]))
        case let .preview(code):
            let candidate = WMStoredVisualPreset(imported: code)
            rows += visualPreview(candidate)
            rows.append(visualButton("Confirmar y guardar", "confirm") { owner in
                guard case let .preview(expected) = owner.visualCodePanel, expected == code,
                      owner.visualDraft.preview == code else { return }
                guard var record = owner.visualRecord else {
                    owner.visualNotice = "No se pudo abrir el archivo de apariencia."
                    owner.render()
                    return
                }
                record.confirm(code)
                if owner.commitVisual(record) {
                    owner.clearVisualCode()
                    owner.visualNotice = "Apariencia guardada."
                    owner.settingsScroll = nil
                }
                owner.render()
            })
        case let .restore(snapshot):
            rows += visualPreview(snapshot)
            rows.append(visualButton("Confirmar restauración", "restore.confirm") { owner in
                guard case let .restore(expected) = owner.visualCodePanel, expected == snapshot,
                      var record = owner.visualRecord, record.previous == snapshot else { return }
                record.restore()
                if owner.commitVisual(record) {
                    owner.clearVisualCode()
                    owner.visualNotice = "Apariencia anterior restaurada."
                    owner.settingsScroll = nil
                }
                owner.render()
            })
        }
        if case .menu = visualCodePanel {} else {
            rows.append(visualButton("Volver a códigos", "cancel") { owner in
                owner.clearVisualCode()
                owner.settingsScroll = nil
                owner.render()
            })
        }
        addSettingsScroll(rows, offset: offset)
    }

    private func visualPreview(_ candidate: WMStoredVisualPreset) -> [UIView] {
        let previewDark = candidate.family.isAlwaysDark || themeMode.resolvesDark(systemDark: traitCollection.userInterfaceStyle == .dark)
        let proposal = candidate.family.palette(dark: previewDark, originalAccent: accentColor)
        let colors = WMThemeColorRole.allCases.map { $0.label + ": " + candidate.colors.label(for: $0) }
        let radii = WMThemeShapeRole.allCases.map { role in
            role.label + ": " + (candidate.shapes[role].map { "\($0) pt" } ?? "heredado")
        }
        return [
            visualLine("Vista previa: " + candidate.family.title),
            proposal.editorPreview(overrides: candidate.colors, shapes: candidate.shapes, baseKeyRadius: corners.radius,
                                   dark: previewDark, strongerContrast: strongerKeyContrast),
            visualLine((colors + radii).joined(separator: " · "))
        ]
    }

    private func renderThemeRGBEditor(offset: CGPoint?) {
        func startingColor(_ role: WMThemeColorRole, controller: KeyboardViewController) -> UIColor {
            let dark = controller.dark
            let palette = controller.palette
            switch role {
            case .board: return palette?.board ?? UIColor(white: dark ? 0.12 : 0.86, alpha: 1)
            case .letters: return palette?.key ?? (dark ? UIColor(white: 0.25, alpha: 1) : .white)
            case .modifiers: return palette?.modifier ?? UIColor(white: dark ? 0.105 : 0.78, alpha: 1)
            case .space: return palette?.space ?? (dark ? UIColor(white: 0.25, alpha: 1) : .white)
            case .enter: return palette?.enter ?? controller.accentColor
            case .toolbar: return palette?.toolFill ?? UIColor(white: dark ? 0.15 : 0.91, alpha: 1)
            }
        }
        let editor = WMThemeRGBEditor(valueForRole: { [weak self] role in
            guard let self else { return WMThemeRGB(red: 0, green: 0, blue: 0) }
            let fill = self.themeOverrides.colors(for: role)?.fill ?? startingColor(role, controller: self)
            return WMThemeRGB(color: fill.resolvedColor(with: self.traitCollection))
        }, setValue: { [weak self] role, rgb in
            guard let self else { return }
            if let rgb { self.themeOverrides.setCustomRGB(rgb, for: role) }
            else { self.themeOverrides.reset(role) }
            self.persistVisualEdit()
        })
        addSettingsScroll([editor], offset: offset)
    }

    private func renderThemeGallery(offset: CGPoint?) {
        let gallery = WMThemeGallery(selected: themePreset, dark: dark) { [weak self] choice in
            self?.themePreset = choice
            self?.persist()
            self?.render()
        }
        stack.addArrangedSubview(gallery)
        settingsScroll = gallery
        if let offset {
            view.layoutIfNeeded()
            let maxY = max(0, gallery.contentSize.height - gallery.bounds.height)
            gallery.setContentOffset(CGPoint(x: 0, y: min(max(0, offset.y), maxY)), animated: false)
        }
    }

    private func addSecondaryToolbar() {
        let row = UIStackView()
        row.spacing = CGFloat(sizing.columnGap)
        row.distribution = .fillEqually
        row.accessibilityIdentifier = "wm.k.secondary-toolbar"
        if secondaryToolbar.items.isEmpty {
            row.addArrangedSubview(button("Configurar segunda barra", identifier: "wm.k.secondary-toolbar.empty") { [weak self] in
                guard let self, self.secondaryToolbarRendered, self.allowsEmoji,
                      !self.showingSettings, !self.showingEmoji, self.view.window != nil else { return }
                self.showingSettings = true
                self.openSettingsPanel(.toolbar)
            })
        }
        for item in secondaryToolbar.items {
            let icon: String
            switch item {
            case .emoji: icon = "face.smiling"
            case .calculator: icon = "plus.forwardslash.minus"
            case .cursor: icon = "arrow.left.and.right"
            case .symbols: icon = "number"
            }
            let control = button(item.title, identifier: "wm.k.secondary-toolbar." + item.rawValue, icon: icon) { [weak self] in
                guard let self, self.secondaryToolbarRendered, self.allowsEmoji,
                      !self.showingSettings, !self.showingEmoji, self.view.window != nil,
                      self.secondaryToolbar.items.contains(item) else { return }
                switch item {
                case .emoji:
                    self.showingEmoji = true
                    self.shifted = false
                    self.render()
                case .calculator:
                    self.showingSettings = true
                    self.openSettingsPanel(.toolboxCalculator)
                case .cursor:
                    self.showingSettings = true
                    self.openSettingsPanel(.toolboxCursor)
                case .symbols:
                    self.symbols.toggle()
                    self.extendedSymbols = false
                    self.render()
                }
            }
            row.addArrangedSubview(drawToolCircle(behind: control))
        }
        row.heightAnchor.constraint(equalToConstant: CGFloat(WMSecondaryToolbar.rowHeight)).isActive = true
        stack.addArrangedSubview(row)
    }

    private func secondaryToolbarSettings() -> [UIView] {
        func action(_ title: String, id: String, label: String? = nil, _ perform: @escaping (inout WMSecondaryToolbar) -> Void) -> UIButton {
            button(title, accessibilityLabel: label, identifier: "wm.k.toolbar.second." + id) { [weak self] in
                guard let self, self.showingSettings, self.settingsPanel == .toolbar, self.view.window != nil else { return }
                perform(&self.secondaryToolbar)
                self.persist()
                self.render()
            }
        }
        let toggle = action(secondaryToolbar.isEnabled ? "Segunda barra: sí" : "Segunda barra: no", id: "toggle") {
            $0.isEnabled.toggle()
        }
        if secondaryToolbar.isEnabled { toggle.accessibilityTraits.insert(.selected) }
        var rows: [UIView] = [toggle]
        guard secondaryToolbar.isEnabled else { return rows }
        let selected = Set(secondaryToolbar.items)
        for item in secondaryToolbar.items + WMToolboxOrder.Item.allCases.filter({ !selected.contains($0) }) {
            let row = UIStackView()
            row.spacing = 4
            let included = selected.contains(item)
            let control = action((included ? "Quitar " : "Añadir ") + item.title, id: "item." + item.rawValue) {
                $0.toggle(item)
            }
            if included { control.accessibilityTraits.insert(.selected) }
            row.addArrangedSubview(control)
            if included {
                for earlier in [true, false] {
                    let move = action(earlier ? "↑" : "↓",
                                      id: (earlier ? "up." : "down.") + item.rawValue,
                                      label: (earlier ? "Subir " : "Bajar ") + item.title + " en segunda barra") {
                        $0.move(item, earlier: earlier)
                    }
                    move.isEnabled = secondaryToolbar.canMove(item, earlier: earlier)
                    move.alpha = move.isEnabled ? 1 : 0.42
                    move.widthAnchor.constraint(equalToConstant: 44).isActive = true
                    row.addArrangedSubview(move)
                }
            }
            rows.append(row)
        }
        return rows
    }

    private func renderToolbarSettings(offset: CGPoint?) {
        var rows: [UIView] = []
        for (index, tool) in toolbarOrder.order.enumerated() {
            let row = UIStackView()
            row.spacing = 4
            let name = tool.label + (toolbarOrder.enabled.contains(tool) ? ": sí" : ": no")
            row.addArrangedSubview(button(name, identifier: "wm.k.toolbar.edit." + tool.rawValue) { [weak self] in
                self?.toolbarOrder.toggle(tool); self?.persist(); self?.render()
            })
            for earlier in [true, false] {
                let move = button(earlier ? "↑" : "↓",
                                  accessibilityLabel: (earlier ? "Subir " : "Bajar ") + tool.label,
                                  identifier: "wm.k.toolbar." + (earlier ? "up." : "down.") + tool.rawValue) { [weak self] in
                    self?.toolbarOrder.move(tool, earlier: earlier); self?.persist(); self?.render()
                }
                move.isEnabled = earlier ? index > 0 : index < toolbarOrder.order.count - 1
                move.alpha = move.isEnabled ? 1 : 0.42
                move.widthAnchor.constraint(equalToConstant: 44).isActive = true
                row.addArrangedSubview(move)
            }
            rows.append(row)
        }
        if confirmingToolbarReset {
            rows.append(button("Confirmar restablecer barra", identifier: "wm.k.toolbar.reset.confirm") { [weak self] in
                self?.toolbarOrder = WMToolbarOrder()
                self?.confirmingToolbarReset = false
                self?.persist(); self?.render()
            })
            rows.append(button("Cancelar", identifier: "wm.k.toolbar.reset.cancel") { [weak self] in
                self?.confirmingToolbarReset = false
                self?.render()
            })
        } else {
            rows.append(button("Restablecer barra", identifier: "wm.k.toolbar.reset") { [weak self] in
                self?.confirmingToolbarReset = true
                self?.render()
            })
        }
        rows.append(contentsOf: secondaryToolbarSettings())
        addSettingsScroll(rows, offset: offset)
    }

    private func editDocument(_ action: () -> Void) {
        let wasEditing = editingLocally
        editingLocally = true
        defer { editingLocally = wasEditing }
        action()
    }

    private func insert(_ text: String) {
        invalidateGlide()
        let value = shifted && !symbols ? text.uppercased() : text
        let proxy = textDocumentProxy
        var output = value
        if punctuationSpace && !symbols && (value == "." || value == ",") &&
            allowsProseSpacing(in: proxy.keyboardType) && proxy.isSecureTextEntry != true {
            output = WMEditingPolicy.punctuation(value, before: proxy.documentContextBeforeInput,
                                                 after: proxy.documentContextAfterInput, enabled: true,
                                                 selection: proxy.selectedText)
        }
        editDocument { proxy.insertText(output) }
        if shifted { shifted = false; render() }
        else { refreshSuggestions() }
    }
    private func allowsProseSpacing(in type: UIKeyboardType?) -> Bool {
        // Treat specialized input fields conservatively; preserve literal text.
        switch type {
        case .some(.default), .some(.asciiCapable):
            return true
        default:
            return false
        }
    }

    private func insertSpace() {
        let proxy = textDocumentProxy
        var applied = false
        if let context = currentToken(for: .correction) {
            let candidates = WMNativeSuggestions.candidates(
                for: context.token, language: language.suggestionLanguage, correctionsOnly: true)
            let replacement = WMSuggestionPolicy.conservativeCorrection(context.token, candidates: candidates)
            #if DEBUG
            let status = candidates.isEmpty ? "none" : (candidates.count == 1 ? "unique" : "multiple")
            activationLog.notice("WM correction: candidates \(status, privacy: .public), approved \(replacement != nil, privacy: .public)")
            #endif
            if let replacement {
                editDocument {
                    for _ in context.token { proxy.deleteBackward() }
                    proxy.insertText(replacement + " ")
                }
                applied = true
            }
        }
        if !applied { editDocument { proxy.insertText(" ") } }
        clearSuggestions() // No composing word immediately after our own space.
    }

    private func press(_ item: WMKey) {
        invalidateGlide()
        switch item.action?.type {
        case "shift": shifted.toggle()
        case "delete": editDocument { textDocumentProxy.deleteBackward() }; refreshSuggestions(); return
        case "symbols": symbols.toggle(); extendedSymbols = false
        case "symbols_page": extendedSymbols.toggle()
        case "space": insertSpace(); return
        case "enter": editDocument { textDocumentProxy.insertText("\n") }; clearSuggestions(); return
        case "language_switch": return
        case "emoji":
            guard allowsEmoji else { return }
            showingEmoji = true
            shifted = false
        case nil: insert(item.label); return
        default: return
        }
        render()
    }
}
