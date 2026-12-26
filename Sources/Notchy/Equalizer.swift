import AppKit
import SwiftUI

/// Decorative bars, not an analysis of the audio. Core Animation moves them, so they cost the app no work per frame.
struct Equalizer: NSViewRepresentable {
    let color: NSColor

    func makeNSView(context: Context) -> EqualizerView { EqualizerView() }
    func updateNSView(_ view: EqualizerView, context: Context) { view.color = color }
}

final class EqualizerView: NSView {
    private static let size = CGSize(width: 18, height: 16)
    // Different speeds, so the bars never move in step.
    private static let durations = [0.42, 0.31, 0.5, 0.36]
    private static let restingHeights: [CGFloat] = [8, 14, 11, 6]
    private let bars = durations.map { _ in CALayer() }

    var color = NSColor.white {
        didSet { bars.forEach { $0.backgroundColor = color.cgColor } }
    }

    override var intrinsicContentSize: NSSize { Self.size }

    init() {
        super.init(frame: CGRect(origin: .zero, size: Self.size))
        wantsLayer = true
        for (index, bar) in bars.enumerated() {
            bar.backgroundColor = .white
            bar.cornerRadius = 1.5
            bar.bounds = CGRect(x: 0, y: 0, width: 3, height: Self.restingHeights[index])
            bar.position = CGPoint(x: 1.5 + CGFloat(index) * 5, y: Self.size.height / 2)
            layer?.addSublayer(bar)
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        guard window != nil, !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion else { return }
        for (index, bar) in bars.enumerated() {
            let bounce = CABasicAnimation(keyPath: "bounds.size.height")
            bounce.fromValue = 4
            bounce.toValue = Self.size.height
            bounce.duration = Self.durations[index]
            // Already under way and out of step from the first frame.
            bounce.beginTime = CACurrentMediaTime() - Double(index + 1) * 0.23
            bounce.autoreverses = true
            bounce.repeatCount = .infinity
            bounce.isRemovedOnCompletion = false
            bounce.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
            bar.add(bounce, forKey: "bounce")
        }
    }
}
