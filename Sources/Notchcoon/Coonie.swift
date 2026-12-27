import AppKit

/// Coonie, the raccoon that walks inside the Dock, in front of its icons.
final class Coonie {
    private var window: NSWindow?
    private var task: Task<Void, Never>?
    private let raccoon = Raccoon()
    /// In screen coordinates, so he stays where he is when the Dock changes.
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
            let range = track.minX...(track.maxX - track.height * Raccoon.size.width / Raccoon.size.height)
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
            try? await Task.sleep(for: .seconds(isTired ? .random(in: 20...40) : Double.random(in: 3...Raccoon.longestRest)))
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
        raccoon.setHeight(track.height)
        window.orderFrontRegardless()
        return track
    }

    private func makeWindow() -> NSWindow {
        let window = NSPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        // In front of the Dock, whose magnified icons would cover him.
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

/// Where he walks.
nonisolated enum DockTrack {
    /// macOS does not tell how wide the Dock is without the Accessibility permission. Its icons without the gaps
    /// between them are a bit less, so he never walks past its ends.
    static func frame(screen: CGRect, visible: CGRect, icons: Int, iconSize: CGFloat) -> CGRect {
        let dockHeight = visible.minY - screen.minY
        // As tall as an icon and at the same height. Hidden or on a side, the Dock takes no room: then on the edge of the screen.
        let isBelow = dockHeight > iconSize / 2
        let height = isBelow ? min(iconSize, dockHeight * 0.8) : iconSize
        let width = min(max(CGFloat(icons) * iconSize, 200), screen.width - 40)
        return CGRect(x: screen.midX - width / 2, y: screen.minY + (isBelow ? (dockHeight - height) / 2 : 0), width: width, height: height).integral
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
        return frame(screen: screen.frame, visible: screen.visibleFrame, icons: icons, iconSize: size)
    }
}

/// Drawn facing right, on two legs and with the face of the logo. Core Animation moves him, so he costs the app no work per frame.
final class Raccoon {
    static let size = CGSize(width: 68, height: 76)
    /// In seconds, awake.
    static let longestRest = 9.0
    let layer = CALayer()
    private let figure = CALayer(), head = CALayer(), tail = CALayer(), tie = CALayer(), sleep = CALayer()
    private let eyes = CALayer(), pupils = CALayer()
    /// The far one first.
    private var legs: [CALayer] = [], arms: [CALayer] = []

    private static let fur = CGColor(srgbRed: 0.60, green: 0.63, blue: 0.74, alpha: 1)
    private static let shade = CGColor(srgbRed: 0.45, green: 0.47, blue: 0.59, alpha: 1)
    private static let light = CGColor(srgbRed: 0.98, green: 0.97, blue: 0.98, alpha: 1)
    private static let red = CGColor(srgbRed: 0.90, green: 0.22, blue: 0.27, alpha: 1)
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
        swing(tie, -0.16, 0.16, step, for: duration)
        // Waddles, with a hop on every step.
        swing(head, -0.07, 0.07, step, for: duration)
        swing(figure, -0.05, 0.05, step, for: duration)
        swing(figure, 0, 3, step / 2, for: duration, "position.y")
        blink(for: duration)
        let move = CABasicAnimation(keyPath: "position.x")
        (move.fromValue, move.toValue, move.duration) = (start, end, duration)
        layer.add(move, forKey: "walk")
    }

    func rest(at x: CGFloat, isAsleep: Bool) {
        pose(at: x, isAsleep: isAsleep)
        guard !isAsleep, !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion else { return }
        blink(for: Self.longestRest)
        // Looks behind, ahead and up, and stays a while on each.
        let glance = CAKeyframeAnimation(keyPath: "position")
        glance.values = [(0, 0), (0, 0), (-2, 0), (-2, 0), (0.4, 0.8), (0.4, 0.8), (-1.4, -0.6), (-1.4, -0.6), (0, 0), (0, 0)].map { CGPoint(x: $0.0, y: $0.1) }
        glance.keyTimes = [0, 0.12, 0.14, 0.34, 0.36, 0.6, 0.62, 0.84, 0.86, 1]
        glance.duration = Self.longestRest
        pupils.add(glance, forKey: "glance")
        // Sometimes he says hello.
        guard Bool.random() else { return }
        let wave = CAKeyframeAnimation(keyPath: "transform.rotation.z")
        (wave.values, wave.duration) = ([0, -2, -1.4, -2, -1.4, -2, 0], 1.8)
        arms[1].add(wave, forKey: "wave")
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
        ([layer, figure, head, tail, tie, eyes, pupils] + legs + arms).forEach { $0.removeAllAnimations() }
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
