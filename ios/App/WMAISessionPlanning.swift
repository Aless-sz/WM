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
        let outputReserve: Int

        fileprivate init(memory: WMAIMemoryBudget.Plan, threads: Int, outputReserve: Int) {
            self.memory = memory
            self.threads = threads
            self.outputReserve = outputReserve
        }
    }

    func plan(weightsBytes: Int, kvBytesPerToken: Int, fixedBytes: Int, availableBytes: Int,
              trainedContext: Int, promptTokens: Int) throws -> Plan {
        let memory = try WMAIMemoryBudget.plan(.init(
            weightsBytes: weightsBytes, kvBytesPerToken: kvBytesPerToken, fixedBytes: fixedBytes,
            budgetBytes: availableBytes, modelContextTokens: min(contextCeiling, trainedContext),
            promptTokens: promptTokens, reserveOutputTokens: outputReserve))
        return Plan(memory: memory, threads: threads, outputReserve: outputReserve)
    }
}

/// Bounded counters for a future worker; never observes a real clock.
struct WMAIExecutionLimits {
    let maxElapsedMs: Int
    let maxBytes: Int
    let maxChunks: Int

    static let standard = Self(maxElapsedMs: 30_000, maxBytes: 16_384, maxChunks: 256)!

    init?(maxElapsedMs: Int, maxBytes: Int, maxChunks: Int) {
        guard (1...120_000).contains(maxElapsedMs), (1...65_536).contains(maxBytes),
              (1...1024).contains(maxChunks) else { return nil }
        self.maxElapsedMs = maxElapsedMs
        self.maxBytes = maxBytes
        self.maxChunks = maxChunks
    }

    fileprivate struct Meter {
        let limits: WMAIExecutionLimits
        var remainingTokens: Int
        var remainingBytes: Int
        var remainingChunks: Int
        var elapsedMs = 0

        mutating func consume(bytes: Int, tokens: Int, elapsedMs: Int) -> Bool {
            guard bytes > 0, bytes <= remainingBytes, tokens >= 0, tokens <= remainingTokens,
                  remainingChunks > 0, elapsedMs >= self.elapsedMs, elapsedMs < limits.maxElapsedMs
            else { return false }
            remainingBytes -= bytes
            remainingTokens -= tokens
            remainingChunks -= 1
            self.elapsedMs = elapsedMs
            return true
        }
    }
}

/// Ownership policy only. All tokens are opaque and retain no input or result.
/// Cancellation blocks a new start until the matching worker would acknowledge
/// completion. There is deliberately no worker, callback, clock or storage API.
struct WMAISessionLifecycle {
    struct Token: Equatable { fileprivate let id: UUID }
    enum State: Equatable { case idle, active(Token), draining(Token) }
    private(set) var state: State = .idle
    private(set) var reservedBytes = 0
    private var meter: WMAIExecutionLimits.Meter?

    mutating func start(_ plan: WMAISessionConfiguration.Plan,
                        limits: WMAIExecutionLimits = .standard) -> Token? {
        guard state == .idle, plan.memory.requiredContextTokens > 0,
              plan.memory.estimatedBytes > 0, (1...4).contains(plan.threads) else { return nil }
        let token = Token(id: UUID())
        reservedBytes = plan.memory.estimatedBytes
        meter = .init(limits: limits, remainingTokens: plan.outputReserve,
                      remainingBytes: limits.maxBytes, remainingChunks: limits.maxChunks)
        state = .active(token)
        return token
    }

    func acceptsResult(for token: Token) -> Bool { state == .active(token) }

    /// Pass only metadata from a future bounded worker. Limit violation drains
    /// this owner; a late or unrelated callback cannot alter another owner.
    mutating func admitChunk(for token: Token, bytes: Int, tokens: Int, elapsedMs: Int) -> Bool {
        guard state == .active(token) else { return false }
        if meter?.consume(bytes: bytes, tokens: tokens, elapsedMs: elapsedMs) == true { return true }
        cancel(token)
        return false
    }

    /// Applies the deadline even when a worker has returned no chunks.
    mutating func checkDeadline(for token: Token, elapsedMs: Int) -> Bool {
        guard state == .active(token), let current = meter else { return false }
        guard elapsedMs >= current.elapsedMs, elapsedMs < current.limits.maxElapsedMs else {
            cancel(token)
            return false
        }
        meter?.elapsedMs = elapsedMs
        return true
    }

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
            clearOwner()
            return .accepted
        case .draining(let current) where current == token:
            clearOwner()
            return .cancelled
        default:
            return .stale
        }
    }

    private mutating func clearOwner() {
        state = .idle
        meter = nil
        reservedBytes = 0
    }

}
