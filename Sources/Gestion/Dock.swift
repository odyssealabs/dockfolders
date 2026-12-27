import AppKit

/// Accès aux apps épinglées du Dock. Il n'existe pas d'API publique : on modifie les réglages
/// de `com.apple.dock`, puis on relance le Dock pour qu'il les relise.
@MainActor
struct Dock {
    typealias Entry = [String: Any]

    enum Failure: LocalizedError {
        case unreadable, unwritable

        var errorDescription: String? {
            switch self {
            case .unreadable: "Les réglages du Dock sont illisibles. Rien n'a été modifié."
            case .unwritable: "Les réglages du Dock n'ont pas pu être enregistrés."
            }
        }
    }

    /// `nil` si la liste est absente : l'écrire effacerait alors les apps par défaut.
    var read: @MainActor () -> [Entry]?
    var write: @MainActor ([Entry]) throws -> Void

    /// Épingle `app`, ou met à jour l'entrée existante du même répertoire sans la déplacer.
    func pin(_ app: URL, label: String, directory: URL) throws {
        guard var entries = read() else { throw Failure.unreadable }
        let entry: Entry = [
            "tile-type": "file-tile",
            "tile-data": [
                "file-label": label,
                "file-type": 41,
                "file-data": ["_CFURLString": app.absoluteString, "_CFURLStringType": 15],
            ] as [String: Any],
        ]
        if let index = entries.firstIndex(where: { Self.entry($0, isIn: directory) }) {
            entries[index] = entry
        } else {
            entries.append(entry)
        }
        try write(entries)
    }

    /// Ne touche pas au Dock si le dossier n'y est pas.
    func unpin(directory: URL) throws {
        guard let entries = read() else { throw Failure.unreadable }
        let kept = entries.filter { !Self.entry($0, isIn: directory) }
        if kept.count != entries.count { try write(kept) }
    }

    static func url(of entry: Entry) -> URL? {
        let data = (entry["tile-data"] as? Entry)?["file-data"] as? Entry
        return (data?["_CFURLString"] as? String).flatMap(URL.init(string:))
    }

    static func entry(_ entry: Entry, isIn directory: URL) -> Bool {
        url(of: entry)?.path.hasPrefix(directory.path + "/") ?? false
    }
}

extension Dock {
    /// Le vrai Dock. L'état précédent est gardé dans `backup` avant chaque modification.
    static func live(
        domain: String = "com.apple.dock", backup: URL, relaunch: @escaping @MainActor () throws -> Void = relaunchDock
    ) -> Dock {
        let domain = domain as CFString, key = "persistent-apps" as CFString
        return Dock(
            read: {
                CFPreferencesAppSynchronize(domain)
                return CFPreferencesCopyAppValue(key, domain) as? [Entry]
            },
            write: { entries in
                if let current = CFPreferencesCopyAppValue(key, domain) {
                    try PropertyListSerialization.data(fromPropertyList: current, format: .xml, options: 0).write(to: backup)
                }
                CFPreferencesSetAppValue(key, entries as CFArray, domain)
                guard CFPreferencesAppSynchronize(domain) else { throw Failure.unwritable }
                try relaunch()
            }
        )
    }

    /// macOS relance le Dock aussitôt après l'avoir quitté.
    static func relaunchDock() throws {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/killall")
        process.arguments = ["Dock"]
        try process.run()
    }
}
