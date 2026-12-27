import AppKit

@main
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let controller = NotchController()

    static func main() {
        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.delegate = delegate
        app.mainMenu = editMenu()
        withExtendedLifetime(delegate) { app.run() }
    }

    /// Never visible, but without it ⌘V and the other editing keys do nothing in the settings.
    private static func editMenu() -> NSMenu {
        let edit = NSMenu(title: "Edit")
        edit.addItem(withTitle: "Cut", action: #selector(NSText.cut), keyEquivalent: "x")
        edit.addItem(withTitle: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        edit.addItem(withTitle: "Paste", action: #selector(NSText.paste), keyEquivalent: "v")
        edit.addItem(withTitle: "Select All", action: #selector(NSText.selectAll), keyEquivalent: "a")
        let menu = NSMenu()
        menu.addItem(withTitle: "Edit", action: nil, keyEquivalent: "").submenu = edit
        return menu
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        controller.start()
        LoginItem.turnOnAtFirstLaunch()
    }

    /// Opening the app again (Spotlight, Finder) toggles the panel without the mouse.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        controller.togglePanel()
        // macOS activated Notchcoon: hiding it gives the focus back to the app in use, where ⌘V has to land.
        sender.hide(nil)
        return false
    }

    func applicationWillTerminate(_ notification: Notification) { controller.clipboard.clearPastedPassword() }
}
