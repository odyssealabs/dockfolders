import SwiftUI

struct ManagerApp: App {
    @State private var library: Library

    init() {
        let root = URL.applicationSupportDirectory.appending(path: "DockFolders", directoryHint: .isDirectory)
        _library = State(initialValue: Library(
            root: root,
            executable: Bundle.main.executableURL!,
            version: Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "",
            dock: .live(backup: root.appending(path: "dock-precedent.plist"))
        ))
    }

    var body: some Scene {
        Window("DockFolders", id: "main") {
            ManagerView(library: library)
        }
        .defaultSize(width: 720, height: 600)
        .commands {
            CommandGroup(replacing: .newItem) {
                Button("Nouveau dossier") { library.create() }
                    .keyboardShortcut("n")
            }
        }
    }
}
