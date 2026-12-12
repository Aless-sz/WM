import Foundation

/// App-only planning policy. Values are ceilings for a future text-only worker,
/// not device capabilities. No model, provider, execution or transport exists here.
struct WMAISessionConfiguration: Equatable {
    let contextCeiling: Int
    let outputReserve: Int
    let threads: Int

    init?(contextCeiling: Int, outputReserve: Int, threads: Int) {
        guard (128...4_096).contains(contextCeiling),
              (1...1_024).contains(outputReserve), outputReserve < contextCeiling,
              (1...4).contains(threads) else { return nil }
        self.contextCeiling = contextCeiling
        self.outputReserve = outputReserve
        self.threads = threads
    }

    struct Plan: Equatable {
        let memory: WMAIMemoryBudget.Plan
        let threads: Int

        fileprivate init(memory: WMAIMemoryBudget.Plan, threads: Int) {
            self.memory = memory
            self.threads = threads
        }
    }

    func plan(weightsBytes: Int, kvBytesPerToken: Int, fixedBytes: Int, availableBytes: Int,
              trainedContext: Int, promptTokens: Int) throws -> Plan {
        let memory = try WMAIMemoryBudget.plan(.init(
            weightsBytes: weightsBytes, kvBytesPerToken: kvBytesPerToken, fixedBytes: fixedBytes,
            budgetBytes: availableBytes, modelContextTokens: min(contextCeiling, trainedContext),
            promptTokens: promptTokens, reserveOutputTokens: outputReserve))
        return Plan(memory: memory, threads: threads)
    }
}

/// Ownership policy only. All tokens are opaque and retain no input or result.
/// Cancellation blocks a new start until the matching worker would acknowledge
/// completion. There is deliberately no worker, callback, clock or storage API.
struct WMAISessionLifecycle {
    struct Token: Equatable { fileprivate let id: UUID }
    enum State: Equatable { case idle, active(Token), draining(Token) }
    private(set) var state: State = .idle

    mutating func start(_ plan: WMAISessionConfiguration.Plan) -> Token? {
        guard state == .idle, plan.memory.requiredContextTokens > 0,
              plan.memory.estimatedBytes > 0, (1...4).contains(plan.threads) else { return nil }
        let token = Token(id: UUID())
        state = .active(token)
        return token
    }

    func acceptsResult(for token: Token) -> Bool { state == .active(token) }

    @discardableResult
    mutating func cancel(_ token: Token) -> Bool {
        guard state == .active(token) else { return false }
        state = .draining(token)
        return true
    }

    /// A completion after cancellation frees ownership without accepting its result.
    enum Finish: Equatable { case accepted, cancelled, stale }

    mutating func finish(_ token: Token) -> Finish {
        switch state {
        case .active(let current) where current == token:
            state = .idle
            return .accepted
        case .draining(let current) where current == token:
            state = .idle
            return .cancelled
        default:
            return .stale
        }
    }
}
