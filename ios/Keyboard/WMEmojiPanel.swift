import UIKit

/// Android's catalog categories, with a small native iOS text-only selection.
/// No emoji art, keyword databases, history or downloadable resources are bundled.
enum WMEmojiCategory: String, CaseIterable {
    case smileys, people, animals, nature, food, travel, activities, objects, symbols, flags

    var display: (icon: String, label: String, glyphs: String) {
        switch self {
        case .smileys: return ("😀", "Caras", "😀 😃 😄 😁 😆 😅 🤣 😂 🙂 🙃 😉 😊 😇 😍 🤩 😘 😋 🤪 🤗 🤭 🤫 🤔 🙄 😬 😌 😴 🤯 🥳 😎 😢 😱 😡 ❤️ 🧡 💛 💚 💙 💜 🖤 🤍 💯")
        case .people: return ("👋", "Personas", "👋 🤚 ✋ 🖖 👌 ✌️ 🤞 🤟 🤘 👍 👎 👏 🙌 🤝 🙏 💪 👀 👶 🧑 👨 👩 🧓 🙋 🧑‍💻 💃 🕺")
        case .animals: return ("🐵", "Animales", "🐵 🐶 🦊 🐱 🦁 🐯 🐴 🦄 🐮 🐷 🐭 🐹 🐰 🐻 🐨 🐼 🐸 🐢 🐍 🐳 🐬 🐙 🦋 🐝")
        case .nature: return ("💐", "Naturaleza", "💐 🌸 💮 🌹 🥀 🌺 🌻 🌼 🌷 🌱 🌲 🌴 🌵 🌿 🍀 🍁 🌙 ☀️ ⭐ 🌈 ☂️ ⚡ ❄️ 🔥 🌊")
        case .food: return ("🍇", "Comida", "🍇 🍈 🍉 🍊 🍋 🍌 🍍 🥭 🍎 🍐 🍑 🍒 🍓 🥝 🥑 🌽 🍞 🧀 🍔 🍟 🍕 🌮 🍰 ☕")
        case .travel: return ("🌍", "Viajes", "🌍 🌎 🌏 🗺️ 🧭 🏔️ ⛰️ 🌋 🏝️ 🏞️ 🏡 🗼 🗽 🚂 🚌 🚑 🚕 🚗 🚲 ⛵ ✈️ 🛫 🚀 🕰️")
        case .activities: return ("🎃", "Actividades", "🎃 🎄 🎆 🎇 ✨ 🎈 🎉 🎊 🎁 🏆 🥇 ⚽ ⚾ 🏀 🏐 🏈 🎾 🏓 🎯 🎱 🎮 🎲")
        case .objects: return ("👓", "Objetos", "👓 🕶️ 🥽 👕 👖 🧥 👗 🎒 👟 🧢 💍 🎧 🎸 📱 💻 ⌨️ 🎬 📷 💡 📚 ✏️ 📝 🔒 🔑 🧰")
        case .symbols: return ("🏧", "Símbolos", "🏧 🚮 🚰 ♿ 🚻 ⚠️ ⛔ 🚫 ➡️ ⬅️ ➕ ➖ ➗ ♾️ ❓ ❗ ♻️ ✅ ❌")
        case .flags: return ("🏁", "Banderas", "🏁 🚩 🎌 🏴 🏳️ 🏳️‍🌈 🇦🇷 🇧🇴 🇧🇷 🇨🇦 🇨🇱 🇨🇴 🇨🇷 🇪🇨 🇪🇸 🇬🇧 🇯🇵 🇲🇽 🇵🇦 🇵🇪 🇵🇾 🇺🇸 🇺🇾 🇻🇪")
        }
    }
}

final class WMEmojiPanel: UIView {
    typealias MakeButton = (String, String, String, @escaping () -> Void) -> UIButton

    init(category: WMEmojiCategory, makeButton: MakeButton,
         selectCategory: @escaping (WMEmojiCategory) -> Void,
         insertGlyph: @escaping (String) -> Void) {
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
        shell.addArrangedSubview(categories)
        NSLayoutConstraint.activate([
            categories.heightAnchor.constraint(equalToConstant: 44),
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

        let browse = UIScrollView()
        browse.delaysContentTouches = false
        let grid = UIStackView()
        grid.axis = .vertical
        grid.spacing = 5
        grid.translatesAutoresizingMaskIntoConstraints = false
        browse.addSubview(grid)
        shell.addArrangedSubview(browse)
        NSLayoutConstraint.activate([
            grid.leadingAnchor.constraint(equalTo: browse.contentLayoutGuide.leadingAnchor),
            grid.trailingAnchor.constraint(equalTo: browse.contentLayoutGuide.trailingAnchor),
            grid.topAnchor.constraint(equalTo: browse.contentLayoutGuide.topAnchor),
            grid.bottomAnchor.constraint(equalTo: browse.contentLayoutGuide.bottomAnchor),
            grid.widthAnchor.constraint(equalTo: browse.frameLayoutGuide.widthAnchor)
        ])
        let glyphs = category.display.glyphs.split(separator: " ").map(String.init)
        let columns = 7
        for start in stride(from: 0, to: glyphs.count, by: columns) {
            let row = UIStackView()
            row.distribution = .fillEqually
            row.spacing = 4
            grid.addArrangedSubview(row)
            row.heightAnchor.constraint(equalToConstant: 44).isActive = true
            for index in start..<(start + columns) {
                if index < glyphs.count {
                    let glyph = glyphs[index]
                    row.addArrangedSubview(makeButton(glyph, glyph, "wm.k.emoji." + category.rawValue + "." + String(index)) {
                        insertGlyph(glyph)
                    })
                } else {
                    row.addArrangedSubview(UIView())
                }
            }
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) no disponible") }
}
