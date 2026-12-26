import AppKit
import SwiftUI

/// Decorative bars, not an analysis of the audio. Core Animation moves them, so they cost the app no work per frame.
struct Equalizer: NSViewRepresentable {
    func makeNSView(context: Context) -> NSView { EqualizerView() }
    func updateNSView(_ view: NSView, context: Context) {}
}

private final class EqualizerView: NSView {
    private static let size = CGSize(width: 18, height: 16)
    // Different speeds, so the bars never move in step.
    private static let durations = [0.42, 0.31, 0.5, 0.36]
    private static let restingScales = [0.5, 0.9, 0.65, 0.4]
    private let bars = durations.map { _ in CALayer() }

    override var intrinsicContentSize: NSSize { Self.size }

    init() {
        super.init(frame: CGRect(origin: .zero, size: Self.size))
        wantsLayer = true
        for (index, bar) in bars.enumerated() {
            bar.backgroundColor = .white
            bar.cornerRadius = 1.5
            bar.bounds = CGRect(x: 0, y: 0, width: 3, height: Self.size.height)
            bar.position = CGPoint(x: 1.5 + CGFloat(index) * 5, y: Self.size.height / 2)
            bar.transform = CATransform3DMakeScale(1, Self.restingScales[index], 1)
            layer?.addSublayer(bar)
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        guard window != nil, !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion else { return }
        for (bar, duration) in zip(bars, Self.durations) {
            let bounce = CABasicAnimation(keyPath: "transform.scale.y")
            bounce.fromValue = 0.25
            bounce.toValue = 1
            bounce.duration = duration
            bounce.autoreverses = true
            bounce.repeatCount = .infinity
            bounce.isRemovedOnCompletion = false
            bounce.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
            bar.add(bounce, forKey: "bounce")
        }
    }
}
