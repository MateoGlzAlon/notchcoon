import AppKit

/// Frames in AppKit screen coordinates (origin at the bottom left).
nonisolated struct NotchLayout: Equatable {
    let notch: CGRect
    let expanded: CGRect
    /// `expanded` plus the clipboard card that hangs below it.
    let expandedWithClipboard: CGRect
    static let gap: CGFloat = 8
    static let baseWidth: CGFloat = 460
    let clipboardHeight: CGFloat

    init?(screen: CGRect, topInset: CGFloat, left: CGRect?, right: CGRect?, scale: CGFloat = 1) {
        guard topInset > 0, let left, let right, right.minX > left.maxX else { return nil }
        notch = CGRect(x: left.maxX, y: screen.maxY - topInset, width: right.minX - left.maxX, height: topInset)
        let size = CGSize(width: Self.baseWidth * scale, height: topInset + 136 * scale)
        expanded = CGRect(x: notch.midX - size.width / 2, y: screen.maxY - size.height, width: size.width, height: size.height)
        clipboardHeight = 210 * scale
        let extra = Self.gap + clipboardHeight
        expandedWithClipboard = CGRect(x: expanded.minX, y: expanded.minY - extra, width: size.width, height: size.height + extra)
    }

    /// The notch plus a strip on each side: the camera hides everything drawn in the middle.
    func closed(sideWidth: CGFloat) -> CGRect { notch.insetBy(dx: -sideWidth, dy: 0) }

    @MainActor static let titleFont = NSFont.systemFont(ofSize: 11, weight: .semibold)
    @MainActor static let artistFont = NSFont.systemFont(ofSize: 11)

    /// Both strips are equally wide, so the notch stays centered. Very long titles are cut, to leave room for the menus.
    @MainActor static func sideWidth(title: String, artist: String) -> CGFloat {
        func width(_ text: String, _ font: NSFont) -> CGFloat { (text as NSString).size(withAttributes: [.font: font]).width }
        let left = 22 + width(title, titleFont)
        let right = 18 + width(artist, artistFont)
        // Outer margin 9, spacing 7, camera clearance 8, and 2 for rounding.
        return min(max(left, right).rounded(.up) + 26, 190)
    }

    /// The pointer rests exactly on the top edge of the screen, which `CGRect.contains` excludes.
    static func contains(_ point: CGPoint, in rect: CGRect) -> Bool {
        CGRect(x: rect.minX, y: rect.minY, width: rect.width, height: rect.height + 1).contains(point)
    }
}
