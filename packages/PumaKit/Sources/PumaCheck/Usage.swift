#if os(macOS)
import Foundation

/// What this process has used so far, as macOS counts it.
struct Usage: Sendable {
    /// Seconds on a core, user and system.
    let cpu: Double
    /// Times a core woke up for this process: interrupts and leaving the idle state of the package.
    let wakeups: UInt64
    /// Nanojoules, as macOS estimates them; zero where it does not.
    let energy: UInt64
    let billedEnergy: UInt64
    /// Megabytes that count against the process: what Activity Monitor calls Memory.
    let footprint: Double
    let peakFootprint: Double

    static func now() -> Usage {
        var info = rusage_info_v6()
        let status = withUnsafeMutablePointer(to: &info) { pointer in
            pointer.withMemoryRebound(to: rusage_info_t?.self, capacity: 1) { proc_pid_rusage(getpid(), RUSAGE_INFO_V6, $0) }
        }
        var times = rusage()
        getrusage(RUSAGE_SELF, &times)
        let seconds = { (time: timeval) in Double(time.tv_sec) + Double(time.tv_usec) / 1_000_000 }
        guard status == 0 else { return Usage(cpu: seconds(times.ru_utime) + seconds(times.ru_stime), wakeups: 0, energy: 0, billedEnergy: 0, footprint: 0, peakFootprint: 0) }
        return Usage(cpu: seconds(times.ru_utime) + seconds(times.ru_stime), wakeups: info.ri_interrupt_wkups + info.ri_pkg_idle_wkups,
                     energy: info.ri_energy_nj, billedEnergy: info.ri_billed_energy, footprint: megabytes(info.ri_phys_footprint),
                     peakFootprint: megabytes(info.ri_lifetime_max_phys_footprint))
    }

    static func footprint() -> Double { now().footprint }

    private static func megabytes(_ bytes: UInt64) -> Double { Double(bytes) / 1_048_576 }

    /// When macOS started this process.
    static func processStart() -> Date? {
        var info = kinfo_proc(), size = MemoryLayout<kinfo_proc>.stride
        var name: [Int32] = [CTL_KERN, KERN_PROC, KERN_PROC_PID, getpid()]
        guard sysctl(&name, 4, &info, &size, nil, 0) == 0 else { return nil }
        let start = info.kp_proc.p_un.__p_starttime
        return Date(timeIntervalSince1970: Double(start.tv_sec) + Double(start.tv_usec) / 1_000_000)
    }
}

/// What was used over a stretch of time.
struct Spent: Codable {
    let seconds: Double
    let cpuSeconds: Double
    /// Share of one core, in percent.
    let cpuPercent: Double
    let wakeups: UInt64
    let wakeupsPerSecond: Double
    /// Milliwatts, from macOS's own estimate of energy.
    let milliwatts: Double
    let billedMilliwatts: Double
    let footprintMB: Double

    init(from start: Usage, to end: Usage, over seconds: Double) {
        self.seconds = seconds
        cpuSeconds = end.cpu - start.cpu
        cpuPercent = cpuSeconds / seconds * 100
        wakeups = end.wakeups - start.wakeups
        wakeupsPerSecond = Double(wakeups) / seconds
        // Nanojoules per second are nanowatts.
        milliwatts = Double(end.energy - start.energy) / seconds / 1_000_000
        billedMilliwatts = Double(end.billedEnergy - start.billedEnergy) / seconds / 1_000_000
        footprintMB = end.footprint
    }
}
#endif
