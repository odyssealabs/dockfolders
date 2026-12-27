import AppKit
import Observation

/// Les dossiers de l'utilisateur. Chaque modification est enregistrée aussitôt ;
/// le Dock, lui, ne change que sur demande, car il doit redémarrer.
@MainActor @Observable
final class Library {
    enum DockState { case absent, outdated, current }

    private(set) var folders: [FolderConfig] = []
    private(set) var busy: Set<UUID> = []
    var selection: UUID?
    var errorMessage: String?

    private var pinned: [UUID: URL] = [:]
    private var built: [UUID: FolderBuilder.Built] = [:]
    @ObservationIgnored private var items: [String: AppItem] = [:]

    private let file: URL
    private let builder: FolderBuilder
    private let dock: Dock

    init(root: URL, executable: URL, version: String, dock: Dock) {
        file = root.appending(path: "library.json")
        builder = FolderBuilder(root: root, executable: executable, version: version)
        self.dock = dock
        do {
            try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
            if FileManager.default.fileExists(atPath: file.path) {
                folders = try JSONDecoder().decode([FolderConfig].self, from: Data(contentsOf: file))
            }
        } catch {
            // On garde le fichier illisible de côté plutôt que de l'écraser au prochain enregistrement.
            try? FileManager.default.moveItem(at: file, to: root.appending(path: "library-illisible-\(Int(Date.now.timeIntervalSince1970)).json"))
            errorMessage = "La liste des dossiers n'a pas pu être lue. \(error.localizedDescription)"
        }
        selection = folders.first?.id
        refresh()
    }

    subscript(id: UUID) -> FolderConfig? { folders.first { $0.id == id } }

    func item(_ path: String) -> AppItem {
        if let item = items[path] { return item }
        let item = AppItem(path: path)
        items[path] = item
        return item
    }

    // MARK: Modifier

    func create() {
        let folder = FolderConfig(name: "Nouveau dossier", apps: [])
        folders.append(folder)
        selection = folder.id
        save()
    }

    func rename(_ id: UUID, to name: String) {
        edit(id) { $0.name = name }
    }

    func add(_ paths: [String], to id: UUID, at index: Int? = nil) {
        edit(id) { folder in
            let new = paths.filter { !folder.apps.contains($0) }
            folder.apps.insert(contentsOf: new, at: min(index ?? folder.apps.count, folder.apps.count))
        }
    }

    func remove(_ path: String, from id: UUID) {
        edit(id) { $0.apps.removeAll { $0 == path } }
    }

    /// Place `path` là où se trouve `target`.
    func move(_ path: String, to target: String, in id: UUID) {
        edit(id) { folder in
            guard let from = folder.apps.firstIndex(of: path), let to = folder.apps.firstIndex(of: target), from != to else { return }
            folder.apps.insert(folder.apps.remove(at: from), at: to)
        }
    }

    private func edit(_ id: UUID, _ change: (inout FolderConfig) -> Void) {
        guard let index = folders.firstIndex(where: { $0.id == id }) else { return }
        var folder = folders[index]
        change(&folder)
        guard folder != folders[index] else { return }
        folders[index] = folder
        save()
    }

    private func save() {
        do {
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .withoutEscapingSlashes]
            try encoder.encode(folders).write(to: file, options: .atomic)
        } catch {
            errorMessage = "Les dossiers n'ont pas pu être enregistrés. \(error.localizedDescription)"
        }
    }

    // MARK: Dock

    func dockState(_ folder: FolderConfig) -> DockState {
        guard let pinned = pinned[folder.id] else { return .absent }
        guard let built = built[folder.id], built.config == folder, built.version == builder.version,
              built.url.path == pinned.path else { return .outdated }
        return .current
    }

    /// Relit l'état réel : l'utilisateur peut retirer un dossier du Dock à la main.
    func refresh() {
        let entries = dock.read() ?? []
        pinned = [:]
        built = [:]
        for folder in folders {
            let directory = builder.directory(for: folder.id)
            pinned[folder.id] = entries.first { Dock.entry($0, isIn: directory) }.flatMap(Dock.url(of:))
            built[folder.id] = builder.built(folder.id)
        }
    }

    func publish(_ id: UUID) async {
        guard let folder = self[id], !busy.contains(id) else { return }
        busy.insert(id)
        defer { busy.remove(id) }
        do {
            let app = try await builder.build(folder)
            try dock.pin(app, label: folder.name, directory: builder.directory(for: id))
        } catch {
            errorMessage = error.localizedDescription
        }
        refresh()
    }

    func delete(_ id: UUID) async {
        guard let index = folders.firstIndex(where: { $0.id == id }), !busy.contains(id) else { return }
        busy.insert(id)
        defer { busy.remove(id) }
        do {
            try dock.unpin(directory: builder.directory(for: id))
            try await builder.remove(id)
        } catch {
            errorMessage = error.localizedDescription
            refresh()
            return
        }
        folders.removeAll { $0.id == id }
        if selection == id {
            selection = folders.isEmpty ? nil : folders[min(index, folders.count - 1)].id
        }
        save()
        refresh()
    }
}
