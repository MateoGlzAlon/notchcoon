import AppKit

/// Frames in AppKit screen coordinates (origin at the bottom left).
nonisolated struct NotchLayout: Equatable {
    let notch: CGRect
    let expanded: CGRect
    /// `expanded` plus the drawer card that hangs below it.
    let expandedWithDrawer: CGRect
    static let gap: CGFloat = 8
    static let baseWidth: CGFloat = 460
    /// With room for music, weather and clock side by side.
    static let wideWidth: CGFloat = 550
    let drawerHeight: CGFloat
    /// Of the part of a meeting's notice below the camera.
    let noticeHeight: CGFloat

    init?(screen: CGRect, topInset: CGFloat, left: CGRect?, right: CGRect?, scale: CGFloat = 1, isWide: Bool = false) {
        guard topInset > 0, let left, let right, right.minX > left.maxX else { return nil }
        notch = CGRect(x: left.maxX, y: screen.maxY - topInset, width: right.minX - left.maxX, height: topInset)
        // Four buttons and Coonie fit on each side, also when a scaled display makes the notch wider.
        let width = max((isWide ? Self.wideWidth : Self.baseWidth) * scale, notch.width + 2 * 172)
        let size = CGSize(width: width, height: topInset + 136 * scale)
        expanded = CGRect(x: notch.midX - size.width / 2, y: screen.maxY - size.height, width: size.width, height: size.height)
        drawerHeight = 210 * scale
        noticeHeight = 104 * scale
        let extra = Self.gap + drawerHeight
        expandedWithDrawer = CGRect(x: expanded.minX, y: expanded.minY - extra, width: size.width, height: size.height + extra)
    }

    /// The notch plus a strip on each side: the camera hides everything drawn in the middle.
    /// The notice of a meeting is as wide as the open panel and hangs below the camera, whatever the strips show.
    func closed(sideWidth: CGFloat, showsNotice: Bool = false) -> CGRect {
        guard showsNotice else { return notch.insetBy(dx: -sideWidth, dy: 0) }
        return CGRect(x: expanded.minX, y: notch.minY - noticeHeight, width: expanded.width, height: notch.height + noticeHeight)
    }

    /// Room for the light around the notice, on the sides and below.
    static let glowMargin: CGFloat = 40
    var noticeGlow: CGRect {
        let notice = closed(sideWidth: 0, showsNotice: true)
        return CGRect(x: notice.minX - Self.glowMargin, y: notice.minY - Self.glowMargin,
                      width: notice.width + 2 * Self.glowMargin, height: notice.height + Self.glowMargin)
    }

    /// Width of each strip while music plays or a quiet notice shows. Always the same, so the notch never resizes between songs:
    /// text that does not fit ends in an ellipsis, and the open panel has more room for it.
    static let nowPlayingWidth: CGFloat = 160
    /// Width of each strip with only a timer.
    static let timerWidth: CGFloat = 70

    /// The pointer rests exactly on the top edge of the screen, which `CGRect.contains` excludes.
    static func contains(_ point: CGPoint, in rect: CGRect) -> Bool {
        CGRect(x: rect.minX, y: rect.minY, width: rect.width, height: rect.height + 1).contains(point)
    }
}
