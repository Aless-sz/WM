import Foundation

var total = 0
var failures = 0
func check(_ title: String, _ condition: Bool) {
    total += 1
    if !condition { failures += 1 }
    print("\(condition ? "PASS" : "FAIL"): \(title)")
}
let config = WMAISessionConfiguration(contextCeiling: 128, outputReserve: 16, threads: 2)!
func plan(prompt: Int = 100, trained: Int = 256, budget: Int = 2_000) -> WMAISessionConfiguration.Plan? {
    try? config.plan(weightsBytes: 100, kvBytesPerToken: 2, fixedBytes: 10,
                     availableBytes: budget, trainedContext: trained, promptTokens: prompt)
}
check("session settings reject invalid ranges", WMAISessionConfiguration(contextCeiling: 127, outputReserve: 16, threads: 2) == nil
      && WMAISessionConfiguration(contextCeiling: 128, outputReserve: 128, threads: 2) == nil
      && WMAISessionConfiguration(contextCeiling: 128, outputReserve: 16, threads: 5) == nil)
let good = plan()!
check("planning keeps input plus output reserve and respects worker ceilings", good.memory.requiredContextTokens == 116
      && good.memory.estimatedBytes == 342 && good.threads == 2)
check("cannot exceed configured or trained context and budget", plan(prompt: 113) == nil
      && plan(trained: 115) == nil && plan(budget: 341) == nil)
check("unknown trained context is not guessed", plan(trained: 0) == nil)

var lifecycle = WMAISessionLifecycle()
let token = lifecycle.start(good)!
var other = WMAISessionLifecycle()
let unrelated = other.start(good)!
check("only active matching token can deliver result", lifecycle.acceptsResult(for: token) && !lifecycle.acceptsResult(for: unrelated))
check("cannot overlap two sessions", lifecycle.start(good) == nil)
check("unrelated cancellation does not disturb active session", !lifecycle.cancel(unrelated) && lifecycle.acceptsResult(for: token))
check("cancellation drains and rejects results immediately", lifecycle.cancel(token) && lifecycle.state == .draining(token)
      && !lifecycle.acceptsResult(for: token) && !lifecycle.cancel(token))
check("new start waits for matching acknowledgement even when stale completion arrives",
      lifecycle.finish(unrelated) == .stale && lifecycle.start(good) == nil)
check("matching completion after cancellation is discarded", lifecycle.finish(token) == .cancelled && lifecycle.state == .idle)
let next = lifecycle.start(good)!
check("old session cannot deliver, cancel or complete a new generation", next != token && lifecycle.finish(token) == .stale
      && !lifecycle.acceptsResult(for: token) && !lifecycle.cancel(token) && lifecycle.acceptsResult(for: next))
check("matching ordinary completion is accepted once", lifecycle.finish(next) == .accepted
      && lifecycle.finish(next) == .stale && lifecycle.state == .idle)

print("App AI session policy: \(total - failures)/\(total) passed; \(failures) failed")
if failures > 0 { exit(1) }
