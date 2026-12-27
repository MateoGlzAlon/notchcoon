import CoreWLAN
import Foundation
import IOKit
import SystemConfiguration

/// What a metric tells when it is clicked.
nonisolated struct MetricDetails: Equatable {
    struct Fact: Equatable { let name, value: String }
    var facts: [Fact] = []
    /// The apps that use the most of it.
    var apps: [Fact] = []

    /// Not on the main thread: it waits for `ps` and for the disk.
    @concurrent static func load(_ kind: Metrics.Kind) async -> MetricDetails {
        // What this Mac does not tell is left out.
        func facts(_ pairs: KeyValuePairs<String, String?>) -> [Fact] { pairs.compactMap { name, value in value.map { Fact(name: name, value: $0) } } }
        switch kind {
        case .cpu:
            var load = [0.0, 0, 0]
            let hasLoad = getloadavg(&load, 3) == 3
            let cores = ProcessInfo.processInfo.activeProcessorCount
            return MetricDetails(facts: facts([
                "Chip": sysctlText("machdep.cpu.brand_string"),
                "Cores": "\(cores)",
                "Load, 1 and 15 min": hasLoad ? "\(load[0].formatted(.number.precision(.fractionLength(1)))) · \(load[2].formatted(.number.precision(.fractionLength(1))))" : nil,
                "Heat": heat(ProcessInfo.processInfo.thermalState),
                "On for": time(seconds: Double(clock_gettime_nsec_np(CLOCK_MONOTONIC_RAW)) / 1e9),
            ]), apps: top(ps(["-Aceo", "pcpu=,comm="])).map {
                // `ps` counts each core as 100 %.
                Fact(name: $0.name, value: "\(($0.value / Double(cores)).formatted(.number.precision(.fractionLength(1)))) %")
            })
        case .gpu:
            let values = properties("IOAccelerator"), statistics = values?["PerformanceStatistics"] as? [String: Any]
            return MetricDetails(facts: facts([
                "Chip": values?["model"] as? String,
                "Cores": (values?["gpu-core-count"] as? Int).map { "\($0)" },
                "Drawing pixels": (statistics?["Renderer Utilization %"] as? Int).map { "\($0) %" },
                "Preparing shapes": (statistics?["Tiler Utilization %"] as? Int).map { "\($0) %" },
                "Memory in use": (statistics?["In use system memory"] as? Int64).map { bytes($0, .memory) },
            ]))
        case .memory:
            let info = System.vmStatistics(), page = Int64(getpagesize())
            var swap = xsw_usage(), length = MemoryLayout<xsw_usage>.size
            let hasSwap = sysctlbyname("vm.swapusage", &swap, &length, nil, 0) == 0
            return MetricDetails(facts: facts([
                "Apps": info.map { bytes(System.appPages($0) * page, .memory) },
                "Wired": info.map { bytes(Int64($0.wire_count) * page, .memory) },
                "Compressed": info.map { bytes(Int64($0.compressor_page_count) * page, .memory) },
                "Cached files": info.map { bytes((Int64($0.external_page_count) + Int64($0.purgeable_count)) * page, .memory) },
                "Swap": hasSwap ? bytes(Int64(swap.xsu_used), .memory) : nil,
            ]), apps: top(ps(["-Aceo", "rss=,comm="])).map { Fact(name: $0.name, value: bytes(Int64($0.value * 1024), .memory)) })
        case .disk:
            let keys: Set<URLResourceKey> = [.volumeNameKey, .volumeLocalizedFormatDescriptionKey, .volumeTotalCapacityKey,
                                             .volumeAvailableCapacityKey, .volumeAvailableCapacityForImportantUsageKey]
            let values = try? URL.homeDirectory.resourceValues(forKeys: keys)
            let total = values?.volumeTotalCapacity.map(Int64.init), now = values?.volumeAvailableCapacity.map(Int64.init)
            let free = values?.volumeAvailableCapacityForImportantUsage
            return MetricDetails(facts: facts([
                "Name": values?.volumeName,
                "Format": values?.volumeLocalizedFormatDescription,
                "Used": total.flatMap { total in free.map { bytes(total - $0, .file) } },
                "Free": free.map { bytes($0, .file) },
                "macOS can clear": free.flatMap { free in now.map { bytes(max(0, free - $0), .file) } },
                "Total": total.map { bytes($0, .file) },
            ]))
        case .network:
            let addresses = addresses()
            guard !addresses.isEmpty else { return MetricDetails(facts: [Fact(name: "Connection", value: "None")]) }
            // Both are 0 without Wi-Fi.
            let wifi = CWWiFiClient.shared().interface(), rate = wifi?.transmitRate() ?? 0, signal = wifi?.rssiValue() ?? 0
            return MetricDetails(facts: addresses.prefix(2) + facts([
                "Router": (global("IPv4")?["Router"] as? String),
                "DNS": (global("DNS")?["ServerAddresses"] as? [String])?.first,
                "Wi-Fi speed": rate > 0 ? "\(Int(rate)) Mbps" : nil,
                "Wi-Fi signal": signal < 0 ? "\(signal) dBm" : nil,
            ]))
        case .battery:
            let values = properties("AppleSmartBattery")
            let minutes = values?["TimeRemaining"] as? Int
            let isCharging = values?["IsCharging"] as? Bool ?? false
            let isPluggedIn = values?["ExternalConnected"] as? Bool ?? false
            // Negative while it empties.
            let watts = (values?["Amperage"] as? NSNumber).flatMap { amperes in
                (values?["Voltage"] as? NSNumber).map { abs(Double(amperes.int64Value) * $0.doubleValue) / 1e6 }
            }
            return MetricDetails(facts: facts([
                // 65535 while macOS works it out.
                (isCharging ? "Full in" : "Time left"): isPluggedIn && !isCharging ? nil : minutes.map { $0 > 0 && $0 < 65535 ? time(seconds: Double($0 * 60)) : "Calculating…" },
                (isCharging ? "Charging with" : "Using"): isPluggedIn && !isCharging ? nil : watts.map { "\($0.formatted(.number.precision(.fractionLength(1)))) W" },
                "Health": health(of: values),
                "Charge cycles": (values?["CycleCount"] as? Int).map { "\($0)" },
                "Adapter": isPluggedIn ? ((values?["AdapterDetails"] as? [String: Any])?["Watts"] as? Int).map { "\($0) W" } : nil,
            ]))
        }
    }

    /// What it can hold now, of what it held when new. Not `MaxCapacity`, which is always 100 on Apple silicon.
    static func health(of battery: [String: Any]?) -> String? {
        let data = battery?["BatteryData"] as? [String: Any]
        // Some Macs keep them one level up.
        func capacity(_ key: String) -> Int? { (data?[key] ?? battery?[key]) as? Int }
        guard let now = capacity("NominalChargeCapacity"), let new = capacity("DesignCapacity"), new > 0 else { return nil }
        return "\(min(100, Int((Double(now) / Double(new) * 100).rounded()))) %"
    }

    /// Adds up the processes with the same name. Each line is a number and a name.
    static func top(_ text: String, count: Int = 5) -> [(name: String, value: Double)] {
        var totals: [String: Double] = [:]
        for line in text.split(separator: "\n") {
            let parts = line.split(separator: " ", maxSplits: 1, omittingEmptySubsequences: true)
            guard parts.count == 2, let value = Double(parts[0]) else { continue }
            totals[parts[1].trimmingCharacters(in: .whitespaces), default: 0] += value
        }
        return totals.filter { $0.value > 0 }.sorted { ($1.value, $0.key) < ($0.value, $1.key) }.prefix(count).map { ($0.key, $0.value) }
    }

    /// `ps` can see the processes of the system too, which an app cannot.
    private static func ps(_ arguments: [String]) -> String {
        let process = Process(), output = Pipe()
        process.executableURL = URL(filePath: "/bin/ps")
        process.arguments = arguments
        // Decimals with a point.
        process.environment = ["LC_ALL": "C"]
        process.standardOutput = output
        process.standardError = FileHandle.nullDevice
        guard (try? process.run()) != nil else { return "" }
        let data = (try? output.fileHandleForReading.readToEnd()) ?? Data()
        process.waitUntilExit()
        return String(decoding: data, as: UTF8.self)
    }

    /// The address of each connection in use, by its name in System Settings.
    private static func addresses() -> [Fact] {
        var names: [String: String] = [:]
        for interface in SCNetworkInterfaceCopyAll() as? [SCNetworkInterface] ?? [] {
            guard let id = SCNetworkInterfaceGetBSDName(interface) else { continue }
            names[id as String] = SCNetworkInterfaceGetLocalizedDisplayName(interface) as String?
        }
        var first: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&first) == 0 else { return [] }
        defer { freeifaddrs(first) }
        return sequence(first: first, next: { $0?.pointee.ifa_next }).compactMap { item in
            guard let interface = item?.pointee, let address = interface.ifa_addr, address.pointee.sa_family == UInt8(AF_INET) else { return nil }
            let id = String(cString: interface.ifa_name)
            guard id.hasPrefix("en") else { return nil }
            var text = [CChar](repeating: 0, count: Int(NI_MAXHOST))
            guard getnameinfo(address, socklen_t(address.pointee.sa_len), &text, socklen_t(text.count), nil, 0, NI_NUMERICHOST) == 0 else { return nil }
            return Fact(name: "\(names[id] ?? id) address", value: String(decoding: text.prefix { $0 != 0 }.map(UInt8.init), as: UTF8.self))
        }
    }

    /// Of the connection that macOS is using.
    private static func global(_ name: String) -> [String: Any]? {
        SCDynamicStoreCopyValue(nil, "State:/Network/Global/\(name)" as CFString) as? [String: Any]
    }

    private static func properties(_ service: String) -> [String: Any]? {
        let service = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching(service))
        guard service != 0 else { return nil }
        defer { IOObjectRelease(service) }
        var values: Unmanaged<CFMutableDictionary>?
        guard IORegistryEntryCreateCFProperties(service, &values, kCFAllocatorDefault, 0) == KERN_SUCCESS else { return nil }
        return values?.takeRetainedValue() as? [String: Any]
    }

    private static func sysctlText(_ name: String) -> String? {
        var length = 0
        guard sysctlbyname(name, nil, &length, nil, 0) == 0, length > 0 else { return nil }
        var text = [UInt8](repeating: 0, count: length)
        guard sysctlbyname(name, &text, &length, nil, 0) == 0 else { return nil }
        return String(decoding: text.prefix { $0 != 0 }, as: UTF8.self)
    }

    private static func heat(_ state: ProcessInfo.ThermalState) -> String {
        switch state {
        case .nominal: "Normal"
        case .fair: "Warm"
        case .serious: "Hot"
        case .critical: "Too hot"
        @unknown default: "Unknown"
        }
    }

    private static func time(seconds: Double) -> String {
        Duration.seconds(seconds).formatted(.units(allowed: [.days, .hours, .minutes], width: .narrow, maximumUnitCount: 2))
    }

    static func bytes(_ count: Int64, _ style: ByteCountFormatStyle.Style) -> String {
        count.formatted(.byteCount(style: style, allowedUnits: [.kb, .mb, .gb, .tb], spellsOutZero: false))
    }
}
