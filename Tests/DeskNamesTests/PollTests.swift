import Foundation
import Testing
@testable import DeskNames

// Runs scheduled work immediately and records the delays, so no real waiting happens.
private final class ImmediateScheduler {
    var delays: [TimeInterval] = []
    lazy var schedule: Poll.Scheduler = { [unowned self] delay, work in
        self.delays.append(delay)
        work()
    }
}

@Suite struct PollTests {
    @Test func stopsAsSoonAsTheStepFinishes() {
        let scheduler = ImmediateScheduler()
        var calls = 0
        var timedOut = false
        Poll.repeatEvery(0.1, attempts: 10, scheduler: scheduler.schedule,
                         step: { calls += 1; return calls == 3 }, timedOut: { timedOut = true })
        #expect(calls == 3)
        #expect(!timedOut)
        #expect(scheduler.delays == [0.1, 0.1, 0.1])
    }
    @Test func timesOutAfterTheLastAttempt() {
        let scheduler = ImmediateScheduler()
        var calls = 0
        var timeouts = 0
        Poll.repeatEvery(attempts: 4, scheduler: scheduler.schedule,
                         step: { calls += 1; return false }, timedOut: { timeouts += 1 })
        #expect(calls == 4)
        #expect(timeouts == 1)
    }
    @Test func waitsForTheInitialDelayFirst() {
        let scheduler = ImmediateScheduler()
        Poll.repeatEvery(0.12, after: 0.45, attempts: 1, scheduler: scheduler.schedule,
                         step: { true }, timedOut: {})
        #expect(scheduler.delays == [0.45, 0.12])
    }
}
