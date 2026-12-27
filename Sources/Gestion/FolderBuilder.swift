import AppKit

/// Fabrique la mini-app d'un dossier : `<racine>/Apps/<id>/<nom>.app`.
/// Le répertoire porte l'identifiant, donc le dossier garde sa place même renommé.
@MainActor
struct FolderBuilder {
    enum Failure: LocalizedError {
        case signing(String)
        case icon

        var errorDescription: String? {
            switch self {
            case .signing(let output): "La signature de l'app du dossier a échoué. \(output)"
            case .icon: "L'icône du dossier n'a pas pu être créée."
            }
        }
    }

    /// Ce qui a été fabriqué la dernière fois, pour savoir si le Dock est à jour.
    struct Built: Equatable {
        let config: FolderConfig
        let url: URL
        let version: String
    }

    let root: URL
    let executable: URL
    let version: String

    func directory(for id: UUID) -> URL {
        root.appending(path: "Apps/\(id.uuidString)", directoryHint: .isDirectory)
    }

    func built(_ id: UUID) -> Built? {
        let contents = try? FileManager.default.contentsOfDirectory(at: directory(for: id), includingPropertiesForKeys: nil)
        guard let app = contents?.first(where: { $0.pathExtension == "app" }),
              let data = try? Data(contentsOf: app.appending(path: "Contents/Resources/folder.json")),
              let config = try? JSONDecoder().decode(FolderConfig.self, from: data),
              let info = NSDictionary(contentsOf: app.appending(path: "Contents/Info.plist"))
        else { return nil }
        return Built(config: config, url: app, version: info["CFBundleVersion"] as? String ?? "")
    }

    func build(_ config: FolderConfig) async throws -> URL {
        let files = FileManager.default
        let staging = root.appending(path: "Apps/.\(config.id.uuidString)", directoryHint: .isDirectory)
        try? files.removeItem(at: staging)
        defer { try? files.removeItem(at: staging) }

        let bundleName = Self.fileName(for: config.name) + ".app"
        let bundle = staging.appending(path: bundleName, directoryHint: .isDirectory)
        try files.createDirectory(at: bundle.appending(path: "Contents/MacOS"), withIntermediateDirectories: true)
        try files.createDirectory(at: bundle.appending(path: "Contents/Resources"), withIntermediateDirectories: true)
        // Écrit un nouveau fichier au lieu d'une copie : une app téléchargée garde un attribut de
        // quarantaine, qui passerait au dossier et le ferait bloquer par macOS à chaque création.
        let binary = bundle.appending(path: "Contents/MacOS/DockFolder")
        try Data(contentsOf: executable).write(to: binary)
        try files.setAttributes([.posixPermissions: 0o755], ofItemAtPath: binary.path)
        try JSONEncoder().encode(config).write(to: bundle.appending(path: "Contents/Resources/folder.json"))
        try PropertyListSerialization.data(fromPropertyList: infoPlist(for: config), format: .xml, options: 0)
            .write(to: bundle.appending(path: "Contents/Info.plist"))
        try await sign(bundle)

        // Tout est prêt : on remplace l'ancienne version d'un coup.
        await quitRunningFolder(config.id)
        let directory = directory(for: config.id)
        try? files.removeItem(at: directory)
        try files.moveItem(at: staging, to: directory)

        // macOS pose une plaque grise sous les icônes translucides fournies par le bundle.
        // Une icône personnalisée y échappe ; elle doit être posée après la signature.
        let app = directory.appending(path: bundleName, directoryHint: .isDirectory)
        guard NSWorkspace.shared.setIcon(FolderTile.icon(for: Folder(config).apps), forFile: app.path) else {
            throw Failure.icon
        }
        LSRegisterURL(app as CFURL, true)
        return app
    }

    func remove(_ id: UUID) async throws {
        await quitRunningFolder(id)
        let directory = directory(for: id)
        if FileManager.default.fileExists(atPath: directory.path) {
            try FileManager.default.removeItem(at: directory)
        }
    }

    /// Nom de fichier sûr. Le Finder affiche « : » comme « / », donc « A/B » reste lisible.
    static func fileName(for name: String) -> String {
        var file = name.replacingOccurrences(of: "/", with: ":").filter { !$0.isNewline }
        while file.hasPrefix(".") { file.removeFirst() }   // sinon le fichier serait caché
        file = String(file.prefix(60)).trimmingCharacters(in: .whitespaces)
        return file.isEmpty ? "Dossier" : file
    }

    private func bundleIdentifier(for id: UUID) -> String {
        "local.dockfolders.folder.\(id.uuidString.lowercased())"
    }

    private func infoPlist(for config: FolderConfig) -> [String: Any] {
        [
            "CFBundleIdentifier": bundleIdentifier(for: config.id),
            "CFBundleName": config.name,
            "CFBundleDisplayName": config.name,
            "CFBundleExecutable": "DockFolder",
            "CFBundlePackageType": "APPL",
            "CFBundleShortVersionString": version,
            "CFBundleVersion": version,
            "CFBundleDevelopmentRegion": "fr",
            "CFBundleAllowMixedLocalizations": true,
            "LSMinimumSystemVersion": "26.0",
            "LSUIElement": true,    // ni Cmd+Tab, ni point sous l'icône
            "NSHighResolutionCapable": true,
        ]
    }

    private func sign(_ bundle: URL) async throws {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/codesign")
        process.arguments = ["--force", "--sign", "-", bundle.path]
        let output = Pipe()
        process.standardError = output
        process.standardOutput = FileHandle.nullDevice
        let status = try await withCheckedThrowingContinuation { (done: CheckedContinuation<Int32, Error>) in
            process.terminationHandler = { done.resume(returning: $0.terminationStatus) }
            do { try process.run() } catch {
                process.terminationHandler = nil
                done.resume(throwing: error)
            }
        }
        guard status == 0 else {
            let data = (try? output.fileHandleForReading.readToEnd()) ?? Data()
            throw Failure.signing(String(decoding: data, as: UTF8.self))
        }
    }

    private func quitRunningFolder(_ id: UUID) async {
        func running() -> [NSRunningApplication] {
            NSRunningApplication.runningApplications(withBundleIdentifier: bundleIdentifier(for: id))
        }
        running().forEach { $0.terminate() }
        for _ in 0..<20 where !running().isEmpty {
            try? await Task.sleep(for: .milliseconds(50))
        }
        running().forEach { $0.forceTerminate() }
    }
}
