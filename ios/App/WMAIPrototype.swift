import Foundation

#if WM_AI_TEST_DOUBLES && (!DEBUG || !os(Linux))
#error("AI test doubles are restricted to the Linux Debug policy suite.")
#endif

// App-only contract. There is no real engine, transport, model, provider
// SDK, keyboard access, persistence, or permission in this file.
enum WMAIAction: Equatable { case rewrite }
enum WMAIRoute { case simulation, local, online }
enum WMAIPrototypeError: Error, Equatable { case empty, tooLong, unavailable, stale, invalidOutput }

struct WMAIProviderRequest {
    let action: WMAIAction
    let explicitText: String

    fileprivate init(action: WMAIAction, explicitText: String) {
        self.action = action
        self.explicitText = explicitText
    }
}

#if DEBUG && os(Linux) && WM_AI_TEST_DOUBLES
struct WMAITestAdapters {
    var local: ((WMAIProviderRequest) throws -> String)? = nil
    var online: ((WMAIProviderRequest) throws -> String)? = nil
}
#endif

struct WMAIPrototype {
    private static let inputLimit = 1024
    private static let outputLimit = 2048
    private let sessionID = UUID()
    private var generation: UInt64 = 0

    #if DEBUG && os(Linux) && WM_AI_TEST_DOUBLES
    private var adapters = WMAITestAdapters()

    init(testAdapters: WMAITestAdapters) {
        self.adapters = testAdapters
    }
    #endif

    init() {}

    struct Preview {
        fileprivate let sessionID: UUID
        fileprivate let generation: UInt64
        let previewText: String
    }

    mutating func invalidate() { generation &+= 1 }

    mutating func preview(action: WMAIAction, route: WMAIRoute, explicitlyEntered text: String) throws -> Preview {
        invalidate()
        switch route {
        case .simulation:
            let request = try Self.request(action: action, input: text)
            return makePreview("Simulación (sin IA): " + request.explicitText)
        case .local, .online:
            #if DEBUG && os(Linux) && WM_AI_TEST_DOUBLES
            let adapter: ((WMAIProviderRequest) throws -> String)?
            let label: String
            switch route {
            case .local:
                adapter = adapters.local
                label = "Simulación local (sin IA): "
            case .online:
                adapter = adapters.online
                label = "Simulación online (sin red): "
            case .simulation:
                throw WMAIPrototypeError.unavailable
            }
            guard let adapter else { throw WMAIPrototypeError.unavailable }
            let request = try Self.request(action: action, input: text)
            let raw: String
            do { raw = try adapter(request) }
            catch { throw WMAIPrototypeError.unavailable }
            guard raw.utf8.count <= Self.outputLimit else { throw WMAIPrototypeError.invalidOutput }
            let result = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !result.isEmpty else { throw WMAIPrototypeError.invalidOutput }
            return makePreview(label + result)
            #else
            throw WMAIPrototypeError.unavailable
            #endif
        }
    }

    private static func request(action: WMAIAction, input: String) throws -> WMAIProviderRequest {
        guard input.utf8.count <= inputLimit else { throw WMAIPrototypeError.tooLong }
        let sample = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !sample.isEmpty else { throw WMAIPrototypeError.empty }
        return WMAIProviderRequest(action: action, explicitText: sample)
    }

    private func makePreview(_ text: String) -> Preview {
        Preview(sessionID: sessionID, generation: generation, previewText: text)
    }

    // Only the caller's explicit Apply can retrieve preview text; still no edit or send.
    mutating func confirm(_ preview: Preview) throws -> String {
        guard preview.sessionID == sessionID, preview.generation == generation else { throw WMAIPrototypeError.stale }
        invalidate()
        return preview.previewText
    }
}
