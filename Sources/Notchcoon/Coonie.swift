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

/// Drawn facing right, on two legs. Core Animation moves her, so she costs the app no work per frame.
final class Raccoon {
    static let size = CGSize(width: 68, height: 76)
    let layer = CALayer()
    private let figure = CALayer(), head = CALayer(), tail = CALayer(), sleep = CALayer()
    private let openEyes = CALayer(), closedEyes = CALayer()
    /// The far one first.
    private var legs: [CALayer] = [], arms: [CALayer] = []

    private static let fur = CGColor(srgbRed: 0.60, green: 0.63, blue: 0.74, alpha: 1)
    private static let shade = CGColor(srgbRed: 0.45, green: 0.47, blue: 0.59, alpha: 1)
    private static let light = CGColor(srgbRed: 0.98, green: 0.97, blue: 0.98, alpha: 1)
    private static let dark = CGColor(srgbRed: 0.16, green: 0.15, blue: 0.22, alpha: 1)
    private static let pink = CGColor(srgbRed: 1, green: 0.62, blue: 0.68, alpha: 1)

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
        let body = CALayer()
        body.addSublayer(shape(oval(34, 19, 25, 23), fill: Self.fur))
        body.addSublayer(shape(oval(36, 17, 15, 16), fill: Self.light, stroke: nil))

        for (x, tilt) in [(19.0, 0.45), (49, -0.45)] {
            head.addSublayer(shape(oval(x, 57, 12, 15, tilt: tilt), fill: Self.fur))
            head.addSublayer(shape(oval(x, 56.5, 6, 9, tilt: tilt), fill: Self.pink, stroke: nil))
        }
        head.addSublayer(shape(oval(34, 43, 44, 32), fill: Self.fur))
        head.addSublayer(shape(line((34, 57.5), (33, 54), (34.5, 50)), fill: nil, width: 3))
        for (x, tilt) in [(25.5, 0.45), (44.5, -0.45)] { head.addSublayer(shape(oval(x, 44, 19, 16, tilt: tilt), fill: Self.light, stroke: nil)) }
        for (x, tilt) in [(25.0, 0.45), (45, -0.45)] { head.addSublayer(shape(oval(x, 42.5, 16.5, 12.5, tilt: tilt), fill: Self.dark, stroke: nil)) }
        head.addSublayer(shape(oval(35.5, 34.5, 18, 12), fill: Self.light, stroke: nil))
        for x in [18.0, 51.5] { head.addSublayer(shape(oval(x, 34.5, 6, 3.5), fill: Self.pink, stroke: nil)) }
        head.addSublayer(shape(oval(36, 38, 6.5, 4.5), fill: Self.dark, stroke: nil))
        head.addSublayer(shape(line((31.5, 34), (33.5, 31), (36, 34), (38.5, 31), (40.5, 34)), fill: nil, width: 1.3))
        for x in [27.0, 44] {
            openEyes.addSublayer(shape(oval(x, 43, 9, 10), fill: Self.light, stroke: nil))
            openEyes.addSublayer(shape(oval(x + 1, 42.7, 5.6, 7), fill: Self.dark, stroke: nil))
            openEyes.addSublayer(shape(oval(x + 2, 44.6, 2.2, 2.2), fill: Self.light, stroke: nil))
            closedEyes.addSublayer(shape(line((x - 3.5, 43), (x, 39.5), (x + 3.5, 43)), fill: nil, stroke: Self.light, width: 1.6))
        }
        hinge(openEyes, x: 35.5, y: 43)
        [openEyes, closedEyes].forEach(head.addSublayer)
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
        ([tail, body, head] + arms).forEach { $0.position.y += 8 }
        [tail, arms[0], legs[0], legs[1], body, head, arms[1]].forEach(figure.addSublayer)
    }

    func walk(from start: CGFloat, to end: CGFloat, duration: TimeInterval) {
        pose(at: end, isAsleep: false)
        figure.transform = CATransform3DMakeScale(end < start ? -1 : 1, 1, 1)
        let step = 0.26
        for (index, direction) in [1.0, -1].enumerated() {
            swing(legs[index], -0.55 * direction, 0.55 * direction, step, for: duration)
            // Each arm goes against the leg of its side.
            swing(arms[index], 0.7 * direction, -0.7 * direction, step, for: duration)
        }
        swing(tail, -0.15, 0.15, step * 2, for: duration)
        // Waddles, with a hop on every step.
        swing(head, -0.07, 0.07, step, for: duration)
        swing(figure, -0.05, 0.05, step, for: duration)
        swing(figure, 0, 3, step / 2, for: duration, "position.y")
        let move = CABasicAnimation(keyPath: "position.x")
        (move.fromValue, move.toValue, move.duration) = (start, end, duration)
        layer.add(move, forKey: "walk")
    }

    func rest(at x: CGFloat, isAsleep: Bool) {
        pose(at: x, isAsleep: isAsleep)
        guard !isAsleep, !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion else { return }
        let blink = CAKeyframeAnimation(keyPath: "transform.scale.y")
        (blink.values, blink.keyTimes, blink.duration) = ([1, 1, 0.1, 1, 0.1, 1], [0, 0.7, 0.76, 0.82, 0.88, 1], 2)
        openEyes.add(blink, forKey: "blink")
        // Sometimes she says hello.
        guard Bool.random() else { return }
        let wave = CAKeyframeAnimation(keyPath: "transform.rotation.z")
        (wave.values, wave.duration) = ([0, -2, -1.4, -2, -1.4, -2, 0], 1.8)
        arms[1].add(wave, forKey: "wave")
    }

    private func swing(_ part: CALayer, _ from: Double, _ to: Double, _ time: Double, for duration: Double, _ key: String = "transform.rotation.z") {
        let swing = CABasicAnimation(keyPath: key)
        (swing.fromValue, swing.toValue, swing.duration) = (from, to, time)
        (swing.autoreverses, swing.repeatDuration) = (true, duration)
        swing.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        part.add(swing, forKey: key)
    }

    /// Standing still, or sitting on the Dock with the eyes closed.
    private func pose(at x: CGFloat, isAsleep: Bool) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        ([layer, figure, head, tail, openEyes] + legs + arms).forEach { $0.removeAllAnimations() }
        layer.position = CGPoint(x: x, y: 0)
        // Sitting, the legs disappear under the edge of the window.
        figure.position.y = isAsleep ? -15 : 0
        head.transform = CATransform3DMakeRotation(isAsleep ? -0.12 : 0, 0, 0, 1)
        openEyes.isHidden = isAsleep
        closedEyes.isHidden = !isAsleep
        sleep.isHidden = !isAsleep
        CATransaction.commit()
    }
}
