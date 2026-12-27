import Charts
import SwiftUI

/// The last minute of a metric. The newest is at the right.
struct MetricChart: View {
    let lines: [Line]
    /// The value at the top.
    let top: Double
    let format: (Double) -> String

    struct Line {
        let name: String
        /// Nil where it was not measured.
        let values: [Double?]
    }

    var body: some View {
        VStack(alignment: .leading, spacing: sized(2)) {
            HStack(spacing: 10) {
                Text("Last minute")
                if lines.count > 1 {
                    ForEach(lines.indices, id: \.self) { index in
                        HStack(spacing: 4) {
                            Rule().stroke(color(index), style: stroke(index)).frame(width: 16, height: 2)
                            Text(lines[index].name)
                        }
                    }
                }
            }
            .font(.ui(9)).dimmed()
            Chart {
                ForEach(lines.indices, id: \.self) { index in
                    let values = lines[index].values
                    ForEach(values.indices, id: \.self) { position in
                        if let value = values[position] {
                            let second = position - values.count + 1
                            if index == 0 {
                                AreaMark(x: .value("Second", second), y: .value(lines[index].name, value), series: .value("Line", "area"), stacking: .unstacked)
                                    .foregroundStyle(.tint.opacity(0.2))
                            }
                            LineMark(x: .value("Second", second), y: .value(lines[index].name, value), series: .value("Line", lines[index].name))
                                .foregroundStyle(color(index))
                                .lineStyle(stroke(index))
                        }
                    }
                }
            }
            .chartXScale(domain: (1 - Metrics.historyLength)...0)
            .chartYScale(domain: 0...top)
            .chartXAxis(.hidden)
            .chartYAxis {
                AxisMarks(values: [0, top]) { mark in
                    AxisGridLine().foregroundStyle(.foreground.opacity(0.15))
                    AxisValueLabel { Text(format(mark.as(Double.self) ?? 0)).font(.ui(9)).foregroundStyle(.foreground) }
                }
            }
            .chartLegend(.hidden)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Last minute")
        .accessibilityValue(lines.map { line in
            let values = line.values.compactMap(\.self)
            return "\(line.name): from \(format(values.min() ?? 0)) to \(format(values.max() ?? 0))"
        }.joined(separator: ", "))
    }

    /// The second line is told apart by its dashes too, not only by its color.
    private func color(_ index: Int) -> AnyShapeStyle { index == 0 ? AnyShapeStyle(.tint) : AnyShapeStyle(.foreground) }
    private func stroke(_ index: Int) -> StrokeStyle { StrokeStyle(lineWidth: index == 0 ? 2 : 1.5, lineCap: .round, lineJoin: .round, dash: index == 0 ? [] : [3, 4]) }
}

private nonisolated struct Rule: Shape {
    func path(in rect: CGRect) -> Path {
        Path { $0.move(to: CGPoint(x: rect.minX, y: rect.midY)); $0.addLine(to: CGPoint(x: rect.maxX, y: rect.midY)) }
    }
}
