import AppKit

@main
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let controller = NotchController()

    static func main() {
        // Before anything reads the settings.
        UserDefaults.standard.moveIn(UserDefaults.standard.persistentDomain(forName: "dev.notchy.app") ?? [:])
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

extension UserDefaults {
    /// Version 0.1.0 had another identifier, and macOS keeps the settings and the to-dos by identifier. Only once, and what is already here wins.
    func moveIn(_ old: [String: Any]) {
        guard !bool(forKey: "movedFromNotchy") else { return }
        // To open at login belongs to the identifier too, so it has to be set up again.
        for (key, value) in old where key != "loginItemWasSetUp" && object(forKey: key) == nil { set(value, forKey: key) }
        set(true, forKey: "movedFromNotchy")
    }
}
