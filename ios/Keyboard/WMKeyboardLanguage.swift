enum WMKeyboardLanguage: String, CaseIterable {
    case esLatam = "es-419"
    case french = "fr-FR"
    case english = "en-US"

    var title: String {
        switch self {
        case .esLatam: return "Español (Latinoamérica)"
        case .french: return "Français (AZERTY)"
        case .english: return "English (QWERTY)"
        }
    }
    var suggestionLanguage: WMSuggestionPolicy.Language {
        switch self {
        case .esLatam: return .spanish
        case .english: return .english
        case .french: return .french
        }
    }
    var currency: String { self == .french ? "€" : "$" }

    /// Plain letter grid and long-press alternates from Android BuiltInLayouts.kt (MIT).
    /// Android-specific emoji alternates and dead-key composition are not part of this port.
    static let frenchRows = ["azertyuiop", "qsdfghjklm", "wxcvbn'"]
    static let frenchHolds: [String: [String]] = [
        "a": ["1", "à", "â", "æ", "á", "~", "%", "‰", "ä"], "z": ["2", "\\", "`"],
        "e": ["3", "é", "è", "ê", "ë", "ē", "|"], "r": ["4", "="], "t": ["5", "√", "["],
        "y": ["6", "ÿ", "]", "π"], "u": ["7", "ù", "ú", "û", "ü", "<", "÷"],
        "i": ["8", "ì", "í", "î", "ï", ">", "×"], "o": ["9", "ô", "ö", "œ", "ò", "ó", "ø", "§"], "p": ["0"],
        "q": ["@", "£"], "s": ["#", "¥", "ß"], "d": ["€", "$"], "f": ["_", "%", "‰"],
        "g": ["&", "^"], "h": ["-", "°"], "j": ["+", "±", "=", "≈", "≠", "∞"],
        "k": ["(", "<", "{", "["], "l": [")", ">", "}", "]"], "m": ["/"],
        "w": ["*", "\\"], "x": ["\"", "©"], "c": ["ç", "ć"], "v": [":", "™"],
        "b": [";", "%", "℅"], "n": ["!", "[", "ñ"], "'": ["?", "]", "‘", "’", "„"],
        ".": ["@", "'", ":", "-", "\"", "+", "%", "&", "?", ",", "!", "#", ")", "(", "/", ";", "…"]
    ]

    static let englishRows = ["qwertyuiop", "asdfghjkl", "zxcvbnm"]
    static let englishHolds: [String: [String]] = [
        "q": ["1"], "w": ["2"], "e": ["3", "è", "é", "ê", "ë"], "r": ["4"], "t": ["5"], "y": ["6"],
        "u": ["7", "ù", "ú", "û", "ü"], "i": ["8", "ì", "í", "î", "ï"], "o": ["9", "ò", "ó", "ô", "ö"], "p": ["0"],
        "a": ["@", "à", "á", "â", "ä", "å"], "s": ["#", "ß", "ś"], "d": ["$"], "f": ["_"],
        "g": ["&"], "h": ["-"], "j": ["+"], "k": ["("], "l": [")"],
        "z": ["*", "ż", "ź"], "x": ["\""], "c": ["'", "ç", "ć"], "v": [":"],
        "b": [";"], "n": ["!", "ñ", "ń"], "m": ["?"]
    ]

    var spacebarTitle: String {
        switch self {
        case .esLatam: return "Español"
        case .french: return "Français"
        case .english: return "English"
        }
    }

    // BuiltInLayouts.kt: SYMBOLS_FILL_ROW, SYMBOLS_2_NUMBER_ROW and symbolRows.
    // These plain rows are kept independent of UIKit and any palette.
    struct SymbolKey: Equatable {
        let title: String
        let holds: [String]
        init(_ title: String, _ holds: [String] = []) {
            self.title = title
            self.holds = holds
        }

        fileprivate func adding(_ hidden: SymbolKey, first: Bool) -> Self {
            var seen = Set([title] + holds)
            let additional = ([hidden.title] + hidden.holds).filter { !$0.isEmpty && seen.insert($0).inserted }
            return .init(title, first ? additional + holds : holds + additional)
        }
    }

    static let digitRow: [SymbolKey] = [
        .init("1", ["!", "¹", "₁"]), .init("2", ["@", "²", "₂", "½"]),
        .init("3", ["#", "³", "₃", "⅓", "⅔"]), .init("4", ["$", "⁴", "₄", "¼", "¾"]),
        .init("5", ["%", "⁵", "₅", "⅕", "⅖", "⅗", "⅘"]), .init("6", ["^", "⁶", "₆", "⅙", "⅚"]),
        .init("7", ["&", "⁷", "₇", "⅐"]), .init("8", ["*", "⁸", "₈", "⅛", "⅜", "⅝", "⅞"]),
        .init("9", ["(", "⁹", "₉", "⅑"]), .init("0", [")", "⁰", "₀", "⅒", "∅"])
    ]

    static let symbolFillRow = ["=", "\\", "<", ">", "[", "]", "{", "}", "|", "~"].map { SymbolKey($0) }
    static let symbolComparisonRow: [SymbolKey] = [
        .init("←", ["⟵", "↔"]), .init("→", ["⟶", "↦"]), .init("↑", ["↕"]), .init("↓"),
        .init("±", ["∓"]), .init("∞"), .init("≈", ["≅", "≡"]), .init("≠"),
        .init("≤", ["≪"]), .init("≥", ["≫"])
    ]

    private var commonSymbolRow: [SymbolKey] {
        let currencyHolds = self == .french ? ["$", "৳", "£", "¥", "₹", "₿"] : ["৳", "€", "£", "¥", "₹", "₿"]
        return [
            .init("@"), .init("#", ["№"]), .init(currency, currencyHolds),
            .init("%", ["‰"]), .init("&"), .init("-", ["_", "–", "—", "·"]),
            .init("+", ["±"]), .init("(", ["[", "{", "<"]), .init(")", ["]", "}", ">"]),
            .init("/", ["\\", "÷"])
        ]
    }

    private static let commonSymbolControls: [SymbolKey] = [
        .init("*", ["†", "★", "×"]), .init("\"", ["“", "”", "„", "«", "»"]),
        .init("'", ["‘", "’", "‚", "‹", "›"]), .init(":"), .init(";"),
        .init("!", ["¡"]), .init("?", ["¿", "‽"])
    ]

    private static let shiftedSymbols: [[SymbolKey]] = [
        [.init("~"), .init("`"), .init("|"), .init("•", ["◦", "‣", "♪", "♥", "♡", "♠", "♣", "♦"]),
         .init("√"), .init("π", ["Π", "℮"]), .init("÷"), .init("×"), .init("¶", ["§"]),
         .init("=", ["≠", "≈", "≤", "≥", "∆"])],
        [.init("৳"), .init("€"), .init("£", ["₺"]), .init("¥"), .init("₹"),
         .init("^", ["↑", "↓", "←", "→"]), .init("°", ["′", "″"]), .init("<", ["≤"]), .init(">", ["≥"]), .init("\\")],
        [.init("_"), .init("©"), .init("®"), .init("™"), .init("✓", ["✔", "✗", "☆", "★"]),
         .init("[", ["{"]), .init("]", ["}"])]
    ]

    /// Mirrors HiddenRowHolds.kt: when number row is off, its hidden symbols stay reachable
    /// by holding the key in the same column. Last row here is bracketed by controls in UIKit.
    func symbolGrid(extended: Bool, numberRow: Bool) -> [[SymbolKey]] {
        if extended {
            var rows = Self.shiftedSymbols
            if numberRow {
                rows.insert(Self.symbolComparisonRow, at: 0)
            } else {
                rows[0] = zip(rows[0], Self.symbolComparisonRow).map { $0.0.adding($0.1, first: false) }
            }
            return rows
        }
        let leading = numberRow
            ? [Self.digitRow, Self.symbolFillRow]
            : [zip(Self.digitRow, Self.symbolFillRow).map { $0.0.adding($0.1, first: true) }]
        return leading + [commonSymbolRow, Self.commonSymbolControls]
    }
}
