import SwiftUI

struct MetricsView: View {
    let metrics: Metrics


    var body: some View {
        ZStack {
            if let selected = metrics.selected {
                MetricDetailView(details: metrics.details, tile: tile(selected)) { metrics.selected = nil }
                    .task { await metrics.watchDetails(of: selected) }
            } else {
                Grid(horizontalSpacing: 8, verticalSpacing: 8) {
                    GridRow { button(.cpu); button(.gpu); button(.memory) }
                    GridRow {
                        button(.disk)
                        button(.network)
                        if metrics.battery != nil { button(.battery) }
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .task { await metrics.watch() }
    }

    private func button(_ kind: Metrics.Kind) -> some View {
        Button { metrics.selected = kind } label: { tile(kind) }.buttonStyle(PressStyle()).accessibilityHint("Shows more details")
    }

    private func tile(_ kind: Metrics.Kind) -> MetricTile {
        switch kind {
        case .cpu: MetricTile(name: "CPU", value: percent(metrics.cpu), fraction: metrics.cpu)
        case .gpu: MetricTile(name: "GPU", value: percent(metrics.gpu), fraction: metrics.gpu)
        case .memory:
            MetricTile(name: "Memory", value: percent(metrics.memory?.fraction), fraction: metrics.memory?.fraction,
                       detail: metrics.memory.map { "\(MetricDetails.bytes($0.used, .memory)) of \(MetricDetails.bytes($0.total, .memory))" })
        case .disk:
            MetricTile(name: "Disk", value: percent(metrics.disk?.fraction), fraction: metrics.disk?.fraction,
                       detail: metrics.disk.map { "\(MetricDetails.bytes($0.total - $0.used, .file)) free" })
        case .network:
            MetricTile(name: "Network", value: metrics.network.map { "↓ \(speed($0.down))" } ?? "–",
                       detail: metrics.network.map { "↑ \(speed($0.up))" })
        case .battery:
            MetricTile(name: "Battery", value: percent(metrics.battery?.level), fraction: metrics.battery?.level,
                       detail: metrics.battery.map { $0.isCharging ? "Charging" : $0.isPluggedIn ? "Plugged in" : "On battery" })
        }
    }

    private func percent(_ fraction: Double?) -> String { fraction.map { "\(Int(($0 * 100).rounded())) %" } ?? "–" }
    private func speed(_ bytes: Double) -> String { MetricDetails.bytes(Int64(bytes), .file) + "/s" }
}

private struct MetricDetailView: View {
    let details: MetricDetails
    /// Its value goes on being measured.
    let tile: MetricTile
    let close: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: sized(8)) {
            HStack(spacing: 8) {
                IconButton("All metrics", symbol: "chevron.left", action: close)
                Text(tile.name).font(.ui(13, .semibold))
                Spacer()
                if let detail = tile.detail { Text(detail).font(.ui(10)).dimmed() }
                Text(tile.value).font(.ui(14, .bold))
            }
            .monospacedDigit()
            .frame(height: 28)
            HStack(alignment: .top, spacing: sized(20)) {
                column(details.facts)
                if !details.apps.isEmpty { column(details.apps).accessibilityElement(children: .contain).accessibilityLabel("Apps that use the most") }
            }
            .padding(.horizontal, 8)
        }
        .lineLimit(1)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    private func column(_ facts: [MetricDetails.Fact]) -> some View {
        VStack(spacing: sized(6)) {
            ForEach(facts, id: \.name) { fact in
                HStack(spacing: 8) {
                    Text(fact.name).dimmed()
                    Spacer(minLength: 0)
                    Text(fact.value).monospacedDigit().layoutPriority(1)
                }
                .font(.ui(11))
                .accessibilityElement(children: .combine)
            }
        }
        .frame(maxWidth: .infinity)
    }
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
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }
}
