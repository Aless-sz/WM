/// Only the four executable toolbox destinations are reorderable. Navigation
/// controls stay in fixed positions and are never loaded from preferences.
struct WMToolboxOrder {
    enum Item: String, CaseIterable {
        case emoji, calculator, cursor, symbols

        var title: String {
            switch self {
            case .emoji: return "Emojis"
            case .calculator: return "Calculadora"
            case .cursor: return "Cursor"
            case .symbols: return "Símbolos"
            }
        }
    }

    private(set) var items: [Item]

    init(stored: [String]? = nil) {
        var seen = Set<Item>()
        let known = (stored ?? []).prefix(24).compactMap(Item.init(rawValue:))
        items = (known + Item.allCases).filter { seen.insert($0).inserted }
    }

    var stored: [String] { items.map(\.rawValue) }

    func visible(ordinaryField: Bool) -> [Item] {
        ordinaryField ? items : items.filter { $0 == .symbols }
    }

    func canMove(_ item: Item, earlier: Bool) -> Bool {
        guard let index = items.firstIndex(of: item) else { return false }
        return items.indices.contains(index + (earlier ? -1 : 1))
    }

    mutating func move(_ item: Item, earlier: Bool) {
        guard canMove(item, earlier: earlier), let index = items.firstIndex(of: item) else { return }
        items.swapAt(index, index + (earlier ? -1 : 1))
    }
}
