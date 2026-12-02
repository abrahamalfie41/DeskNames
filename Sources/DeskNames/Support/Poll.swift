import Foundation

// macOS doesn't tell us when a desktop switch or Mission Control change has finished,
// so several flows check repeatedly until something becomes true or they give up.
// This is the one shared implementation of that "check, wait, check again" loop.
enum Poll {
    typealias Scheduler = (TimeInterval, @escaping () -> Void) -> Void

    static let mainQueue: Scheduler = { delay, work in
        DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: work)
    }

    /// Calls `step` up to `attempts` times, `interval` seconds apart, after an optional
    /// `initialDelay`. `step` returns `true` once it has finished (successfully or not),
    /// which stops polling. If it never does, `timedOut` is called once.
    static func repeatEvery(_ interval: TimeInterval = 0.12,
                            after initialDelay: TimeInterval = 0,
                            attempts: Int,
                            scheduler: @escaping Scheduler = mainQueue,
                            step: @escaping () -> Bool,
                            timedOut: @escaping () -> Void) {
        func tick(_ remaining: Int) {
            scheduler(interval) {
                if step() { return }
                if remaining > 1 { tick(remaining - 1) } else { timedOut() }
            }
        }
        guard attempts > 0 else { timedOut(); return }
        if initialDelay > 0 {
            scheduler(initialDelay) { tick(attempts) }
        } else {
            tick(attempts)
        }
    }
}
