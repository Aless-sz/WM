/// Keyboard-private opt-in row of already-available local tools. No persisted
/// value can enable a clipboard, plugin, or other action outside this catalog.
struct WMSecondaryToolbar {
    typealias Item = WMToolboxOrder.Item
    static let defaultItems: [Item] = [.calculator, .symbols]
    static let rowHeight = 40.0

    var isEnabled = false
    private(set) var items = WMSecondaryToolbar.defaultItems

    /// A single versioned preference value keeps the toggle and order together.
    /// Missing or malformed preferences preserve the default-off behavior.
    init(stored: [String]? = nil) {
        guard let stored, (1...(Item.allCases.count + 1)).contains(stored.count),
              let mode = stored.first, mode == "on" || mode == "off" else { return }
        let list = stored.dropFirst().compactMap(Item.init(rawValue:))
        guard list.count == stored.count - 1, Set(list).count == list.count else { return }
        isEnabled = mode == "on"
        items = list
    }

    var stored: [String] { [isEnabled ? "on" : "off"] + items.map(\.rawValue) }

    func shown(ordinaryField: Bool, typingSurface: Bool) -> Bool {
        isEnabled && ordinaryField && typingSurface
    }

    /// Pins suppress tools on other surfaces only while the row is rendered.
    /// Candidates already reflect the caller's ordinary/filtered field policy;
    /// falling back restores only those candidates and never rewrites order.
    func toolboxItems(_ candidates: [Item], ordinaryField: Bool,
                      rowVisible: Bool) -> [Item] {
        guard shown(ordinaryField: ordinaryField, typingSurface: rowVisible) else { return candidates }
        return candidates.filter { !items.contains($0) }
    }

    func primaryItems(_ candidates: [WMToolbarItem], ordinaryField: Bool,
                      rowVisible: Bool) -> [WMToolbarItem] {
        guard shown(ordinaryField: ordinaryField, typingSurface: rowVisible) else { return candidates }
        return candidates.filter { primary in
            switch primary {
            case .emoji: return !items.contains(.emoji)
            case .cursor: return !items.contains(.cursor)
            case .symbols: return !items.contains(.symbols)
            }
        }
    }

    mutating func toggle(_ item: Item) {
        if let index = items.firstIndex(of: item) { items.remove(at: index) }
        else { items.append(item) }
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
