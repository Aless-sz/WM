import UIKit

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

final class KeyboardViewController: UIInputViewController {
    private var letters: [[WMKey]] = []
    private var shifted = false
    private var symbols = false
    private var dark = false
    private var accent = 0
    private var rounded = true
    private var animateKeys = true
    private var punctuationSpace = true
    private var showingSettings = false
    private var suggestionsEnabled = false
    private var suggestionBar: UIStackView?
    private var applyingSuggestion = false
    private var renderedSwitchKey: Bool?
    private let prefs = UserDefaults.standard
    private var accentColor: UIColor {
        [UIColor.systemBlue, .systemPurple, .systemTeal, .systemOrange][accent % 4]
    }
    private func persist() {
        prefs.set(dark, forKey: "wm.dark")
        prefs.set(accent, forKey: "wm.accent")
        prefs.set(rounded, forKey: "wm.rounded")
        prefs.set(animateKeys, forKey: "wm.animation")
        prefs.set(punctuationSpace, forKey: "wm.punctuationSpace")
        prefs.set(suggestionsEnabled, forKey: "wm.localSuggestions")
    }
    private var stack = UIStackView()

    override func viewDidLoad() {
        super.viewDidLoad()
        prefs.register(defaults: ["wm.dark": traitCollection.userInterfaceStyle == .dark,
                                  "wm.accent": 0, "wm.rounded": true,
                                  "wm.animation": true, "wm.punctuationSpace": true])
        dark = prefs.bool(forKey: "wm.dark")
        accent = max(0, min(3, prefs.integer(forKey: "wm.accent")))
        rounded = prefs.bool(forKey: "wm.rounded")
        animateKeys = prefs.bool(forKey: "wm.animation")
        punctuationSpace = prefs.bool(forKey: "wm.punctuationSpace")
        suggestionsEnabled = prefs.bool(forKey: "wm.localSuggestions")
        if let url = Bundle.main.url(forResource: "es_latam.wmlayout", withExtension: "json"),
           let data = try? Data(contentsOf: url),
           let model = try? JSONDecoder().decode(WMLayout.self, from: data) {
            letters = model.layout.layers["letters"]?.rows ?? []
        }
        if letters.isEmpty {
            letters = [
                "qwertyuiop".map { WMKey(label: String($0)) },
                "asdfghjklñ".map { WMKey(label: String($0)) },
                [key("⇧", "shift", 1.5)] + "zxcvbnm".map { WMKey(label: String($0)) } + [key("⌫", "delete", 1.5)],
                bottomRow()
            ]
        }
        let height = view.heightAnchor.constraint(equalToConstant: 270)
        height.priority = UILayoutPriority(750)
        height.isActive = true
        let swipe = UISwipeGestureRecognizer(target: self, action: #selector(hideKeyboard))
        swipe.direction = .down
        view.addGestureRecognizer(swipe)
        render()
    }
    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        if renderedSwitchKey != needsInputModeSwitchKey { render() }
        else { refreshSuggestions() }
    }

    override func textDidChange(_ textInput: UITextInput?) {
        super.textDidChange(textInput)
        guard isViewLoaded, !applyingSuggestion else { return }
        if renderedSwitchKey != needsInputModeSwitchKey { render() }
        else { refreshSuggestions() }
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        clearSuggestions()
    }

    @objc private func hideKeyboard() { dismissKeyboard() }

    private func currentSuggestionToken() -> String? {
        guard suggestionsEnabled, WMNativeSuggestions.available, !symbols, !showingSettings else { return nil }
        let proxy = textDocumentProxy
        guard proxy.keyboardType == .default, proxy.isSecureTextEntry != true,
              proxy.autocorrectionType != .no else { return nil }
        return WMSuggestionPolicy.token(before: proxy.documentContextBeforeInput,
                                        after: proxy.documentContextAfterInput,
                                        selection: proxy.selectedText)
    }

    private func clearSuggestions() {
        guard let bar = suggestionBar else { return }
        for child in bar.arrangedSubviews { child.removeFromSuperview() }
        bar.isHidden = true
    }

    private func refreshSuggestions() {
        clearSuggestions()
        guard let bar = suggestionBar, let token = currentSuggestionToken() else { return }
        let candidates = WMNativeSuggestions.candidates(for: token)
        guard !candidates.isEmpty else { return }
        bar.isHidden = false
        for candidate in candidates {
            // Only candidates reach the UI; do not retain the document token.
            bar.addArrangedSubview(button(candidate, accessibilityLabel: "Sugerencia: " + candidate) { [weak self] in
                guard let self, let liveToken = self.currentSuggestionToken(),
                      WMNativeSuggestions.candidates(for: liveToken).contains(candidate) else { return }
                self.applyingSuggestion = true
                defer {
                    self.applyingSuggestion = false
                    self.refreshSuggestions()
                }
                let proxy = self.textDocumentProxy
                for _ in liveToken { proxy.deleteBackward() }
                proxy.insertText(candidate + (proxy.documentContextAfterInput?.isEmpty == true ? " " : ""))
            })
        }
    }

    private func key(_ title: String, _ action: String, _ width: Double = 1) -> WMKey {
        WMKey(label: title, action: .init(type: action), width: width)
    }
    private func bottomRow() -> [WMKey] {
        [key(symbols ? "ABC" : "?123", "symbols", 1.5), WMKey(label: ","), key("🌐", "language_switch"), key(" ", "space", 4), WMKey(label: "."), key("⏎", "enter", 1.5)]
    }
    private func rows() -> [[WMKey]] {
        if !symbols { return letters }
        return ["1234567890".map { WMKey(label: String($0)) },
                "@#$%&-+()".map { WMKey(label: String($0)) },
                "¿?¡!/:;".map { WMKey(label: String($0)) } + [key("⌫", "delete", 1.5)],
                bottomRow()]
    }
    private func button(_ title: String, accessibilityLabel: String? = nil,
                        action: @escaping () -> Void) -> UIButton {
        let b = UIButton(type: .system)
        b.setTitle(title, for: .normal)
        b.titleLabel?.font = .systemFont(ofSize: 19, weight: .medium)
        b.titleLabel?.adjustsFontSizeToFitWidth = true
        b.titleLabel?.minimumScaleFactor = 0.65
        b.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        if let accessibilityLabel { b.accessibilityLabel = accessibilityLabel }
        b.setTitleColor(dark ? .white : .black, for: .normal)
        b.backgroundColor = dark ? UIColor(white: 0.25, alpha: 1) : .white
        b.layer.cornerRadius = rounded ? 10 : 2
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
    private func configureSwitchKey(_ button: UIButton) {
        button.accessibilityLabel = "Cambiar teclado"
        button.addTarget(self, action: #selector(handleInputModeList(from:with:)), for: .allTouchEvents)
    }

    private func render() {
        let showSwitchKey = needsInputModeSwitchKey
        renderedSwitchKey = showSwitchKey
        suggestionBar = nil
        stack.removeFromSuperview()
        stack = UIStackView()
        stack.axis = .vertical
        stack.spacing = 5
        stack.translatesAutoresizingMaskIntoConstraints = false
        view.backgroundColor = dark ? UIColor(white: 0.12, alpha: 1) : UIColor(white: 0.86, alpha: 1)
        view.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 4),
            stack.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -4),
            stack.topAnchor.constraint(equalTo: view.topAnchor, constant: 5),
            stack.bottomAnchor.constraint(equalTo: view.bottomAnchor, constant: -5)])
        let toolbar = UIStackView()
        toolbar.spacing = 5
        toolbar.distribution = .fillEqually
        toolbar.addArrangedSubview(button(showingSettings ? "Teclado" : "Ajustes") { [weak self] in
            guard let self else { return }
            self.showingSettings.toggle(); self.render()
        })
        toolbar.addArrangedSubview(button("←", accessibilityLabel: "Mover cursor a la izquierda") { [weak self] in self?.textDocumentProxy.adjustTextPosition(byCharacterOffset: -1) })
        toolbar.addArrangedSubview(button("→", accessibilityLabel: "Mover cursor a la derecha") { [weak self] in self?.textDocumentProxy.adjustTextPosition(byCharacterOffset: 1) })
        if showingSettings && showSwitchKey {
            let switchKey = button("🌐") {}
            configureSwitchKey(switchKey)
            toolbar.addArrangedSubview(switchKey)
        }
        toolbar.addArrangedSubview(button("Ocultar", accessibilityLabel: "Ocultar teclado") { [weak self] in self?.dismissKeyboard() })
        stack.addArrangedSubview(toolbar)
        toolbar.heightAnchor.constraint(equalToConstant: 36).isActive = true
        if showingSettings {
            var settings: [(String, () -> Void)] = [
                (dark ? "Tema: oscuro" : "Tema: claro", { [weak self] in self?.dark.toggle() }),
                ("Color de acento", { [weak self] in guard let self else { return }; self.accent = (self.accent + 1) % 4 }),
                (rounded ? "Teclas redondeadas" : "Teclas rectas", { [weak self] in self?.rounded.toggle() }),
                (animateKeys ? "Animación: sí" : "Animación: no", { [weak self] in self?.animateKeys.toggle() }),
                (punctuationSpace ? "Espacio tras signos: sí" : "Espacio tras signos: no", { [weak self] in self?.punctuationSpace.toggle() })
            ]
            if WMNativeSuggestions.available {
                settings.append(("Sugerencias locales: " + (suggestionsEnabled ? "sí" : "no"),
                                 { [weak self] in self?.suggestionsEnabled.toggle() }))
            }
            let controls = UIStackView()
            controls.axis = .vertical
            controls.distribution = .fillEqually
            controls.spacing = 4
            for (title, change) in settings {
                controls.addArrangedSubview(button(title) { [weak self] in
                    change(); self?.persist(); self?.render()
                })
            }
            stack.addArrangedSubview(controls)
            return
        }
        if suggestionsEnabled && WMNativeSuggestions.available {
            let suggestions = UIStackView()
            suggestions.spacing = 4
            suggestions.distribution = .fillEqually
            suggestions.isHidden = true
            stack.addArrangedSubview(suggestions)
            let height = suggestions.heightAnchor.constraint(equalToConstant: 32)
            height.priority = .defaultHigh
            height.isActive = true
            suggestionBar = suggestions
        }
        var previous: UIStackView?
        for keys in rows() {
            let row = UIStackView()
            row.spacing = 4
            stack.addArrangedSubview(row)
            if let previous { row.heightAnchor.constraint(equalTo: previous.heightAnchor).isActive = true }
            previous = row
            var first: (UIButton, CGFloat)?
            for item in keys {
                let action = item.action?.type
                if action == "language_switch" && !showSwitchKey { continue }
                let title = item.action?.type == "space" ? "espacio" : (shifted && item.action == nil && !symbols ? item.label.uppercased() : item.label)
                let b = button(title) { [weak self] in self?.press(item) }
                if ["shift", "delete", "enter", "symbols"].contains(item.action?.type ?? "") {
                    b.backgroundColor = accentColor
                    b.setTitleColor(.white, for: .normal)
                }
                switch action {
                case "language_switch": configureSwitchKey(b)
                case "shift":
                    b.accessibilityLabel = "Mayúsculas"
                    if shifted { b.accessibilityTraits.insert(.selected) }
                case "delete": b.accessibilityLabel = "Borrar"
                case "enter": b.accessibilityLabel = "Salto de línea"
                case "symbols": b.accessibilityLabel = symbols ? "Mostrar letras" : "Mostrar números y símbolos"
                default: break
                }
                if let values = item.longPress, !values.isEmpty {
                    b.menu = UIMenu(children: values.map { value in UIAction(title: value) { [weak self] _ in self?.insert(value) } })
                    b.showsMenuAsPrimaryAction = false
                }
                row.addArrangedSubview(b)
                let w = CGFloat(item.width ?? 1)
                if let first { b.widthAnchor.constraint(equalTo: first.0.widthAnchor, multiplier: w / first.1).isActive = true }
                else { first = (b, w) }
            }
        }
        refreshSuggestions()
    }
    private func insert(_ text: String) {
        let value = shifted && !symbols ? text.uppercased() : text
        let proxy = textDocumentProxy
        let output = WMEditingPolicy.punctuation(value, before: proxy.documentContextBeforeInput,
                                                  after: proxy.documentContextAfterInput,
                                                  enabled: punctuationSpace && !symbols &&
                                                  allowsProseSpacing(in: proxy.keyboardType),
                                                  selection: proxy.selectedText)
        proxy.insertText(output)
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

    private func press(_ item: WMKey) {
        switch item.action?.type {
        case "shift": shifted.toggle()
        case "delete": textDocumentProxy.deleteBackward(); refreshSuggestions(); return
        case "symbols": symbols.toggle()
        case "space": textDocumentProxy.insertText(" "); refreshSuggestions(); return
        case "enter": textDocumentProxy.insertText("\n"); refreshSuggestions(); return
        case "language_switch": return
        case nil: insert(item.label); return
        default: return
        }
        render()
    }
}
