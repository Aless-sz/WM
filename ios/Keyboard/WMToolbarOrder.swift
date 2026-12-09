enum WMToolbarItem: String, CaseIterable {
    case emoji, cursor, symbols

    var label: String {
        switch self {
        case .emoji: return "Emojis"
        case .cursor: return "Flechas del cursor"
        case .symbols: return "Números y símbolos"
        }
    }
}

/// Only stable, local UIKit actions are representable. Unknown or duplicated
/// preference values never become commands. Inactive tools keep their position.
struct WMToolbarOrder {
    private(set) var order: [WMToolbarItem]
    private(set) var enabled: Set<WMToolbarItem>

    init(order stored: [String]? = nil, enabled visible: [String]? = nil, legacyCursor: Bool = true) {
        var seen = Set<WMToolbarItem>()
        let configured = (stored ?? []).compactMap(WMToolbarItem.init(rawValue:))
        order = (configured + WMToolbarItem.allCases).filter { seen.insert($0).inserted }
        if let visible {
            enabled = Set(visible.compactMap(WMToolbarItem.init(rawValue:)))
        } else {
            enabled = legacyCursor ? [.emoji, .cursor] : [.emoji]
        }
    }

    var active: [WMToolbarItem] { order.filter { enabled.contains($0) } }

    mutating func toggle(_ item: WMToolbarItem) {
        if !enabled.insert(item).inserted { enabled.remove(item) }
    }

    mutating func move(_ item: WMToolbarItem, earlier: Bool) {
        guard let index = order.firstIndex(of: item) else { return }
        let neighbor = earlier ? index - 1 : index + 1
        guard order.indices.contains(neighbor) else { return }
        order.swapAt(index, neighbor)
    }
}
