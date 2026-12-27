import AppKit
import SwiftUI

/// Coonie, the raccoon that lives in the top bar of the open panel and walks behind the camera.
struct CoonieView: NSViewRepresentable {
    let notchWidth: CGFloat

    func makeNSView(context: Context) -> CoonieNSView { CoonieNSView() }
    func updateNSView(_ view: CoonieNSView, context: Context) { view.notchWidth = notchWidth }
}

final class CoonieNSView: NSView {
    var notchWidth: CGFloat = 0
    private let raccoon = Raccoon()
    private var task: Task<Void, Never>?
    /// Points per second.
    nonisolated private static let speed = 26.0

    init() {
        super.init(frame: .zero)
        wantsLayer = true
        layer?.addSublayer(raccoon.layer)
        setAccessibilityElement(false)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    /// Every click goes to what is behind.
    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    /// Only alive while the panel is open.
    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        task?.cancel()
        raccoon.layer.isHidden = true
        if window != nil { task = Task { [weak self] in await self?.live() } }
    }

    private func live() async {
        // The panel gets its size first.
        try? await Task.sleep(for: .milliseconds(300))
        var x: CGFloat?
        while !Task.isCancelled, let window {
            let width = bounds.height * Raccoon.size.width / Raccoon.size.height
            // The window is centered on the camera.
            let camera = convert(CGPoint(x: window.frame.width / 2, y: 0), from: nil).x
            let hidden = (camera - notchWidth / 2)...(camera + notchWidth / 2)
            guard let end = Self.spots(from: 0, to: bounds.width, width: width, hidden: hidden).randomElement().map(CGFloat.random) else { return }
            raccoon.setHeight(bounds.height)
            raccoon.layer.isHidden = false
            // Where the camera covers him whole. The first time he comes out of there.
            let covered = hidden.lowerBound...max(hidden.lowerBound, hidden.upperBound - width)
            let start = x ?? min(max(end, covered.lowerBound), covered.upperBound)
            x = end
            if abs(end - start) > 8, !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion {
                let route = Self.route(from: start, to: end, covered: covered)
                raccoon.walk(route)
                try? await Task.sleep(for: .seconds(route.last?.time ?? 0))
                guard !Task.isCancelled else { return }
            }
            let isTired = Int.random(in: 0..<5) == 0
            let gesture = isTired ? nil : Raccoon.Gesture.allCases.randomElement()
            raccoon.rest(at: end, isAsleep: isTired, gesture: gesture)
            // Never leaves with a gesture half done.
            try? await Task.sleep(for: .seconds(isTired ? .random(in: 10...20) : Double.random(in: (gesture?.duration ?? 2)...Raccoon.longestRest)))
        }
    }

    /// Where he is and when, in seconds. He runs while the camera covers him, so he is never gone for long.
    nonisolated static func route(from start: CGFloat, to end: CGFloat, covered: ClosedRange<CGFloat>) -> [(x: CGFloat, time: Double)] {
        let way = min(start, end)...max(start, end)
        var stops = [start, end]
        if way.overlaps(covered) {
            let run = way.clamped(to: covered)
            stops = start < end ? [start, run.lowerBound, run.upperBound, end] : [start, run.upperBound, run.lowerBound, end]
        }
        var route = [(x: start, time: 0.0)]
        for (index, stop) in stops.enumerated().dropFirst() {
            let last = route[route.count - 1], time = abs(stop - last.x) / speed
            route.append((stop, last.time + (stops.count == 4 && index == 2 ? min(time, 0.5) : time)))
        }
        return route
    }

    /// Where he can stop and be seen: on each side of the camera, if he fits.
    nonisolated static func spots(from start: CGFloat, to end: CGFloat, width: CGFloat, hidden: ClosedRange<CGFloat>) -> [ClosedRange<CGFloat>] {
        [(start, min(hidden.lowerBound, end) - width), (max(hidden.upperBound, start), end - width)]
            .filter { $0.0 <= $0.1 }.map { $0.0...$0.1 }
    }
}

/// Drawn facing right, on two legs and with the face of the logo. Core Animation moves him, so he costs the app no work per frame.
final class Raccoon {
    static let size = CGSize(width: 68, height: 76)
    /// What he does while he rests.
    enum Gesture: CaseIterable {
        case lookAround, wave, drinkCoffee, fixTie

        /// In seconds.
        var duration: Double {
            switch self {
            case .lookAround, .wave: 2
            case .drinkCoffee: 7
            case .fixTie: 3
            }
        }
    }
    /// In seconds, awake.
    static let longestRest = 9.0
    let layer = CALayer()
    private let figure = CALayer(), head = CALayer(), tail = CALayer(), tie = CALayer(), sleep = CALayer()
    private let eyes = CALayer(), pupils = CALayer(), cup = CALayer(), steam = CALayer()
    /// The far one first.
    private var legs: [CALayer] = [], arms: [CALayer] = []

    private static let fur = CGColor(srgbRed: 0.60, green: 0.63, blue: 0.74, alpha: 1)
    private static let shade = CGColor(srgbRed: 0.45, green: 0.47, blue: 0.59, alpha: 1)
    private static let light = CGColor(srgbRed: 0.98, green: 0.97, blue: 0.98, alpha: 1)
    private static let red = CGColor(srgbRed: 0.90, green: 0.22, blue: 0.27, alpha: 1)
    private static let amber = CGColor(srgbRed: 0.97, green: 0.68, blue: 0.25, alpha: 1)
    private static let dark = CGColor(srgbRed: 0.16, green: 0.15, blue: 0.22, alpha: 1)

    func setHeight(_ height: CGFloat) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        layer.setAffineTransform(CGAffineTransform(scaleX: height / Self.size.height, y: height / Self.size.height))
        CATransaction.commit()
    }

    init() {
        layer.bounds = CGRect(origin: .zero, size: Self.size)
        layer.anchorPoint = .zero
        // Everything turns and leans around the feet.
        figure.bounds = layer.bounds
        figure.anchorPoint = CGPoint(x: 0.5, y: 0)
        figure.position = CGPoint(x: Self.size.width / 2, y: 0)
        layer.addSublayer(figure)
        draw()
    }

    private func draw() {
        func shape(_ path: CGPath, fill: CGColor?, stroke: CGColor? = Raccoon.dark, width: CGFloat = 1.5) -> CAShapeLayer {
            let layer = CAShapeLayer()
            (layer.path, layer.fillColor, layer.strokeColor, layer.lineWidth) = (path, fill, stroke, width)
            (layer.lineCap, layer.lineJoin, layer.contentsScale) = (.round, .round, 2)
            return layer
        }
        func oval(_ x: CGFloat, _ y: CGFloat, _ width: CGFloat, _ height: CGFloat, tilt: CGFloat = 0) -> CGPath {
            var place = CGAffineTransform(translationX: x, y: y).rotated(by: tilt)
            return CGPath(ellipseIn: CGRect(x: -width / 2, y: -height / 2, width: width, height: height), transform: &place)
        }
        func line(_ points: (CGFloat, CGFloat)...) -> CGPath {
            let path = CGMutablePath(), points = points.map { CGPoint(x: $0.0, y: $0.1) }
            path.move(to: points[0])
            for index in stride(from: 1, to: points.count - 1, by: 2) { path.addQuadCurve(to: points[index + 1], control: points[index]) }
            return path
        }
        /// A part that turns around a joint.
        func hinge(_ part: CALayer, x: CGFloat, y: CGFloat) {
            part.bounds = CGRect(origin: .zero, size: Self.size)
            part.anchorPoint = CGPoint(x: x / Self.size.width, y: y / Self.size.height)
            part.position = CGPoint(x: x, y: y)
        }

        let curve = line((26, 14), (10, 9), (10, 23), (10, 32), (15, 35))
        tail.addSublayer(shape(curve, fill: nil, width: 12.5))
        tail.addSublayer(shape(curve, fill: nil, stroke: Self.fur, width: 9.5))
        let stripes = shape(curve, fill: nil, stroke: Self.dark, width: 9.5)
        (stripes.lineCap, stripes.lineDashPattern, stripes.lineDashPhase) = (.butt, [5, 6], 0)
        tail.addSublayer(stripes)
        hinge(tail, x: 26, y: 14)

        for (x, color) in [(40.0, Self.shade), (28, Self.fur)] {
            let leg = CALayer()
            leg.addSublayer(shape(CGPath(roundedRect: CGRect(x: x - 3.5, y: 3, width: 7, height: 20), cornerWidth: 3, cornerHeight: 3, transform: nil), fill: color))
            leg.addSublayer(shape(oval(x + 1.5, 4, 12, 6.5), fill: Self.dark))
            hinge(leg, x: x, y: 21)
            legs.append(leg)
        }
        for (x, color) in [(43.0, Self.shade), (25, Self.fur)] {
            let arm = CALayer()
            arm.addSublayer(shape(CGPath(roundedRect: CGRect(x: x - 3, y: 13, width: 6, height: 15), cornerWidth: 3, cornerHeight: 3, transform: nil), fill: color))
            arm.addSublayer(shape(oval(x, 14.5, 7, 7), fill: Self.dark))
            hinge(arm, x: x, y: 26)
            arms.append(arm)
        }
        // Behind the near hand, which holds it. Only seen while he drinks.
        cup.addSublayer(shape(oval(36.5, 15.5, 6, 6), fill: nil, stroke: Self.dark, width: 4))
        cup.addSublayer(shape(oval(36.5, 15.5, 6, 6), fill: nil, stroke: Self.amber, width: 1.8))
        cup.addSublayer(shape(CGPath(roundedRect: CGRect(x: 25, y: 10, width: 11, height: 11), cornerWidth: 2.5, cornerHeight: 2.5, transform: nil), fill: Self.amber))
        cup.addSublayer(shape(oval(30.5, 20.5, 11, 3.5), fill: Self.dark))
        for x in [28.5, 32.5] {
            steam.addSublayer(shape(line((x, 24), (x - 2, 26), (x, 28), (x + 2, 30), (x, 32)), fill: nil, stroke: Self.dark, width: 2.6))
            steam.addSublayer(shape(line((x, 24), (x - 2, 26), (x, 28), (x + 2, 30), (x, 32)), fill: nil, stroke: Self.light, width: 1.4))
        }
        cup.addSublayer(steam)
        hinge(cup, x: 25, y: 14.5)
        cup.opacity = 0
        arms[1].insertSublayer(cup, at: 0)

        let body = CALayer()
        body.addSublayer(shape(oval(34, 19, 25, 23), fill: Self.fur))
        body.addSublayer(shape(oval(36, 17, 15, 16), fill: Self.light, stroke: nil))

        func polygon(_ points: (CGFloat, CGFloat)...) -> CGPath {
            let path = CGMutablePath()
            path.addLines(between: points.map { CGPoint(x: $0.0, y: $0.1) })
            path.closeSubpath()
            return path
        }
        tie.addSublayer(shape(polygon((34.5, 24), (37.5, 24), (40.5, 13), (36, 8.5), (31.5, 13)), fill: Self.red))
        tie.addSublayer(shape(polygon((32.5, 28), (39.5, 28), (38, 23), (34, 23)), fill: Self.red))
        hinge(tie, x: 36, y: 27)

        // The logo, 1024 wide and with the vertical axis pointing down.
        var logo = CGAffineTransform(translationX: 7.4, y: 70.2).scaledBy(x: 0.052, y: -0.052)
        func path(_ build: (CGMutablePath) -> Void) -> CGPath {
            let path = CGMutablePath()
            build(path)
            return path.copy(using: &logo)!
        }
        func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }
        let face = path {
            $0.addLines(between: [point(262, 470), point(235, 235), point(430, 325), point(594, 325), point(789, 235), point(762, 470), point(850, 636)])
            $0.addQuadCurve(to: point(512, 830), control: point(700, 830))
            $0.addQuadCurve(to: point(174, 636), control: point(324, 830))
            $0.closeSubpath()
        }
        let mask = path {
            $0.move(to: point(208, 640))
            $0.addQuadCurve(to: point(404, 458), control: point(276, 458))
            $0.addQuadCurve(to: point(512, 560), control: point(490, 458))
            $0.addQuadCurve(to: point(620, 458), control: point(534, 458))
            $0.addQuadCurve(to: point(816, 640), control: point(748, 458))
            $0.addQuadCurve(to: point(512, 620), control: point(664, 710))
            $0.addQuadCurve(to: point(208, 640), control: point(360, 710))
        }
        head.addSublayer(shape(face, fill: nil, width: 4))
        head.addSublayer(shape(face, fill: Self.light, stroke: Self.light))
        head.addSublayer(shape(mask, fill: Self.dark))
        head.addSublayer(shape(path { $0.addEllipse(in: CGRect(x: 450, y: 690, width: 124, height: 92)) }, fill: Self.dark, stroke: nil))
        for x in [396.0, 628] {
            eyes.addSublayer(shape(path { $0.addEllipse(in: CGRect(x: x - 60, y: 502, width: 120, height: 132)) }, fill: Self.light, stroke: nil))
            // Looking ahead, with two glints of light.
            pupils.addSublayer(shape(path { $0.addEllipse(in: CGRect(x: x - 28, y: 522, width: 80, height: 100)) }, fill: Self.dark, stroke: nil))
            pupils.addSublayer(shape(path { $0.addEllipse(in: CGRect(x: x + 10, y: 534, width: 34, height: 36)) }, fill: Self.light, stroke: nil))
            pupils.addSublayer(shape(path { $0.addEllipse(in: CGRect(x: x - 12, y: 588, width: 18, height: 18)) }, fill: Self.light, stroke: nil))
        }
        eyes.addSublayer(pupils)
        hinge(eyes, x: 34, y: point(512, 568).applying(logo).y)
        head.addSublayer(eyes)
        hinge(head, x: 34, y: 28)

        for (index, size) in [8.0, 10, 12].enumerated() {
            let letter = CATextLayer()
            (letter.string, letter.fontSize, letter.contentsScale) = ("z", size, 2)
            (letter.foregroundColor, letter.shadowColor, letter.shadowOpacity) = (Self.light, Self.dark, 1)
            (letter.shadowRadius, letter.shadowOffset) = (1, .zero)
            letter.frame = CGRect(x: 47 + Double(index) * 6, y: 42 + Double(index) * 5, width: 10, height: 15)
            sleep.addSublayer(letter)
        }
        sleep.frame = layer.bounds
        // Not in the figure, which is mirrored to walk left.
        layer.addSublayer(sleep)
        // On top of the legs.
        ([tail, body, tie, head] + arms).forEach { $0.position.y += 8 }
        [tail, arms[0], legs[0], legs[1], body, tie, head, arms[1]].forEach(figure.addSublayer)
    }

    func walk(_ route: [(x: CGFloat, time: Double)]) {
        guard let start = route.first?.x, let (end, duration) = route.last, duration > 0 else { return }
        pose(at: end, isAsleep: false)
        figure.transform = CATransform3DMakeScale(end < start ? -1 : 1, 1, 1)
        let step = 0.26
        for (index, direction) in [1.0, -1].enumerated() {
            swing(legs[index], -0.55 * direction, 0.55 * direction, step, for: duration)
            // Each arm goes against the leg of its side.
            swing(arms[index], 0.7 * direction, -0.7 * direction, step, for: duration)
        }
        swing(tail, -0.15, 0.15, step * 2, for: duration)
        swing(tie, -0.16, 0.16, step, for: duration)
        // Waddles, with a hop on every step.
        swing(head, -0.07, 0.07, step, for: duration)
        swing(figure, -0.05, 0.05, step, for: duration)
        swing(figure, 0, 3, step / 2, for: duration, "position.y")
        blink(for: duration)
        let move = CAKeyframeAnimation(keyPath: "position.x")
        (move.values, move.keyTimes, move.duration) = (route.map(\.x), route.map { NSNumber(value: $0.time / duration) }, duration)
        layer.add(move, forKey: "walk")
    }

    func rest(at x: CGFloat, isAsleep: Bool, gesture: Gesture?) {
        pose(at: x, isAsleep: isAsleep)
        guard !isAsleep, !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion else { return }
        blink(for: Self.longestRest)
        // Looks behind, ahead and up, and stays a while on each.
        let glance = CAKeyframeAnimation(keyPath: "position")
        glance.values = [(0, 0), (0, 0), (-2, 0), (-2, 0), (0.4, 0.8), (0.4, 0.8), (-1.4, -0.6), (-1.4, -0.6), (0, 0), (0, 0)].map { CGPoint(x: $0.0, y: $0.1) }
        glance.keyTimes = [0, 0.12, 0.14, 0.34, 0.36, 0.6, 0.62, 0.84, 0.86, 1]
        glance.duration = Self.longestRest
        pupils.add(glance, forKey: "glance")
        guard let gesture else { return }
        func act(_ part: CALayer, _ values: [Double], at times: [NSNumber]? = nil, _ key: String = "transform.rotation.z") {
            let animation = CAKeyframeAnimation(keyPath: key)
            (animation.values, animation.keyTimes, animation.duration) = (values, times, gesture.duration)
            part.add(animation, forKey: key)
        }
        switch gesture {
        case .lookAround: break
        case .wave: act(arms[1], [0, -2, -1.4, -2, -1.4, -2, 0])
        case .drinkCoffee:
            // Two sips. The cup turns against the arm to stay upright, and leans to the mouth.
            let times: [NSNumber] = [0, 0.07, 0.25, 0.32, 0.44, 0.51, 0.68, 0.75, 0.87, 0.94, 1]
            act(arms[1], [0, 0.9, 0.9, 1.65, 1.65, 0.9, 0.9, 1.65, 1.65, 0.9, 0], at: times)
            act(cup, [0, -0.9, -0.9, -1.3, -1.3, -0.9, -0.9, -1.3, -1.3, -0.9, 0], at: times)
            act(cup, [0, 1, 1, 0], at: [0, 0.07, 0.94, 1], "opacity")
            // No steam in his eyes.
            act(steam, [1, 1, 0, 0, 1, 1, 0, 0, 1], at: [0, 0.25, 0.3, 0.46, 0.51, 0.68, 0.73, 0.89, 1], "opacity")
        case .fixTie:
            act(arms[1], [0, 1.5, 1.35, 1.6, 1.35, 1.5, 0])
            act(tie, [0, 0, -0.18, 0.18, -0.12, 0, 0])
            act(head, [0, 0.07, 0.07, 0.07, 0.07, 0.07, 0])
        }
    }

    /// Now and then, and sometimes twice in a row.
    private func blink(for duration: TimeInterval) {
        var times = [0.0], values = [1.0], time = Double.random(in: 0.4...1.5)
        while time < duration - 0.2 {
            times += [time, time + 0.07, time + 0.16]
            values += [1, 0.08, 1]
            time += Int.random(in: 0..<3) == 0 ? 0.28 : .random(in: 1.6...4)
        }
        times.append(duration)
        values.append(1)
        let blink = CAKeyframeAnimation(keyPath: "transform.scale.y")
        (blink.values, blink.keyTimes, blink.duration) = (values, times.map { NSNumber(value: $0 / duration) }, duration)
        eyes.add(blink, forKey: "blink")
    }

    private func swing(_ part: CALayer, _ from: Double, _ to: Double, _ time: Double, for duration: Double, _ key: String = "transform.rotation.z") {
        let swing = CABasicAnimation(keyPath: key)
        (swing.fromValue, swing.toValue, swing.duration) = (from, to, time)
        (swing.autoreverses, swing.repeatDuration) = (true, duration)
        swing.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        part.add(swing, forKey: key)
    }

    /// Standing still, or sitting with the eyes closed.
    private func pose(at x: CGFloat, isAsleep: Bool) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        ([layer, figure, head, tail, tie, eyes, pupils, cup, steam] + legs + arms).forEach { $0.removeAllAnimations() }
        layer.position = CGPoint(x: x, y: 0)
        // Sitting, with the legs stretched out in front.
        legs.forEach { $0.transform = CATransform3DMakeRotation(isAsleep ? 1.35 : 0, 0, 0, 1) }
        figure.position.y = isAsleep ? -15 : 0
        head.transform = CATransform3DMakeRotation(isAsleep ? -0.12 : 0, 0, 0, 1)
        pupils.isHidden = isAsleep
        eyes.transform = CATransform3DMakeScale(1, isAsleep ? 0.15 : 1, 1)
        sleep.isHidden = !isAsleep
        CATransaction.commit()
    }
}
