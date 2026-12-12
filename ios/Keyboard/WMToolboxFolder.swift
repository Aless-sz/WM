/// A keyboard-local group of known toolbox destinations only. It occupies
/// the first available member's position without mutating the flat order.
struct WMToolboxFolder {
    typealias Item = WMToolboxOrder.Item
    enum Cell: Equatable { case tool(Item), folder([Item]) }

    private(set) var members: [Item]

    init(stored: [String]? = nil) {
        let proposed = stored ?? []
        guard (2...Item.allCases.count).contains(proposed.count) else { members = []; return }
        let known = proposed.compactMap(Item.init(rawValue:))
        guard known.count == proposed.count, Set(known).count == known.count else { members = []; return }
        members = known
    }

    var stored: [String] { members.map(\.rawValue) }

    func cells(visible: [Item], ordinaryField: Bool) -> [Cell] {
        let grouped = members.filter { visible.contains($0) }
        guard ordinaryField, grouped.count >= 2 else { return visible.map(Cell.tool) }
        var inserted = false
        return visible.compactMap { item in
            guard grouped.contains(item) else { return .tool(item) }
            guard !inserted else { return nil }
            inserted = true
            return .folder(grouped)
        }
    }
}
