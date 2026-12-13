import Foundation

var total = 0, failures = 0
func check(_ name: String, _ condition: Bool) {
    total += 1
    if !condition { failures += 1 }
    print("\(condition ? "PASS" : "FAIL"): \(name)")
}
let plan = try WMAISessionConfiguration(contextCeiling: 128, outputReserve: 16, threads: 2)!
    .plan(weightsBytes: 100, kvBytesPerToken: 2, fixedBytes: 10,
          availableBytes: 2_000, trainedContext: 256, promptTokens: 100)
let normal = WMAIResourceSnapshot(scene: .active, pressure: .normal,
                                  totalWorkerCeilingBytes: plan.memory.estimatedBytes)
let unknown = WMAIResourceSnapshot(scene: .active, pressure: .unknown,
                                   totalWorkerCeilingBytes: plan.memory.estimatedBytes)
var gate = WMAIAdmissionFreshness()
var otherGate = WMAIAdmissionFreshness()
let old = gate.requestCheck()!
let current = gate.requestCheck()!
let foreign = otherGate.requestCheck()!
check("foreign resource evidence cannot be used by this owner",
      gate.start(plan, using: foreign, snapshot: normal) == .failure(.staleCheck))
check("a late normal sample cannot replace the newer requested sample",
      old != current && gate.start(plan, using: old, snapshot: normal) == .failure(.staleCheck))
check("late invalidation cannot discard a current check", !gate.invalidate(old))
check("uncertain resource evidence fails closed",
      gate.start(plan, using: current, snapshot: unknown) == .failure(.resources(.resources(.pressureNotNormal)))
      && gate.state == .idle && gate.reservedBytes == 0)
check("a failed sample is still consumed",
      gate.start(plan, using: current, snapshot: normal) == .failure(.staleCheck))
let invalidated = gate.requestCheck()!
check("observer loss explicitly invalidates only its pending check",
      gate.invalidate(invalidated) && !gate.invalidate(invalidated)
      && gate.start(plan, using: invalidated, snapshot: normal) == .failure(.staleCheck))
let admitted = gate.requestCheck()!
let lease = try gate.start(plan, using: admitted, snapshot: normal).get()
check("admission uses a fresh sample once and bars additional checks during work",
      gate.state == .running(lease) && gate.requestCheck() == nil
      && gate.start(plan, using: admitted, snapshot: normal) == .failure(.staleCheck))
check("active pressure changes still drain the correct worker",
      gate.reassess(lease, snapshot: unknown) == .draining(.pressureNotNormal)
      && gate.requestCheck() == nil && gate.reservedBytes == plan.memory.estimatedBytes)
if case .needsRelease(let ticket) = gate.acknowledgeStopped(lease) {
    check("worker stopped but all three resource groups still own their reservation",
          gate.requestCheck() == nil && gate.reservedBytes == plan.memory.estimatedBytes)
    check("partial teardown cannot authorize another check",
          gate.confirm(.released, resource: .execution, for: ticket) == .waiting
          && gate.confirm(.neverAcquired, resource: .workingBuffers, for: ticket) == .waiting
          && gate.requestCheck() == nil)
    check("matching teardown permits a new check without accepting a cancelled result",
          gate.confirm(.released, resource: .weightsAndMappings, for: ticket) == .complete(.cancelled)
          && gate.reservedBytes == 0 && gate.state == .idle)
} else { check("matching worker stop yields a cleanup ticket", false) }
check("the next lease requires a new sample after full release",
      gate.start(plan, using: admitted, snapshot: normal) == .failure(.staleCheck))
let refreshed = gate.requestCheck()!
let next = try gate.start(plan, using: refreshed, snapshot: normal).get()
check("fresh evidence can start the next lease without reviving the old one",
      next != lease && gate.acknowledgeStopped(lease) == .stale
      && gate.state == .running(next))
// Exercise every receipt order and deliberately interleave all three stale
// identifiers (resource sample, worker token and cleanup receipt) with a new
// lease. The real entry points are used; no mock model or worker is started.
let receipts: [WMAIResourceReclamation.Resource] = [.execution, .weightsAndMappings, .workingBuffers]
for first in receipts {
    for second in receipts where second != first {
        let order = [first, second, receipts.first(where: { $0 != first && $0 != second })!]
        var lifecycle = WMAIAdmissionFreshness()
        let oldCheck = lifecycle.requestCheck()!
        let firstLease = try lifecycle.start(plan, using: oldCheck, snapshot: normal).get()
        guard case .needsRelease(let oldCleanup) = lifecycle.acknowledgeStopped(firstLease) else {
            check("matching stop yields a ticket for each release order", false)
            continue
        }
        let partialFirst = lifecycle.confirm(.released, resource: order[0], for: oldCleanup)
        let partialSecond = lifecycle.confirm(.released, resource: order[1], for: oldCleanup)
        let pressure = lifecycle.reassess(firstLease, snapshot: unknown)
        let finished = lifecycle.confirm(.released, resource: order[2], for: oldCleanup)
        let newCheck = lifecycle.requestCheck()!
        let secondLease = try lifecycle.start(plan, using: newCheck, snapshot: normal).get()
        let staleCheck = lifecycle.start(plan, using: oldCheck, snapshot: normal)
        let stalePressure = lifecycle.reassess(firstLease, snapshot: unknown)
        let staleReceipt = lifecycle.confirm(.released, resource: order[2], for: oldCleanup)
        check("release order \(first), \(second) preserves teardown and does not affect new lease",
              partialFirst == .waiting && partialSecond == .waiting
              && pressure == .draining(.pressureNotNormal) && finished == .complete(.cancelled)
              && staleCheck == .failure(.staleCheck) && stalePressure == .notActive && staleReceipt == .stale
              && lifecycle.state == .running(secondLease) && lifecycle.reservedBytes == plan.memory.estimatedBytes)
    }
}
print("App AI admission freshness: \(total - failures)/\(total) passed; \(failures) failed")
if failures > 0 { exit(1) }
