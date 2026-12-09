import Foundation

// UI-independent contract only. The real local and online engines are disabled:
// no model, provider SDK, network, storage, keyboard access, or permissions.
enum WMAIAction { case rewrite }
enum WMAIRoute { case simulation, local, online }
enum WMAIPrototypeError: Error, Equatable { case empty, tooLong, unavailable, stale }

struct WMAIPrototype {
    private let sessionID = UUID()
    private var generation: UInt64 = 0

    struct Preview {
        fileprivate let sessionID: UUID
        fileprivate let generation: UInt64
        let previewText: String
    }

    mutating func invalidate() { generation &+= 1 }

    mutating func preview(action: WMAIAction, route: WMAIRoute, explicitlyEntered text: String) throws -> Preview {
        invalidate()
        guard case .simulation = route else { throw WMAIPrototypeError.unavailable }
        guard text.utf8.count <= 1024 else { throw WMAIPrototypeError.tooLong }
        let sample = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !sample.isEmpty else { throw WMAIPrototypeError.empty }
        switch action {
        case .rewrite:
            return Preview(sessionID: sessionID, generation: generation, previewText: "Simulación (sin IA): " + sample)
        }
    }

    // Only the caller's explicit Apply can retrieve preview text; still no edit or send.
    mutating func confirm(_ preview: Preview) throws -> String {
        guard preview.sessionID == sessionID, preview.generation == generation else { throw WMAIPrototypeError.stale }
        invalidate()
        return preview.previewText
    }
}
