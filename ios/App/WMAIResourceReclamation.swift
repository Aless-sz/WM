/// App-only accounting for a future worker and its cleanup owner. This is a
/// pure policy: no allocator, callback, output, clock, model, or OS signal is
/// touched here. Callers would have to serialize events and verify the
/// ownership facts they report. It does not measure physical RAM returned.
struct WMAIResourceReclamation {
    typealias Token = WMAIResourceAdmission.Token

    /// Every group is required even when a plan never acquired it. Fixed
    /// enumeration keeps the cleanup ledger bounded, with no queue or cache.
    enum Resource: CaseIterable, Hashable {
        case execution
        case weightsAndMappings
        case workingBuffers
    }

    enum Receipt: Equatable {
        case released
        case neverAcquired
        case unconfirmed
    }

    struct CleanupTicket: Equatable { fileprivate let token: Token }

    enum State: Equatable {
        case idle
        case running(Token)
        case draining(Token)
        case awaitingRelease(CleanupTicket)
    }

    enum Acknowledgement: Equatable {
        case needsRelease(CleanupTicket)
        case duplicate
        case stale
    }

    enum ReleaseResult: Equatable {
        case waiting
        case duplicate
        case unconfirmed
        case stale
        case complete(WMAISessionLifecycle.Finish)
    }

    private var admission = WMAIResourceAdmission()
    private var cleanup: CleanupTicket?
    private var released: Set<Resource> = []
    var reservedBytes: Int { admission.reservedBytes }
    var state: State {
        if let cleanup { return .awaitingRelease(cleanup) }
        switch admission.state {
        case .idle: return .idle
        case .active(let token): return .running(token)
        case .draining(let token): return .draining(token)
        }
    }

    mutating func start(_ plan: WMAISessionConfiguration.Plan, snapshot: WMAIResourceSnapshot,
                        limits: WMAIExecutionLimits = .standard) -> Result<Token, WMAIResourceAdmission.StartRefusal> {
        admission.start(plan, snapshot: snapshot, limits: limits)
    }

    /// An unsafe observation can still invalidate completion while cleanup
    /// is underway. It cannot destroy accounting or skip any receipt.
    mutating func reassess(_ token: Token, snapshot: WMAIResourceSnapshot) -> WMAIResourceAdmission.Reassessment {
        admission.reassess(token, snapshot: snapshot)
    }

    @discardableResult
    mutating func cancel(_ token: Token) -> Bool { admission.cancel(token) }

    mutating func admitChunk(for token: Token, bytes: Int, tokens: Int, elapsedMs: Int) -> Bool {
        guard cleanup == nil else { return false }
        return admission.admitChunk(for: token, bytes: bytes, tokens: tokens, elapsedMs: elapsedMs)
    }

    mutating func checkDeadline(for token: Token, elapsedMs: Int) -> Bool {
        guard cleanup == nil else { return false }
        return admission.checkDeadline(for: token, elapsedMs: elapsedMs)
    }

    /// The owner explicitly attests the matching worker has stopped and
    /// will not produce further work. That is not a cleanup receipt.
    mutating func acknowledgeStopped(_ token: Token) -> Acknowledgement {
        if let cleanup { return cleanup.token == token ? .duplicate : .stale }
        guard admission.state == .active(token) || admission.state == .draining(token) else { return .stale }
        let ticket = CleanupTicket(token: token)
        cleanup = ticket
        return .needsRelease(ticket)
    }

    /// A positive receipt means a cleanup owner verified it no longer holds
    /// the given resources, not that the kernel reclaimed resident pages.
    /// Nil, ambiguous, duplicate and foreign receipts never release a lease.
    mutating func confirm(_ receipt: Receipt, resource: Resource, for ticket: CleanupTicket) -> ReleaseResult {
        guard cleanup == ticket else { return .stale }
        guard receipt != .unconfirmed else { return .unconfirmed }
        guard released.insert(resource).inserted else { return .duplicate }
        guard released.count == Resource.allCases.count else { return .waiting }

        let outcome = admission.finish(ticket.token)
        // The same private admission has held the ticket's lease throughout.
        // If that invariant changes, retain the barrier instead of reopening.
        guard outcome != .stale else { return .stale }
        cleanup = nil
        released.removeAll(keepingCapacity: false)
        return .complete(outcome)
    }
}
