import Foundation

var total = 0
var failures = 0
func check(_ title: String, _ condition: Bool) {
    total += 1
    if !condition { failures += 1 }
    print("\(condition ? "PASS" : "FAIL"): \(title)")
}

let configuration = WMAISessionConfiguration(contextCeiling: 128, outputReserve: 16, threads: 2)!
let plan = try configuration.plan(weightsBytes: 100, kvBytesPerToken: 2, fixedBytes: 10,
                                  availableBytes: 2_000, trainedContext: 256, promptTokens: 100)
let required = plan.memory.estimatedBytes
func snapshot(_ bytes: Int? = required, scene: WMAIResourceSnapshot.Scene = .active,
              pressure: WMAIResourceSnapshot.Pressure = .normal) -> WMAIResourceSnapshot {
    .init(scene: scene, pressure: pressure, totalWorkerCeilingBytes: bytes)
}

var subject = WMAIResourceAdmission()
check("refuses unknown and inactive foreground state",
      subject.start(plan, snapshot: snapshot(scene: .unknown)) == .failure(.resources(.sceneNotActive))
      && subject.start(plan, snapshot: snapshot(scene: .inactive)) == .failure(.resources(.sceneNotActive)))
check("unknown or elevated pressure fails closed",
      subject.start(plan, snapshot: snapshot(pressure: .unknown)) == .failure(.resources(.pressureNotNormal))
      && subject.start(plan, snapshot: snapshot(pressure: .elevated)) == .failure(.resources(.pressureNotNormal)))
check("unknown and nonpositive ceilings fail closed",
      subject.start(plan, snapshot: snapshot(nil)) == .failure(.resources(.budgetUnavailable))
      && subject.start(plan, snapshot: snapshot(0)) == .failure(.resources(.budgetUnavailable))
      && subject.start(plan, snapshot: snapshot(Int.min)) == .failure(.resources(.budgetUnavailable)))
check("one byte below full plan refused without reservation",
      subject.start(plan, snapshot: snapshot(required - 1)) == .failure(.resources(.planDoesNotFit))
      && subject.state == .idle && subject.reservedBytes == 0)
let first = try subject.start(plan, snapshot: snapshot()).get()
check("exact total worker ceiling admits and reserves the entire plan",
      subject.state == .active(first) && subject.reservedBytes == required
      && subject.start(plan, snapshot: snapshot()) == .failure(.occupied))
check("matching current safe observation keeps the lease",
      subject.reassess(first, snapshot: snapshot(Int.max)) == .admitted && subject.state == .active(first))
check("a changed ceiling below the reservation drains immediately",
      subject.reassess(first, snapshot: snapshot(required - 1)) == .draining(.planDoesNotFit)
      && subject.state == .draining(first) && subject.reservedBytes == required)
check("drain does not admit late chunks or resume on a safer budget",
      !subject.admitChunk(for: first, bytes: 1, tokens: 1, elapsedMs: 1)
      && subject.reassess(first, snapshot: snapshot()) == .notActive
      && subject.start(plan, snapshot: snapshot()) == .failure(.occupied))
check("only matching acknowledgement clears drained ownership",
      subject.finish(first) == .cancelled && subject.state == .idle && subject.reservedBytes == 0)

let second = try subject.start(plan, snapshot: snapshot()).get()
check("a stale elevated-pressure report and finish cannot affect a newer lease",
      subject.reassess(first, snapshot: snapshot(pressure: .elevated)) == .notActive
      && subject.finish(first) == .stale && !subject.cancel(first)
      && subject.state == .active(second) && subject.reservedBytes == required)
check("losing active scene refuses further output without early release",
      subject.reassess(second, snapshot: snapshot(scene: .inactive)) == .draining(.sceneNotActive)
      && subject.reservedBytes == required && subject.finish(second) == .cancelled)

let third = try subject.start(plan, snapshot: snapshot()).get()
check("unknown budget during a session drains rather than guessing",
      subject.reassess(third, snapshot: snapshot(nil)) == .draining(.budgetUnavailable)
      && subject.finish(third) == .cancelled)
let fourth = try subject.start(plan, snapshot: snapshot()).get()
check("matching elevated pressure drains and matching acknowledgement clears",
      subject.reassess(fourth, snapshot: snapshot(pressure: .elevated)) == .draining(.pressureNotNormal)
      && subject.finish(fourth) == .cancelled)
let limits = WMAIExecutionLimits(maxElapsedMs: 2, maxBytes: 1, maxChunks: 1)!
let fifth = try subject.start(plan, snapshot: snapshot(), limits: limits).get()
check("old execution countdown still enforces elapsed limit and drain",
      subject.admitChunk(for: fifth, bytes: 1, tokens: 1, elapsedMs: 1)
      && !subject.checkDeadline(for: fifth, elapsedMs: 2)
      && subject.finish(fifth) == .cancelled)
let sixth = try subject.start(plan, snapshot: snapshot()).get()
check("ordinary match completes and releases, explicit cancel still supported",
      subject.finish(sixth) == .accepted && subject.reservedBytes == 0)
let seventh = try subject.start(plan, snapshot: snapshot()).get()
check("explicit cancellation does not free the live reservation",
      subject.cancel(seventh) && subject.reservedBytes == required
      && subject.finish(seventh) == .cancelled && subject.reservedBytes == 0)
print("App AI resource admission: \(total - failures)/\(total) passed; \(failures) failed")
if failures > 0 { exit(1) }
