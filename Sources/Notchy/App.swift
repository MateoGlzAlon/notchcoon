import AppKit

@main
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let controller = NotchController()

    static func main() {
        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.delegate = delegate
        withExtendedLifetime(delegate) { app.run() }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        controller.start()
        LoginItem.turnOnAtFirstLaunch()
    }

    /// Opening the app again (Spotlight, Finder) toggles the panel without the mouse.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        controller.isOpen ? controller.close() : controller.open()
        return false
    }
}
