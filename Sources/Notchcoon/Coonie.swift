import AppKit

/// Coonie, the raccoon that walks along the top of the Dock.
final class Coonie {
    private var window: NSWindow?
    private var task: Task<Void, Never>?
    private let raccoon = Raccoon()
    /// In screen coordinates, so she stays where she is when the Dock changes.
    private var x: CGFloat?
    /// Points per second.
    private static let speed = 34.0

    init() {
        NotificationCenter.default.addObserver(
            self, selector: #selector(dockMoved), name: NSApplication.didChangeScreenParametersNotification, object: nil)
    }

    var isOut = false {
        didSet { if isOut != oldValue { restart() } }
    }

    @objc private func dockMoved() { if isOut { restart() } }

    private func restart() {
        task?.cancel()
        window?.orderOut(nil)
        guard isOut else { return }
        task = Task { await live() }
    }

    private func live() async {
        while !Task.isCancelled {
            guard let track = placeWindow() else { return }
            let range = track.minX...(track.maxX - Raccoon.size.width)
            let start = min(max(x ?? .random(in: range), range.lowerBound), range.upperBound)
            let end = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion ? start : CGFloat.random(in: range)
            x = end
            // A few steps are not worth getting up for.
            if abs(end - start) > 30 {
                let duration = abs(end - start) / Self.speed
                raccoon.walk(from: start - track.minX, to: end - track.minX, duration: duration)
                try? await Task.sleep(for: .seconds(duration))
                guard !Task.isCancelled else { return }
            }
            let isTired = Int.random(in: 0..<4) == 0
            raccoon.rest(at: end - track.minX, isAsleep: isTired)
            try? await Task.sleep(for: .seconds(isTired ? .random(in: 20...40) : Double.random(in: 3...9)))
        }
    }

    /// Again before every walk, because apps come and go and the Dock grows with them.
    private func placeWindow() -> CGRect? {
        // The Dock takes room from the screen it is on.
        guard let screen = NSScreen.screens.first(where: { $0.visibleFrame.minY > $0.frame.minY }) ?? NSScreen.screens.first else { return nil }
        let track = DockTrack.current(on: screen)
        let window = window ?? makeWindow()
        self.window = window
        if window.frame != track { window.setFrame(track, display: true) }
        window.orderFrontRegardless()
        return track
    }

    private func makeWindow() -> NSWindow {
        let window = NSPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        // In front of the Dock, whose magnified icons would cover her.
        window.level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.dockWindow)) + 1)
        window.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle, .fullScreenNone]
        window.isOpaque = false
        window.backgroundColor = .clear
        window.hasShadow = false
        window.hidesOnDeactivate = false
        window.canHide = false
        window.isReleasedWhenClosed = false
        // Every click goes to what is behind.
        window.ignoresMouseEvents = true
        let view = NSView()
        view.wantsLayer = true
        view.layer?.addSublayer(raccoon.layer)
        view.setAccessibilityElement(false)
        window.contentView = view
        return window
    }
}

/// Where she walks.
nonisolated enum DockTrack {
    /// macOS does not tell how wide the Dock is without the Accessibility permission. Its icons without the gaps
    /// between them are a bit less, so she never walks past its ends.
    static func frame(screen: CGRect, visible: CGRect, icons: Int, iconSize: CGFloat, height: CGFloat) -> CGRect {
        let width = min(max(CGFloat(icons) * iconSize, 200), screen.width - 40)
        return CGRect(x: screen.midX - width / 2, y: visible.minY, width: width, height: height).integral
    }

    @MainActor static func current(on screen: NSScreen) -> CGRect {
        let dock = UserDefaults(suiteName: "com.apple.dock")
        let apps = (dock?.array(forKey: "persistent-apps") ?? []).compactMap {
            (($0 as? [String: Any])?["tile-data"] as? [String: Any])?["bundle-identifier"] as? String
        }
        let running = NSWorkspace.shared.runningApplications.filter { $0.activationPolicy == .regular }.compactMap(\.bundleIdentifier)
        // Finder is running, but it is not in the list of kept apps. The last one is the Trash.
        let icons = Set(apps).union(running).count + (dock?.array(forKey: "persistent-others")?.count ?? 0) + 1
        let size = dock?.object(forKey: "tilesize") as? Double ?? 48
        return frame(screen: screen.frame, visible: screen.visibleFrame, icons: icons, iconSize: size, height: Raccoon.size.height)
    }
}

/// Drawn facing right, with the face of the logo. Core Animation moves her, so she costs the app no work per frame.
final class Raccoon {
    static let size = CGSize(width: 64, height: 52)
    let layer = CALayer()
    private let figure = CALayer(), head = CALayer(), tail = CALayer(), sleep = CALayer()
    private var legs: [CALayer] = []
    private var eyes: [CALayer] = []

    private static let fur = CGColor(srgbRed: 0.62, green: 0.64, blue: 0.71, alpha: 1)
    private static let shade = CGColor(srgbRed: 0.45, green: 0.47, blue: 0.55, alpha: 1)
    private static let light = CGColor(srgbRed: 0.96, green: 0.96, blue: 0.98, alpha: 1)
    private static let dark = CGColor(srgbRed: 0.15, green: 0.15, blue: 0.19, alpha: 1)

    init() {
        layer.bounds = CGRect(origin: .zero, size: Self.size)
        layer.anchorPoint = .zero
        figure.frame = layer.bounds
        layer.addSublayer(figure)
        draw()
    }

    private func draw() {
        func shape(_ path: CGPath, fill: CGColor?, stroke: CGColor? = Raccoon.dark, width: CGFloat = 1.2) -> CAShapeLayer {
            let layer = CAShapeLayer()
            (layer.path, layer.fillColor, layer.strokeColor, layer.lineWidth) = (path, fill, stroke, width)
            (layer.lineCap, layer.lineJoin, layer.contentsScale) = (.round, .round, 2)
            return layer
        }
        /// A part that turns around a joint.
        func hinge(_ part: CALayer, at joint: CGPoint) {
            part.bounds = CGRect(origin: .zero, size: Self.size)
            part.anchorPoint = CGPoint(x: joint.x / Self.size.width, y: joint.y / Self.size.height)
            part.position = joint
        }

        let curve = CGMutablePath()
        curve.move(to: CGPoint(x: 15, y: 17))
        curve.addCurve(to: CGPoint(x: 8, y: 37), control1: CGPoint(x: 3, y: 17), control2: CGPoint(x: 4, y: 28))
        tail.addSublayer(shape(curve, fill: nil, width: 11.5))
        tail.addSublayer(shape(curve, fill: nil, stroke: Self.fur, width: 9.5))
        let stripes = shape(curve, fill: nil, stroke: Self.dark, width: 9.5)
        (stripes.lineCap, stripes.lineDashPattern, stripes.lineDashPhase) = (.butt, [4, 4], 3)
        tail.addSublayer(stripes)
        hinge(tail, at: CGPoint(x: 15, y: 17))

        for (x, isNear) in [(20.0, false), (37.0, false), (16.0, true), (33.0, true)] {
            let leg = CALayer()
            leg.addSublayer(shape(CGPath(roundedRect: CGRect(x: x, y: 1, width: 7, height: 13), cornerWidth: 3.5, cornerHeight: 3.5, transform: nil),
                                  fill: isNear ? Self.shade : Self.dark))
            hinge(leg, at: CGPoint(x: x + 3.5, y: 12))
            legs.append(leg)
        }
        let body = shape(CGPath(ellipseIn: CGRect(x: 11, y: 7, width: 35, height: 22), transform: nil), fill: Self.fur)

        // The logo, 1024 wide and with the vertical axis pointing down.
        var logo = CGAffineTransform(translationX: 24, y: 53).scaledBy(x: 0.0385, y: -0.0385)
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
        head.addSublayer(shape(face, fill: nil, width: 3.4))
        head.addSublayer(shape(face, fill: Self.light, stroke: Self.light))
        head.addSublayer(shape(mask, fill: Self.dark))
        head.addSublayer(shape(path { $0.addEllipse(in: CGRect(x: 450, y: 690, width: 124, height: 92)) }, fill: Self.dark, stroke: nil))
        for x in [396.0, 628] {
            let eye = CALayer()
            eye.addSublayer(shape(path { $0.addEllipse(in: CGRect(x: x - 46, y: 522, width: 92, height: 92)) }, fill: Self.light, stroke: nil))
            hinge(eye, at: point(x, 568).applying(logo))
            eyes.append(eye)
            head.addSublayer(eye)
        }
        hinge(head, at: CGPoint(x: 38, y: 22))

        for (index, size) in [7.0, 9, 11].enumerated() {
            let letter = CATextLayer()
            (letter.string, letter.fontSize, letter.contentsScale) = ("z", size, 2)
            (letter.foregroundColor, letter.shadowColor, letter.shadowOpacity) = (Self.light, Self.dark, 1)
            (letter.shadowRadius, letter.shadowOffset) = (1, .zero)
            letter.frame = CGRect(x: 14 + Double(index) * 5, y: 28 + Double(index) * 5, width: 10, height: 14)
            sleep.addSublayer(letter)
        }
        sleep.frame = layer.bounds
        sleep.isHidden = true
        // Not in the figure, which is mirrored to walk left.
        layer.addSublayer(sleep)
        ([tail] + legs.prefix(2) + [body] + legs.suffix(2) + [head]).forEach(figure.addSublayer)
    }

    func walk(from start: CGFloat, to end: CGFloat, duration: TimeInterval) {
        pose(at: end, isAsleep: false)
        figure.transform = CATransform3DMakeScale(end < start ? -1 : 1, 1, 1)
        let step = 0.24
        func swing(_ layer: CALayer, _ key: String, _ from: Double, _ to: Double, _ time: Double) {
            let swing = CABasicAnimation(keyPath: key)
            (swing.fromValue, swing.toValue, swing.duration) = (from, to, time)
            (swing.autoreverses, swing.repeatDuration) = (true, duration)
            swing.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
            layer.add(swing, forKey: key)
        }
        // Diagonal legs move together.
        for (leg, direction) in zip(legs, [-1.0, 1, 1, -1]) { swing(leg, "transform.rotation.z", -0.45 * direction, 0.45 * direction, step) }
        swing(tail, "transform.rotation.z", -0.12, 0.16, step * 2)
        swing(head, "transform.rotation.z", -0.04, 0.05, step)
        swing(figure, "position.y", figure.position.y, figure.position.y + 1.5, step / 2)
        let move = CABasicAnimation(keyPath: "position.x")
        (move.fromValue, move.toValue, move.duration) = (start, end, duration)
        layer.add(move, forKey: "walk")
    }

    func rest(at x: CGFloat, isAsleep: Bool) {
        pose(at: x, isAsleep: isAsleep)
        guard !isAsleep, !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion else { return }
        for eye in eyes {
            let blink = CAKeyframeAnimation(keyPath: "transform.scale.y")
            (blink.values, blink.keyTimes, blink.duration) = ([1, 1, 0.1, 1, 0.1, 1], [0, 0.7, 0.76, 0.82, 0.88, 1], 2)
            eye.add(blink, forKey: "blink")
        }
    }

    /// Standing still, or lying on the Dock with the eyes closed.
    private func pose(at x: CGFloat, isAsleep: Bool) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        ([layer, figure, head, tail] + legs + eyes).forEach { $0.removeAllAnimations() }
        layer.position = CGPoint(x: x, y: 0)
        // Lying down, the legs disappear under the edge of the window.
        figure.position = CGPoint(x: Self.size.width / 2, y: Self.size.height / 2 - (isAsleep ? 6 : 0))
        head.transform = CATransform3DMakeRotation(isAsleep ? -0.12 : 0, 0, 0, 1)
        eyes.forEach { $0.transform = CATransform3DMakeScale(1, isAsleep ? 0.15 : 1, 1) }
        sleep.isHidden = !isAsleep
        // Over her back, whichever way she faces.
        sleep.position.x = Self.size.width / 2 + (figure.transform.m11 < 0 ? 16 : 0)
        CATransaction.commit()
    }
}
