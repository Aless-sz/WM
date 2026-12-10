import UIKit

/// A lazily recycled grid: only visible cells keep UIKit views or controls.
final class WMEmojiPanel: UIView, UICollectionViewDataSource, UICollectionViewDelegateFlowLayout {
    private final class EmojiCell: UICollectionViewCell {
        var button: UIButton?
        var tap: (() -> Void)?
        override func prepareForReuse() {
            super.prepareForReuse()
            tap = nil
            button?.menu = nil
        }
    }

    private let makeButton: MakeButton
    private let category: WMEmojiCategory
    private var glyphs: [String]
    private var query = ""
    private var searching = false
    private var numbers = false
    private weak var gridView: UICollectionView?
    private weak var categoryTabs: UIScrollView?
    private weak var searchToggle: UIButton?
    private weak var resultToggle: UIButton?
    private let queryLabel = UILabel()
    private let searchKeys = UIStackView()
    private let insertGlyph: (String) -> Void
    private let catalog: WMEmojiCatalog
    typealias MakeButton = (String, String, String, @escaping () -> Void) -> UIButton

    init(category: WMEmojiCategory, makeButton: @escaping MakeButton,
         selectCategory: @escaping (WMEmojiCategory) -> Void,
         insertGlyph: @escaping (String) -> Void) {
        self.category = category
        self.makeButton = makeButton
        self.insertGlyph = insertGlyph
        let catalog = WMEmojiCatalog.bundled
        self.catalog = catalog
        self.glyphs = catalog.bases(in: category)
        super.init(frame: .zero)
        let shell = UIStackView()
        shell.axis = .vertical
        shell.spacing = 5
        shell.translatesAutoresizingMaskIntoConstraints = false
        addSubview(shell)
        NSLayoutConstraint.activate([
            shell.topAnchor.constraint(equalTo: topAnchor),
            shell.bottomAnchor.constraint(equalTo: bottomAnchor),
            shell.leadingAnchor.constraint(equalTo: leadingAnchor),
            shell.trailingAnchor.constraint(equalTo: trailingAnchor)
        ])

        let categories = UIScrollView()
        categories.showsHorizontalScrollIndicator = false
        let tabs = UIStackView()
        tabs.spacing = 5
        tabs.translatesAutoresizingMaskIntoConstraints = false
        categories.addSubview(tabs)
        let header = UIStackView()
        header.spacing = 4
        header.addArrangedSubview(categories)
        categoryTabs = categories
        let toggle = makeButton("⌕", "Buscar emojis", "wm.k.emoji.search") { [weak self] in
            self?.toggleSearch()
        }
        toggle.widthAnchor.constraint(equalToConstant: 44).isActive = true
        searchToggle = toggle
        queryLabel.font = .systemFont(ofSize: 15, weight: .medium)
        queryLabel.adjustsFontSizeToFitWidth = true
        queryLabel.minimumScaleFactor = 0.7
        queryLabel.textColor = toggle.titleColor(for: .normal)
        queryLabel.isAccessibilityElement = true
        queryLabel.accessibilityIdentifier = "wm.k.emoji.search.query"
        queryLabel.isHidden = true
        header.addArrangedSubview(queryLabel)
        let results = makeButton("Ver", "Mostrar resultados", "wm.k.emoji.search.results") { [weak self] in
            self?.toggleResults()
        }
        results.titleLabel?.font = .systemFont(ofSize: 14, weight: .medium)
        results.widthAnchor.constraint(equalToConstant: 50).isActive = true
        results.isHidden = true
        resultToggle = results
        header.addArrangedSubview(results)
        header.addArrangedSubview(toggle)
        shell.addArrangedSubview(header)
        NSLayoutConstraint.activate([
            header.heightAnchor.constraint(equalToConstant: 36),
            tabs.leadingAnchor.constraint(equalTo: categories.contentLayoutGuide.leadingAnchor),
            tabs.trailingAnchor.constraint(equalTo: categories.contentLayoutGuide.trailingAnchor),
            tabs.topAnchor.constraint(equalTo: categories.contentLayoutGuide.topAnchor),
            tabs.bottomAnchor.constraint(equalTo: categories.contentLayoutGuide.bottomAnchor),
            tabs.heightAnchor.constraint(equalTo: categories.frameLayoutGuide.heightAnchor)
        ])
        var currentTab: UIButton?
        for item in WMEmojiCategory.allCases {
            let display = item.display
            let tab = makeButton(display.icon, display.label, "wm.k.emoji.category." + item.rawValue) {
                selectCategory(item)
            }
            tab.widthAnchor.constraint(equalToConstant: 44).isActive = true
            if item == category {
                currentTab = tab
                tab.accessibilityTraits.insert(.selected)
                tab.layer.borderWidth = 1.5
                tab.layer.borderColor = tab.tintColor.cgColor
            }
            tabs.addArrangedSubview(tab)
        }
        if let currentTab {
            DispatchQueue.main.async { [weak categories, weak currentTab] in
                guard let categories, let currentTab else { return }
                categories.layoutIfNeeded()
                categories.scrollRectToVisible(currentTab.convert(currentTab.bounds, to: categories), animated: false)
            }
        }

        searchKeys.axis = .vertical
        searchKeys.spacing = 3
        searchKeys.isHidden = true
        shell.addArrangedSubview(searchKeys)
        let flow = UICollectionViewFlowLayout()
        flow.minimumLineSpacing = 5
        flow.minimumInteritemSpacing = 4
        let grid = UICollectionView(frame: .zero, collectionViewLayout: flow)
        grid.accessibilityIdentifier = "wm.k.emoji.grid"
        grid.backgroundColor = .clear
        grid.delaysContentTouches = false
        grid.alwaysBounceVertical = true
        grid.dataSource = self
        grid.delegate = self
        grid.register(EmojiCell.self, forCellWithReuseIdentifier: "emoji")
        shell.addArrangedSubview(grid)
        gridView = grid
    }

    private func toggleSearch() {
        searching.toggle()
        query = ""
        numbers = false
        categoryTabs?.isHidden = searching
        queryLabel.isHidden = !searching
        searchKeys.isHidden = !searching
        resultToggle?.isHidden = !searching
        resultToggle?.setTitle("Ver", for: .normal)
        resultToggle?.accessibilityLabel = "Mostrar resultados"
        searchToggle?.setTitle(searching ? "×" : "⌕", for: .normal)
        searchToggle?.accessibilityLabel = searching ? "Cerrar búsqueda de emojis" : "Buscar emojis"
        if searching { rebuildSearchKeys() }
        else {
            for row in searchKeys.arrangedSubviews { row.removeFromSuperview() }
        }
        refreshSearch()
    }

    private func toggleResults() {
        guard searching else { return }
        searchKeys.isHidden.toggle()
        resultToggle?.setTitle(searchKeys.isHidden ? "Editar" : "Ver", for: .normal)
        resultToggle?.accessibilityLabel = searchKeys.isHidden ? "Editar búsqueda" : "Mostrar resultados"
    }

    private func rebuildSearchKeys() {
        for row in searchKeys.arrangedSubviews { row.removeFromSuperview() }
        let rows = [numbers ? "1234567890" : "qwertyuiop", "asdfghjkl", "zxcvbnm"]
        for line in rows {
            let row = UIStackView()
            row.spacing = 3
            row.distribution = .fillEqually
            for character in line {
                let key = String(character)
                row.addArrangedSubview(searchKey(key, key, key) { [weak self] in self?.query.append(character) })
            }
            let height = row.heightAnchor.constraint(equalToConstant: 24)
            height.priority = .defaultHigh
            height.isActive = true
            searchKeys.addArrangedSubview(row)
        }
        let editing = UIStackView()
        editing.spacing = 3
        editing.distribution = .fillEqually
        editing.addArrangedSubview(searchKey(numbers ? "ABC" : "123", "Cambiar letras o números", "mode") { [weak self] in
            guard let self else { return }
            self.numbers.toggle()
            self.rebuildSearchKeys()
        })
        editing.addArrangedSubview(searchKey("Espacio", "Espacio de búsqueda", "space") { [weak self] in self?.query.append(" ") })
        editing.addArrangedSubview(searchKey("⌫", "Borrar último carácter de búsqueda", "backspace") { [weak self] in
            guard let self, !self.query.isEmpty else { return }
            self.query.removeLast()
        })
        editing.addArrangedSubview(searchKey("Limpiar", "Limpiar búsqueda", "clear") { [weak self] in self?.query = "" })
        let editHeight = editing.heightAnchor.constraint(equalToConstant: 24)
        editHeight.priority = .defaultHigh
        editHeight.isActive = true
        searchKeys.addArrangedSubview(editing)
    }

    private func searchKey(_ title: String, _ accessible: String, _ id: String,
                           action: @escaping () -> Void) -> UIButton {
        let button = makeButton(title, accessible, "wm.k.emoji.search.key." + id) { [weak self] in
            guard let self else { return }
            action()
            if self.query.count > WMEmojiSearch.queryLimit { self.query.removeLast() }
            self.refreshSearch()
        }
        button.titleLabel?.font = .systemFont(ofSize: 15, weight: .medium)
        return button
    }

    private func refreshSearch() {
        let term = query.trimmingCharacters(in: .whitespacesAndNewlines)
        if !searching {
            glyphs = catalog.bases(in: category)
        } else if term.count < 2 {
            queryLabel.text = query.isEmpty ? "Buscar en el catálogo" : query
            queryLabel.accessibilityLabel = queryLabel.text
            queryLabel.accessibilityHint = "Escribe al menos dos caracteres dentro del buscador."
            glyphs = []
        } else if let index = WMEmojiSearch.bundled {
            glyphs = index.matches(term)
            queryLabel.text = glyphs.isEmpty ? "\(query) · sin resultados" : query
            queryLabel.accessibilityLabel = queryLabel.text
            queryLabel.accessibilityHint = "\(glyphs.count) resultados."
        } else {
            glyphs = []
            queryLabel.text = "Búsqueda local no disponible"
            queryLabel.accessibilityLabel = queryLabel.text
            queryLabel.accessibilityHint = nil
        }
        gridView?.reloadData()
        gridView?.setContentOffset(.zero, animated: false)
    }

    func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int) -> Int {
        glyphs.count
    }

    func collectionView(_ collectionView: UICollectionView, layout collectionViewLayout: UICollectionViewLayout,
                        sizeForItemAt indexPath: IndexPath) -> CGSize {
        let columns = 7
        let width = collectionView.bounds.width
        guard width >= 31 else { return .zero }
        let face = max(1, floor((width - 4 * CGFloat(columns - 1)) / CGFloat(columns)))
        return CGSize(width: face, height: 44)
    }

    func collectionView(_ collectionView: UICollectionView, cellForItemAt indexPath: IndexPath) -> UICollectionViewCell {
        guard let cell = collectionView.dequeueReusableCell(withReuseIdentifier: "emoji", for: indexPath) as? EmojiCell else {
            assertionFailure("Emoji collection registered the wrong cell type")
            return UICollectionViewCell()
        }
        let glyph = glyphs[indexPath.item]
        let prefix = searching ? "wm.k.emoji.result." : "wm.k.emoji." + category.rawValue + "."
        let identifier = prefix + String(indexPath.item)
        let button: UIButton
        if let existing = cell.button {
            button = existing
        } else {
            button = makeButton(glyph, glyph, identifier) { [weak cell] in cell?.tap?() }
            button.translatesAutoresizingMaskIntoConstraints = false
            cell.isAccessibilityElement = false
            cell.contentView.addSubview(button)
            NSLayoutConstraint.activate([
                button.leadingAnchor.constraint(equalTo: cell.contentView.leadingAnchor),
                button.trailingAnchor.constraint(equalTo: cell.contentView.trailingAnchor),
                button.topAnchor.constraint(equalTo: cell.contentView.topAnchor),
                button.bottomAnchor.constraint(equalTo: cell.contentView.bottomAnchor),
            ])
            cell.button = button
        }
        cell.tap = { [weak self] in self?.insertGlyph(glyph) }
        button.setTitle(glyph, for: .normal)
        button.accessibilityLabel = glyph
        button.accessibilityIdentifier = identifier
        let related = catalog.forms(for: glyph)
        let tones = catalog.tones(for: glyph)
        if related.isEmpty && tones.isEmpty {
            button.menu = nil
            button.accessibilityHint = nil
        } else {
            // Build the large variant trees only when the user opens the menu.
            let options = UIDeferredMenuElement.uncached { [weak self] reply in
                guard let self else { reply([]); return }
                var variants: [UIMenuElement] = [self.action(glyph)]
                variants.append(contentsOf: self.toneOptions(tones))
                for form in related {
                    let formTones = self.catalog.tones(for: form)
                    variants.append(formTones.isEmpty ? self.action(form) :
                        UIMenu(title: form, children: [self.action(form)] + self.toneOptions(formTones)))
                }
                reply(variants)
            }
            button.menu = UIMenu(title: "Variantes", children: [options])
            button.showsMenuAsPrimaryAction = false
            button.accessibilityHint = "Mantén pulsado para elegir una variante."
        }
        return cell
    }

    private func action(_ glyph: String) -> UIAction {
        UIAction(title: glyph) { [weak self] _ in self?.insertGlyph(glyph) }
    }

    private func toneOptions(_ tones: [WMEmojiCatalog.Tone]) -> [UIMenuElement] {
        var choices: [UIMenuElement] = tones.filter { !$0.code.contains(",") }.map { action($0.glyph) }
        let mixed = tones.filter { $0.code.contains(",") }
        if !mixed.isEmpty {
            choices.append(UIMenu(title: "Tonos combinados", children: mixed.map { action($0.glyph) }))
        }
        return choices
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) no disponible") }
}
