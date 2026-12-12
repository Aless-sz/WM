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

    /// Refill the positions of the displayed arrangement, leaving hidden or
    /// pinned tools in their original slots (Android mergedToolboxOrder).
    /// Treat a stale/partial/non-permutation proposal as a no-op.
    @discardableResult
    mutating func rearrange(visible: [Item], arranged: [Item]) -> Bool {
        let slots = Set(visible)
        guard !slots.isEmpty, visible == items.filter({ slots.contains($0) }),
              arranged.count == visible.count, Set(arranged) == slots else { return false }
        var next = 0
        items = items.map { item in
            guard slots.contains(item) else { return item }
            defer { next += 1 }
            return arranged[next]
        }
        return true
    }

    /// An explicit drop addresses the last rendered visible slot. Refill only
    /// those slots and never reinterpret a stale order or a missing target.
    @discardableResult
    mutating func drop(_ item: Item, onto target: Item, expecting visible: [Item]) -> Bool {
        guard let from = visible.firstIndex(of: item), let to = visible.firstIndex(of: target),
              from != to else { return false }
        var arranged = visible
        arranged.remove(at: from)
        arranged.insert(item, at: to)
        return rearrange(visible: visible, arranged: arranged)
    }

    func canMove(_ item: Item, earlier: Bool) -> Bool {
        guard let index = items.firstIndex(of: item) else { return false }
        return items.indices.contains(index + (earlier ? -1 : 1))
    }

    mutating func move(_ item: Item, earlier: Bool) {
        guard canMove(item, earlier: earlier), let index = items.firstIndex(of: item) else { return }
        var arranged = items
        arranged.swapAt(index, index + (earlier ? -1 : 1))
        rearrange(visible: items, arranged: arranged)
    }
}
