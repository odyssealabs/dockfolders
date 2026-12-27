import AppKit
import SwiftUI

@MainActor @Observable
final class PanelState {
    var isOpen = false
    var reduceMotion = false
}

/// Fenêtre transparente qui couvre l'écran, juste sous le Dock : le panneau semble en sortir,
/// et un clic n'importe où à côté le referme.
@MainActor
final class FolderPanel {
    private final class Window: NSPanel {
        var onCancel: () -> Void = {}
        override var canBecomeKey: Bool { true }
        override func cancelOperation(_ sender: Any?) { onCancel() }    // Échap
    }

    private let folder: Folder
    private let state = PanelState()
    private var window: Window?

    var isOpen: Bool { state.isOpen }

    init(folder: Folder) {
        self.folder = folder
    }

    func open() {
        guard !state.isOpen else { return }
        let anchor = DockAnchor.current()
        state.reduceMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion

        NSApp.unhide(nil)
        NSApp.activate()
        window?.orderOut(nil)   // une fermeture était peut-être encore en cours
        let window = makeWindow(on: anchor)
        self.window = window
        window.makeKeyAndOrderFront(nil)

        // Un tour de boucle pour que l'état fermé soit affiché avant d'animer.
        DispatchQueue.main.async { [state] in
            withAnimation(state.reduceMotion ? .easeOut(duration: 0.15) : .spring(duration: 0.42, bounce: 0.18)) {
                state.isOpen = true
            }
        }
    }

    func close(completion: @escaping () -> Void = {}) {
        guard state.isOpen, let closing = window else { return }
        withAnimation(.easeInOut(duration: state.reduceMotion ? 0.12 : 0.24)) {
            state.isOpen = false
        } completion: { [weak self] in
            // Rouvert entre-temps : cette fenêtre a déjà été remplacée.
            guard let self, self.window === closing, !self.state.isOpen else { return }
            closing.orderOut(nil)
            self.window = nil
            completion()
        }
    }

    private func makeWindow(on anchor: DockAnchor) -> Window {
        let window = Window(
            contentRect: anchor.screen.frame,
            styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false
        )
        window.level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.dockWindow)) - 1)
        window.isOpaque = false
        window.backgroundColor = .clear
        window.hasShadow = false
        window.ignoresMouseEvents = false
        window.hidesOnDeactivate = false
        window.isReleasedWhenClosed = false
        window.animationBehavior = .none
        window.collectionBehavior = [.moveToActiveSpace, .fullScreenAuxiliary, .ignoresCycle]
        window.title = folder.name
        window.onCancel = { [weak self] in self?.dismiss() }

        let view = FolderView(
            folder: folder,
            layout: PanelLayout(anchor: anchor, appCount: folder.apps.count),
            state: state,
            onLaunch: { [weak self] in self?.launch($0) },
            onDismiss: { [weak self] in self?.dismiss() }
        )
        window.contentView = NSHostingView(rootView: view)
        window.setFrame(anchor.screen.frame, display: false)
        return window
    }

    /// Ferme et rend la main à l'app qui était devant.
    func dismiss() {
        close { NSApp.hide(nil) }
    }

    private func launch(_ app: AppItem) {
        close()
        NSWorkspace.shared.openApplication(at: URL(fileURLWithPath: app.path), configuration: .init()) { _, error in
            if let error { NSLog("Impossible d'ouvrir %@ : %@", app.name, error.localizedDescription) }
        }
    }
}
