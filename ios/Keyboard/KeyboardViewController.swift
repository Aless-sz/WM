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
    private var stack = UIStackView()

    override func viewDidLoad() {
        super.viewDidLoad()
        dark = traitCollection.userInterfaceStyle == .dark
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
    @objc private func hideKeyboard() { dismissKeyboard() }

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
    private func button(_ title: String, action: @escaping () -> Void) -> UIButton {
        let b = UIButton(type: .system)
        b.setTitle(title, for: .normal)
        b.titleLabel?.font = .systemFont(ofSize: 19, weight: .medium)
        b.setTitleColor(dark ? .white : .black, for: .normal)
        b.backgroundColor = dark ? UIColor(white: 0.25, alpha: 1) : .white
        b.layer.cornerRadius = 7
        b.addAction(UIAction { _ in action() }, for: .touchUpInside)
        return b
    }
    private func render() {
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
        toolbar.addArrangedSubview(button("Tema") { [weak self] in
            guard let self else { return }
            self.dark.toggle(); self.render()
        })
        toolbar.addArrangedSubview(button("Ocultar") { [weak self] in self?.dismissKeyboard() })
        stack.addArrangedSubview(toolbar)
        toolbar.heightAnchor.constraint(equalToConstant: 36).isActive = true
        var previous: UIStackView?
        for keys in rows() {
            let row = UIStackView()
            row.spacing = 4
            stack.addArrangedSubview(row)
            if let previous { row.heightAnchor.constraint(equalTo: previous.heightAnchor).isActive = true }
            previous = row
            var first: (UIButton, CGFloat)?
            for item in keys {
                if item.action?.type == "language_switch" && !needsInputModeSwitchKey { continue }
                let title = item.action?.type == "space" ? "espacio" : (shifted && item.action == nil && !symbols ? item.label.uppercased() : item.label)
                let b = button(title) { [weak self] in self?.press(item) }
                if item.action?.type == "language_switch" {
                    b.accessibilityLabel = "Cambiar teclado"
                    b.addTarget(self, action: #selector(handleInputModeList(from:with:)), for: .allTouchEvents)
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
    }
    private func insert(_ text: String) {
        textDocumentProxy.insertText(shifted && !symbols ? text.uppercased() : text)
        if shifted { shifted = false; render() }
    }
    private func press(_ item: WMKey) {
        switch item.action?.type {
        case "shift": shifted.toggle()
        case "delete": textDocumentProxy.deleteBackward(); return
        case "symbols": symbols.toggle()
        case "space": textDocumentProxy.insertText(" "); return
        case "enter": textDocumentProxy.insertText("\n"); return
        case "language_switch": return
        case nil: insert(item.label); return
        default: return
        }
        render()
    }
}
