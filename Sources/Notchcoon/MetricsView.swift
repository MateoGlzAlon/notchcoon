import SwiftUI

struct MetricsView: View {
    let metrics: Metrics

    var body: some View {
        Grid(horizontalSpacing: 8, verticalSpacing: 8) {
            GridRow {
                MetricTile(name: "CPU", value: percent(metrics.cpu), fraction: metrics.cpu)
                MetricTile(name: "GPU", value: percent(metrics.gpu), fraction: metrics.gpu)
                MetricTile(name: "Memory", value: percent(metrics.memory?.fraction), fraction: metrics.memory?.fraction,
                           detail: metrics.memory.map { "\(size($0.used, .memory)) of \(size($0.total, .memory))" })
            }
            GridRow {
                MetricTile(name: "Disk", value: percent(metrics.disk?.fraction), fraction: metrics.disk?.fraction,
                           detail: metrics.disk.map { "\(size($0.total - $0.used, .file)) free" })
                MetricTile(name: "Network", value: metrics.network.map { "↓ \(speed($0.down))" } ?? "–",
                           detail: metrics.network.map { "↑ \(speed($0.up))" })
                if let battery = metrics.battery {
                    MetricTile(name: "Battery", value: percent(battery.level), fraction: battery.level,
                               detail: battery.isCharging ? "Charging" : battery.isPluggedIn ? "Plugged in" : "On battery")
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .task { await metrics.watch() }
    }

    private func percent(_ fraction: Double?) -> String { fraction.map { "\(Int(($0 * 100).rounded())) %" } ?? "–" }
    private func size(_ bytes: Int64, _ style: ByteCountFormatStyle.Style) -> String {
        bytes.formatted(.byteCount(style: style, allowedUnits: [.kb, .mb, .gb, .tb], spellsOutZero: false))
    }
    private func speed(_ bytes: Double) -> String { size(Int64(bytes), .file) + "/s" }
}

private struct MetricTile: View {
    let name: String
    let value: String
    var fraction: Double?
    var detail: String?

    var body: some View {
        VStack(alignment: .leading, spacing: sized(4)) {
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(name).font(.ui(11, .medium)).dimmed()
                Spacer(minLength: 0)
                Text(value).font(.ui(14, .bold)).monospacedDigit()
            }
            if let fraction {
                Capsule().fill(.foreground.opacity(0.15))
                    .overlay(alignment: .leading) {
                        GeometryReader { Capsule().fill(.tint).frame(width: $0.size.width * min(max(fraction, 0), 1)) }
                    }
                    .frame(height: 4)
                    .accessibilityHidden(true)
            }
            if let detail { Text(detail).font(.ui(10)).monospacedDigit().dimmed() }
        }
        .lineLimit(1).minimumScaleFactor(0.7)
        .padding(.horizontal, 10)
        .frame(maxWidth: .infinity, minHeight: sized(60), maxHeight: sized(60))
        .background(.foreground.opacity(0.1), in: .rect(cornerRadius: 14, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}
