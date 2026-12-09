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

    static let extendedSymbolRows = [
        ["~", "`", "|", "•", "√", "π", "÷", "×", "¶", "="],
        ["৳", "€", "£", "¥", "₹", "^", "°", "<", ">", "\\"],
        ["_", "©", "®", "™", "✓", "[", "]"]
    ]
    static let extendedHolds: [String: [String]] = [
        "•": ["◦", "‣", "♪", "♥", "♡", "♠", "♣", "♦"], "π": ["Π", "℮"], "¶": ["§"],
        "=": ["≠", "≈", "≤", "≥", "∆"], "£": ["₺"], "^": ["↑", "↓", "←", "→"],
        "°": ["′", "″"], "<": ["≤"], ">": ["≥"], "✓": ["✔", "✗", "☆", "★"], "[": ["{"], "]": ["}"]
    ]
}
