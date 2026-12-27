import Foundation
import Testing
@testable import Notchcoon

struct MetricsTests {
    @Test func subtractsCountersThatStartAgain() {
        #expect(Metrics.usage(from: .init(busy: 100, idle: 100), to: .init(busy: 125, idle: 175)) == 0.25)
        #expect(Metrics.usage(from: .init(busy: .max, idle: 0), to: .init(busy: 0, idle: 1)) == 0.5)
        // No time has passed.
        #expect(Metrics.usage(from: .init(busy: 5, idle: 5), to: .init(busy: 5, idle: 5)) == nil)

        let old = ["en0": System.Counters(down: .max, up: 100)]
        // A cable plugged in meanwhile is not a peak.
        let new = ["en0": System.Counters(down: 199, up: 300), "en5": System.Counters(down: 9_000_000, up: 9_000_000)]
        #expect(Metrics.traffic(from: old, to: new, seconds: 2) == Metrics.Traffic(down: 100, up: 100))
    }

    @Test func readsThisMac() async throws {
        let memory = try #require(System.memory()), disk = try #require(await System.disk())
        #expect(memory.used > 0 && memory.used < memory.total)
        #expect(disk.used > 0 && disk.used < disk.total)
        #expect(System.cpuTicks() != nil)
    }
}
