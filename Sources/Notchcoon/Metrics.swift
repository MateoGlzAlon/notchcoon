import Foundation
import IOKit
import IOKit.ps
import Observation

/// How busy the Mac is. It only measures while its card is open.
@Observable
final class Metrics {
    /// From 0 to 1. Nil until measured, or when this Mac does not tell.
    private(set) var cpu: Double?
    private(set) var gpu: Double?
    private(set) var memory: Amount?
    private(set) var disk: Amount?
    /// Bytes per second.
    private(set) var network: Traffic?
    private(set) var battery: Battery?
    /// One each second, the newest last.
    private(set) var history: [Sample] = []
    nonisolated static let historyLength = 60
    /// The one shown on its own, with its details.
    var selected: Kind? { didSet { details = MetricDetails() } }
    private(set) var details = MetricDetails()

    nonisolated enum Kind { case cpu, gpu, memory, disk, network, battery }
    nonisolated struct Amount: Equatable {
        let used, total: Int64
        var fraction: Double { total > 0 ? Double(used) / Double(total) : 0 }
    }
    nonisolated struct Traffic: Equatable { var down, up: Double }
    nonisolated struct Sample { let cpu, gpu, memory: Double?, network: Traffic? }
    nonisolated struct Battery: Equatable { let level: Double, isCharging: Bool, isPluggedIn: Bool }

    /// Until its task is cancelled.
    func watch() async {
        // The last ones are from the previous time it was open.
        (cpu, network, selected, history) = (nil, nil, nil, [])
        var ticks = System.cpuTicks(), counters = System.networkCounters(), time = ContinuousClock.now
        (gpu, memory, battery) = (System.gpu(), System.memory(), System.battery())
        disk = await System.disk()
        // CPU and network are differences: the first one comes soon.
        var wait = Duration.milliseconds(500)
        while true {
            do { try await Task.sleep(for: wait) } catch { return }
            wait = .seconds(1)
            let newTicks = System.cpuTicks(), newCounters = System.networkCounters(), now = ContinuousClock.now
            cpu = Self.usage(from: ticks, to: newTicks)
            network = Self.traffic(from: counters, to: newCounters, seconds: (now - time) / .seconds(1))
            (ticks, counters, time) = (newTicks, newCounters, now)
            (gpu, memory, battery) = (System.gpu(), System.memory(), System.battery())
            history = (history + [Sample(cpu: cpu, gpu: gpu, memory: memory?.fraction, network: network)]).suffix(Self.historyLength)
        }
    }

    /// Until its task is cancelled.
    func watchDetails(of kind: Kind) async {
        while !Task.isCancelled {
            let new = await MetricDetails.load(kind)
            guard !Task.isCancelled else { return }
            details = new
            try? await Task.sleep(for: .seconds(2))
        }
    }

    /// The counters start again from 0 when they are full, so they are subtracted with `&-`.
    nonisolated static func usage(from old: System.Ticks?, to new: System.Ticks?) -> Double? {
        guard let old, let new else { return nil }
        let busy = Double(new.busy &- old.busy), idle = Double(new.idle &- old.idle)
        return busy + idle > 0 ? busy / (busy + idle) : nil
    }

    /// Only the connections that were there both times.
    nonisolated static func traffic(from old: [String: System.Counters], to new: [String: System.Counters], seconds: Double) -> Traffic? {
        guard seconds > 0 else { return nil }
        var traffic = Traffic(down: 0, up: 0)
        for (name, counters) in new {
            guard let before = old[name] else { continue }
            traffic.down += Double(counters.down &- before.down) / seconds
            traffic.up += Double(counters.up &- before.up) / seconds
        }
        return traffic
    }
}

/// What macOS measures.
nonisolated enum System {
    struct Ticks { let busy, idle: UInt32 }
    struct Counters { let down, up: UInt32 }

    // Asked once: each call takes one more reference.
    private static let host = mach_host_self()

    static func cpuTicks() -> Ticks? {
        var info = host_cpu_load_info()
        var count = mach_msg_type_number_t(MemoryLayout.size(ofValue: info) / MemoryLayout<integer_t>.size)
        let result = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { host_statistics(host, HOST_CPU_LOAD_INFO, $0, &count) }
        }
        guard result == KERN_SUCCESS else { return nil }
        // User, system, idle and nice.
        let ticks = info.cpu_ticks
        return Ticks(busy: ticks.0 &+ ticks.1 &+ ticks.3, idle: ticks.2)
    }

    static func vmStatistics() -> vm_statistics64? {
        var info = vm_statistics64()
        var count = mach_msg_type_number_t(MemoryLayout.size(ofValue: info) / MemoryLayout<integer_t>.size)
        let result = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { host_statistics64(host, HOST_VM_INFO64, $0, &count) }
        }
        return result == KERN_SUCCESS ? info : nil
    }

    static func appPages(_ info: vm_statistics64) -> Int64 { max(0, Int64(info.internal_page_count) - Int64(info.purgeable_count)) }

    /// Counted like Activity Monitor: apps, wired and compressed, without the files macOS keeps at hand.
    static func memory() -> Metrics.Amount? {
        guard let info = vmStatistics() else { return nil }
        let pages = appPages(info) + Int64(info.wire_count) + Int64(info.compressor_page_count)
        return Metrics.Amount(used: pages * Int64(getpagesize()), total: Int64(ProcessInfo.processInfo.physicalMemory))
    }

    static func gpu() -> Double? {
        let service = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("IOAccelerator"))
        guard service != 0 else { return nil }
        defer { IOObjectRelease(service) }
        let property = IORegistryEntryCreateCFProperty(service, "PerformanceStatistics" as CFString, kCFAllocatorDefault, 0)
        let statistics = property?.takeRetainedValue() as? [String: Any]
        return (statistics?["Device Utilization %"] as? Int).map { Double($0) / 100 }
    }

    /// Not on the main thread: macOS may take a while to work out what it could free.
    @concurrent static func disk() async -> Metrics.Amount? {
        let keys: Set<URLResourceKey> = [.volumeTotalCapacityKey, .volumeAvailableCapacityForImportantUsageKey]
        guard let values = try? URL.homeDirectory.resourceValues(forKeys: keys),
              let total = values.volumeTotalCapacity, let free = values.volumeAvailableCapacityForImportantUsage else { return nil }
        return Metrics.Amount(used: Int64(total) - free, total: Int64(total))
    }

    /// Of Wi-Fi and cable. A VPN goes through them, so it would count twice.
    static func networkCounters() -> [String: Counters] {
        var first: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&first) == 0 else { return [:] }
        defer { freeifaddrs(first) }
        var counters: [String: Counters] = [:]
        for interface in sequence(first: first, next: { $0?.pointee.ifa_next }) {
            guard let interface = interface?.pointee, interface.ifa_addr?.pointee.sa_family == UInt8(AF_LINK),
                  let data = interface.ifa_data?.assumingMemoryBound(to: if_data.self).pointee else { continue }
            let name = String(cString: interface.ifa_name)
            if name.hasPrefix("en") { counters[name] = Counters(down: data.ifi_ibytes, up: data.ifi_obytes) }
        }
        return counters
    }

    static func battery() -> Metrics.Battery? {
        guard let info = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let sources = IOPSCopyPowerSourcesList(info)?.takeRetainedValue() as? [CFTypeRef] else { return nil }
        for source in sources {
            guard let values = IOPSGetPowerSourceDescription(info, source)?.takeUnretainedValue() as? [String: Any],
                  values[kIOPSTypeKey] as? String == kIOPSInternalBatteryType,
                  let level = values[kIOPSCurrentCapacityKey] as? Int, let full = values[kIOPSMaxCapacityKey] as? Int, full > 0 else { continue }
            return Metrics.Battery(level: Double(level) / Double(full), isCharging: values[kIOPSIsChargingKey] as? Bool ?? false,
                                   isPluggedIn: values[kIOPSPowerSourceStateKey] as? String == kIOPSACPowerValue)
        }
        return nil
    }
}
