import SwiftUI

struct MetricsView: View {
    let metrics: Metrics

    var body: some View {
        ZStack {
            if let selected = metrics.selected {
                MetricDetailView(details: metrics.details, tile: tile(selected), chart: chart(selected)) { metrics.selected = nil }
                    .task(id: selected) { await metrics.watchDetails(of: selected) }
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

    /// The disk and the battery hardly change in a minute: a bar tells more.
    private func chart(_ kind: Metrics.Kind) -> MetricChart? {
        func share(_ name: String, _ value: (Metrics.Sample) -> Double?) -> MetricChart {
            MetricChart(lines: [.init(name: name, values: metrics.history.map(value))], top: 1) { percent($0) }
        }
        switch kind {
        case .cpu: return share("CPU") { $0.cpu }
        case .gpu: return share("GPU") { $0.gpu }
        case .memory: return share("Memory") { $0.memory }
        case .network:
            let down = metrics.history.map(\.network?.down), up = metrics.history.map(\.network?.up)
            // At least 10 kB/s, so a few bytes do not look like a peak.
            let top = (down + up).compactMap(\.self).max().map { max($0, 10_000) } ?? 10_000
            return MetricChart(lines: [.init(name: "Download", values: down), .init(name: "Upload", values: up)], top: top) { speed($0) }
        case .disk, .battery: return nil
        }
    }

    private func percent(_ fraction: Double?) -> String { fraction.map { "\(Int(($0 * 100).rounded())) %" } ?? "–" }
    private func speed(_ bytes: Double) -> String { MetricDetails.bytes(Int64(bytes), .file) + "/s" }
}

private struct MetricDetailView: View {
    let details: MetricDetails
    /// Its value goes on being measured.
    let tile: MetricTile
    let chart: MetricChart?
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
            // It takes the height that the text leaves.
            if let chart { chart.padding(.horizontal, 8) } else if let fraction = tile.fraction { Bar(fraction: fraction, height: 10).padding(.horizontal, 8) }
            HStack(alignment: .top, spacing: sized(20)) {
                column(details.facts)
                if !details.apps.isEmpty { column(details.apps).accessibilityElement(children: .contain).accessibilityLabel("Apps that use the most") }
            }
            .padding(.horizontal, 8)
            .fixedSize(horizontal: false, vertical: true)
        }
        .lineLimit(1)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    private func column(_ facts: [MetricDetails.Fact]) -> some View {
        VStack(spacing: sized(4)) {
            // Not by name: a connection can have two addresses.
            ForEach(facts, id: \.self) { fact in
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

private struct Bar: View {
    let fraction: Double
    let height: CGFloat

    var body: some View {
        Capsule().fill(.foreground.opacity(0.15))
            .overlay(alignment: .leading) {
                GeometryReader { Capsule().fill(.tint).frame(width: $0.size.width * min(max(fraction, 0), 1)) }
            }
            .frame(height: height)
            .accessibilityHidden(true)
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
            if let fraction { Bar(fraction: fraction, height: 4) }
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
