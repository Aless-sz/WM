/// Planning policy only. A future, audited app caller would supply these facts;
/// this type does not observe UIKit, launch a worker, read inputs or allocate a model.
struct WMAIResourceSnapshot: Equatable {
    enum Scene: Equatable { case active, inactive, unknown }
    enum Pressure: Equatable { case normal, elevated, unknown }

    let scene: Scene
    let pressure: Pressure
    /// Verified total bytes the worker may occupy, including allocations it
    /// already owns. This is NOT reported free RAM or the session's estimate.
    /// Nil means unavailable; the policy will not guess.
    let totalWorkerCeilingBytes: Int?

    enum Refusal: Error, Equatable {
        case sceneNotActive, pressureNotNormal, budgetUnavailable, planDoesNotFit
    }

    fileprivate func refusal(for plannedBytes: Int) -> Refusal? {
        guard scene == .active else { return .sceneNotActive }
        guard pressure == .normal else { return .pressureNotNormal }
        guard let limit = totalWorkerCeilingBytes, limit > 0 else { return .budgetUnavailable }
        guard plannedBytes > 0, plannedBytes <= limit else { return .planDoesNotFit }
        return nil
    }
}

/// App-only composition of resource admission and the existing bounded lease.
/// An unsafe resource update drains this lease; no resume, queue or fallback.
struct WMAIResourceAdmission {
    typealias Token = WMAISessionLifecycle.Token

    enum StartRefusal: Error, Equatable {
        case occupied
        case resources(WMAIResourceSnapshot.Refusal)
        case invalidPlan
    }
    enum Reassessment: Equatable {
        case admitted
        case draining(WMAIResourceSnapshot.Refusal)
        case notActive
    }

    private var lifecycle = WMAISessionLifecycle()
    var state: WMAISessionLifecycle.State { lifecycle.state }
    var reservedBytes: Int { lifecycle.reservedBytes }

    mutating func start(_ plan: WMAISessionConfiguration.Plan, snapshot: WMAIResourceSnapshot,
                        limits: WMAIExecutionLimits = .standard) -> Result<Token, StartRefusal> {
        guard state == .idle else { return .failure(.occupied) }
        if let refusal = snapshot.refusal(for: plan.memory.estimatedBytes) {
            return .failure(.resources(refusal))
        }
        guard let token = lifecycle.start(plan, limits: limits) else { return .failure(.invalidPlan) }
        return .success(token)
    }

    /// Call with the specific lease the observation belongs to.
    /// An unrelated observation is discarded even if it indicates a refusal.
    mutating func reassess(_ token: Token, snapshot: WMAIResourceSnapshot) -> Reassessment {
        guard lifecycle.acceptsResult(for: token) else { return .notActive }
        guard let refusal = snapshot.refusal(for: reservedBytes) else { return .admitted }
        _ = lifecycle.cancel(token)
        return .draining(refusal)
    }

    mutating func admitChunk(for token: Token, bytes: Int, tokens: Int, elapsedMs: Int) -> Bool {
        lifecycle.admitChunk(for: token, bytes: bytes, tokens: tokens, elapsedMs: elapsedMs)
    }

    mutating func checkDeadline(for token: Token, elapsedMs: Int) -> Bool {
        lifecycle.checkDeadline(for: token, elapsedMs: elapsedMs)
    }

    @discardableResult
    mutating func cancel(_ token: Token) -> Bool { lifecycle.cancel(token) }

    /// A matching acknowledgement is the only way to release the reservation.
    mutating func finish(_ token: Token) -> WMAISessionLifecycle.Finish { lifecycle.finish(token) }
}
