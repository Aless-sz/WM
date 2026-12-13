import Foundation

/// Offline policy for delayed admission evidence. A ticket tags a request
/// *before* a future observer samples resources; it does not prove those facts.
/// Keep the observer, synchronization and actual worker out of this policy.
struct WMAIAdmissionFreshness {
    struct Check: Equatable { fileprivate let id: UUID }
    typealias Token = WMAIResourceReclamation.Token
    enum Refusal: Error, Equatable {
        case staleCheck
        case resources(WMAIResourceAdmission.StartRefusal)
    }

    private var reclamation = WMAIResourceReclamation()
    private var pendingCheck: Check?

    var state: WMAIResourceReclamation.State { reclamation.state }
    var reservedBytes: Int { reclamation.reservedBytes }

    /// Only one outstanding sample request exists. A new request supersedes
    /// the old one without queueing it or retaining a resource snapshot.
    mutating func requestCheck() -> Check? {
        guard state == .idle else { return nil }
        let check = Check(id: UUID())
        pendingCheck = check
        return check
    }

    /// Foreground/observer loss may invalidate an inflight sample without
    /// allowing a late cancellation to drop someone else's request.
    @discardableResult
    mutating func invalidate(_ check: Check) -> Bool {
        guard pendingCheck == check else { return false }
        pendingCheck = nil
        return true
    }

    mutating func start(_ plan: WMAISessionConfiguration.Plan, using check: Check,
                        snapshot: WMAIResourceSnapshot,
                        limits: WMAIExecutionLimits = .standard) -> Result<Token, Refusal> {
        guard invalidate(check) else { return .failure(.staleCheck) }
        // Consume evidence once, even if the sample is unsafe or the plan fails.
        return reclamation.start(plan, snapshot: snapshot, limits: limits).mapError(Refusal.resources)
    }

    @discardableResult
    mutating func cancel(_ token: Token) -> Bool { reclamation.cancel(token) }

    mutating func reassess(_ token: Token, snapshot: WMAIResourceSnapshot) -> WMAIResourceAdmission.Reassessment {
        reclamation.reassess(token, snapshot: snapshot)
    }

    mutating func admitChunk(for token: Token, bytes: Int, tokens: Int, elapsedMs: Int) -> Bool {
        reclamation.admitChunk(for: token, bytes: bytes, tokens: tokens, elapsedMs: elapsedMs)
    }

    mutating func checkDeadline(for token: Token, elapsedMs: Int) -> Bool {
        reclamation.checkDeadline(for: token, elapsedMs: elapsedMs)
    }

    mutating func acknowledgeStopped(_ token: Token) -> WMAIResourceReclamation.Acknowledgement {
        reclamation.acknowledgeStopped(token)
    }

    mutating func confirm(_ receipt: WMAIResourceReclamation.Receipt, resource: WMAIResourceReclamation.Resource,
                          for ticket: WMAIResourceReclamation.CleanupTicket) -> WMAIResourceReclamation.ReleaseResult {
        reclamation.confirm(receipt, resource: resource, for: ticket)
    }
}
