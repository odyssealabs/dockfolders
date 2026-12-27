import AppKit

/// Ce qui définit un dossier : enregistré par l'app de gestion, et copié dans chaque dossier du Dock.
struct FolderConfig: Codable, Identifiable, Hashable {
    var id = UUID()
    var name: String
    var apps: [String]
}

/// Une app d'un dossier, prête à afficher.
struct AppItem: Identifiable {
    let path: String
    let name: String
    let icon: NSImage
    let isInstalled: Bool
    var id: String { path }

    init(path: String) {
        self.path = path
        name = Self.displayName(atPath: path)
        icon = Self.rasterizedIcon(atPath: path, pixels: 512)
        isInstalled = FileManager.default.fileExists(atPath: path)
    }

    static func displayName(atPath path: String) -> String {
        let name = FileManager.default.displayName(atPath: path)
        return name.hasSuffix(".app") ? String(name.dropLast(4)) : name
    }

    /// L'icône système est multi-résolution et annonce 32 pt : on la fige en grand
    /// pour qu'elle reste nette pendant tout le zoom.
    private static func rasterizedIcon(atPath path: String, pixels: Int) -> NSImage {
        let source = NSWorkspace.shared.icon(forFile: path)
        let rep = NSBitmapImageRep.canvas(pixels: pixels) { source.draw(in: $0) }
        let image = NSImage(size: rep.size)
        image.addRepresentation(rep)
        return image
    }
}

/// Un dossier et ses apps installées. Les apps introuvables sont ignorées,
/// pour qu'une désinstallation ne casse pas le dossier.
struct Folder {
    let name: String
    let apps: [AppItem]

    init(_ config: FolderConfig) {
        name = config.name
        apps = config.apps.map(AppItem.init).filter(\.isInstalled)
    }
}

extension NSBitmapImageRep {
    /// Dessine dans un bitmap carré transparent de `pixels` px de côté.
    static func canvas(pixels: Int, draw: (NSRect) -> Void) -> NSBitmapImageRep {
        let rep = NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels,
            bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
            colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
        )!
        NSGraphicsContext.saveGraphicsState()
        defer { NSGraphicsContext.restoreGraphicsState() }
        let context = NSGraphicsContext(bitmapImageRep: rep)!
        context.imageInterpolation = .high
        NSGraphicsContext.current = context
        draw(NSRect(x: 0, y: 0, width: pixels, height: pixels))
        return rep
    }
}
