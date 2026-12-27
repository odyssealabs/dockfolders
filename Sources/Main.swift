import AppKit

/// Un seul exécutable pour deux rôles : avec un `folder.json` dans ses ressources, l'app est
/// un dossier du Dock ; sans lui, c'est l'app de gestion, qui se copie pour créer les dossiers.
@main
enum Main {
    @MainActor static func main() throws {
        guard let url = Bundle.main.url(forResource: "folder", withExtension: "json") else {
            ManagerApp.main()
            return
        }
        let config = try JSONDecoder().decode(FolderConfig.self, from: Data(contentsOf: url))
        let delegate = FolderAppDelegate(folder: Folder(config))
        NSApplication.shared.delegate = delegate
        withExtendedLifetime(delegate) { NSApp.run() }
    }
}
