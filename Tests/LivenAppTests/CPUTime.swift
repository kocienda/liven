import Darwin

/// The processor time this test process spends on `body`, in seconds: the one clock a test may bound a cost by.
///
/// `./check-tests` runs a test process per performance core and a CI lane may run beside other work, so a test's wall
/// time grows with whatever else the Mac is doing; a wall-clock bound fails on a busy machine with nothing wrong. The
/// process's processor time counts only the work done, on every thread of it, and not the time spent waiting for a core.
/// `TimingRuleTests` refuses a wall-clock bound in any test. Copied into each test target, which share no code.
func cpuSeconds<T>(_ body: () throws -> T) rethrows -> (value: T, seconds: Double) {
    func now() -> Double {
        var spec = timespec()
        clock_gettime(CLOCK_PROCESS_CPUTIME_ID, &spec)
        return Double(spec.tv_sec) + Double(spec.tv_nsec) / 1e9
    }
    let start = now()
    let value = try body()
    return (value, now() - start)
}
