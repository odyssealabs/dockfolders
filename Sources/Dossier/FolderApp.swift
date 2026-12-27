import AppKit

/// Le comportement d'un dossier du Dock : un clic l'ouvre, un autre le referme.
@MainActor
final class FolderAppDelegate: NSObject, NSApplicationDelegate {
    private let panel: FolderPanel

    init(folder: Folder) {
        panel = FolderPanel(folder: folder)
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSWorkspace.shared.notificationCenter.addObserver(
            self, selector: #selector(otherAppDidActivate), name: NSWorkspace.didActivateApplicationNotification, object: nil
        )
        panel.open()
    }

    /// Au premier lancement, macOS n'active pas toujours l'app, même si `NSApp.isActive` dit le contraire :
    /// `applicationDidResignActive` ne viendrait alors jamais, et le dossier resterait ouvert.
    @objc private func otherAppDidActivate(_ notification: Notification) {
        let app = notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
        if app != .current { panel.close() }
    }

    /// Clic sur l'icône du Dock alors que l'app tourne déjà.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        if panel.isOpen { panel.dismiss() } else { panel.open() }
        return false
    }

    /// Clic sur une autre app ou une autre icône du Dock.
    func applicationDidResignActive(_ notification: Notification) {
        panel.close()
    }
}
