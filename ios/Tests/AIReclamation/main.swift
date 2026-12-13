import Foundation

var total = 0
var failures = 0
func check(_ label: String, _ condition: Bool) {
    total += 1
    if !condition { failures += 1 }
    print("\(condition ? "PASS" : "FAIL"): \(label)")
}

let configuration = WMAISessionConfiguration(contextCeiling: 128, outputReserve: 16, threads: 2)!
let plan = try configuration.plan(weightsBytes: 100, kvBytesPerToken: 2, fixedBytes: 10,
                                  availableBytes: 2_000, trainedContext: 256, promptTokens: 100)
let bytes = plan.memory.estimatedBytes

func snapshot(_ pressure: WMAIResourceSnapshot.Pressure = .normal) -> WMAIResourceSnapshot {
    .init(scene: .active, pressure: pressure, totalWorkerCeilingBytes: bytes)
}
func ticket(_ event: WMAIResourceReclamation.Acknowledgement) -> WMAIResourceReclamation.CleanupTicket {
    guard case .needsRelease(let value) = event else { fatalError("expected cleanup ticket") }
    return value
}
func result(_ candidate: inout WMAIResourceReclamation, for id: WMAIResourceReclamation.CleanupTicket)
    -> WMAIResourceReclamation.ReleaseResult {
    for resource in WMAIResourceReclamation.Resource.allCases.dropLast() {
        _ = candidate.confirm(.released, resource: resource, for: id)
    }
    return candidate.confirm(.neverAcquired, resource: .workingBuffers, for: id)
}

var subject = WMAIResourceReclamation()
check("unknown pressure cannot reserve memory",
      subject.start(plan, snapshot: snapshot(.unknown)) == .failure(.resources(.pressureNotNormal))
      && subject.state == .idle && subject.reservedBytes == 0)
let first = try subject.start(plan, snapshot: snapshot()).get()
check("normal admission reserves full plan and gates worker output",
      subject.state == .running(first) && subject.reservedBytes == bytes
      && subject.admitChunk(for: first, bytes: 1, tokens: 1, elapsedMs: 1))
let id = ticket(subject.acknowledgeStopped(first))
check("matching stop does not release memory and late worker traffic is frozen",
      subject.state == .awaitingRelease(id) && subject.reservedBytes == bytes
      && !subject.admitChunk(for: first, bytes: 1, tokens: 1, elapsedMs: 1)
      && !subject.checkDeadline(for: first, elapsedMs: 1))
check("no next lease and no second cleanup ticket after duplicate acknowledgement",
      subject.start(plan, snapshot: snapshot()) == .failure(.occupied)
      && subject.acknowledgeStopped(first) == .duplicate)
check("uncertainty allocates no credit",
      subject.confirm(.unconfirmed, resource: .execution, for: id) == .unconfirmed
      && subject.reservedBytes == bytes)
check("confirmed partial release retains the full reservation",
      subject.confirm(.released, resource: .execution, for: id) == .waiting
      && subject.reservedBytes == bytes)
check("duplicate positive receipt cannot pay for another group",
      subject.confirm(.neverAcquired, resource: .execution, for: id) == .duplicate
      && subject.confirm(.released, resource: .workingBuffers, for: id) == .waiting
      && subject.start(plan, snapshot: snapshot()) == .failure(.occupied))
check("each group can report never acquired and order of receipts is irrelevant",
      subject.confirm(.neverAcquired, resource: .weightsAndMappings, for: id) == .complete(.accepted)
      && subject.state == .idle && subject.reservedBytes == 0)
check("expired ticket and stop acknowledgement are discarded",
      subject.confirm(.released, resource: .execution, for: id) == .stale
      && subject.acknowledgeStopped(first) == .stale)

let second = try subject.start(plan, snapshot: snapshot()).get()
check("late messages cannot drain or release a newer lease",
      subject.acknowledgeStopped(first) == .stale
      && subject.confirm(.released, resource: .weightsAndMappings, for: id) == .stale
      && subject.reassess(first, snapshot: snapshot(.elevated)) == .notActive
      && subject.state == .running(second) && subject.reservedBytes == bytes)
check("unsafe pressure cancels but cannot deallocate an active worker",
      subject.reassess(second, snapshot: snapshot(.elevated)) == .draining(.pressureNotNormal)
      && subject.state == .draining(second) && subject.reservedBytes == bytes)
let secondID = ticket(subject.acknowledgeStopped(second))
check("old cleanup ticket cannot contribute during newer cleanup",
      subject.confirm(.released, resource: .execution, for: id) == .stale
      && subject.confirm(.released, resource: .workingBuffers, for: secondID) == .waiting
      && subject.confirm(.released, resource: .weightsAndMappings, for: secondID) == .waiting)
check("drained result is not accepted after successful teardown",
      subject.confirm(.released, resource: .execution, for: secondID) == .complete(.cancelled)
      && subject.state == .idle)

let third = try subject.start(plan, snapshot: snapshot()).get()
let thirdID = ticket(subject.acknowledgeStopped(third))
check("pressure uncertainty while cleaning up still prevents accepting completion",
      subject.reassess(third, snapshot: snapshot(.unknown)) == .draining(.pressureNotNormal)
      && subject.state == .awaitingRelease(thirdID) && subject.reservedBytes == bytes
      && result(&subject, for: thirdID) == .complete(.cancelled))

let fourth = try subject.start(plan, snapshot: snapshot(),
                              limits: WMAIExecutionLimits(maxElapsedMs: 1, maxBytes: 1, maxChunks: 1)!).get()
check("deadline violation still enters drain and rejects chunks",
      !subject.checkDeadline(for: fourth, elapsedMs: 1) && subject.state == .draining(fourth)
      && !subject.admitChunk(for: fourth, bytes: 1, tokens: 1, elapsedMs: 1))
let fourthID = ticket(subject.acknowledgeStopped(fourth))
check("deadline cleanup still needs every group",
      subject.confirm(.neverAcquired, resource: .execution, for: fourthID) == .waiting
      && subject.confirm(.neverAcquired, resource: .weightsAndMappings, for: fourthID) == .waiting
      && subject.confirm(.unconfirmed, resource: .workingBuffers, for: fourthID) == .unconfirmed
      && subject.reservedBytes == bytes && subject.start(plan, snapshot: snapshot()) == .failure(.occupied))
check("non-acquisition of all three groups closes a cancelled lease",
      subject.confirm(.neverAcquired, resource: .workingBuffers, for: fourthID) == .complete(.cancelled)
      && subject.reservedBytes == 0)
print("App AI resource reclamation: \(total - failures)/\(total) passed; \(failures) failed")
if failures > 0 { exit(1) }
