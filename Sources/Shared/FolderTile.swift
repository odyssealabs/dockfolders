import AppKit

/// L'icône du dossier : une plaque translucide et les miniatures des apps en grille 3 × 3.
/// Toutes les proportions sont relatives au côté de l'icône ; le panneau réutilise les mêmes
/// pour que l'animation parte exactement de ce que montre le Dock.
enum FolderTile {
    static let columns = 3
    static let maxApps = columns * columns

    /// Gabarit des icônes macOS : une plaque de 824 px dans un canevas de 1024 px.
    static let plateScale: CGFloat = 824.0 / 1024.0
    static let cornerRatio: CGFloat = 0.26          // du côté de la plaque
    private static let gridInset: CGFloat = 0.12    // du côté de la plaque
    private static let gap: CGFloat = 0.055         // du côté de la plaque

    static func plate(in canvas: CGRect) -> CGRect {
        let inset = canvas.width * (1 - plateScale) / 2
        return canvas.insetBy(dx: inset, dy: inset)
    }

    /// Cadre de la miniature `index` dans la plaque, origine en haut à gauche.
    /// Il est agrandi pour compenser la marge que chaque icône d'app contient déjà.
    static func miniature(_ index: Int, plate: CGRect) -> CGRect {
        let side = plate.width
        let visible = (side * (1 - 2 * gridInset) - CGFloat(columns - 1) * side * gap) / CGFloat(columns)
        let step = visible + side * gap
        let frame = CGRect(
            x: plate.minX + side * gridInset + CGFloat(index % columns) * step,
            y: plate.minY + side * gridInset + CGFloat(index / columns) * step,
            width: visible, height: visible
        )
        let margin = visible * (1 / plateScale - 1) / 2
        return frame.insetBy(dx: -margin, dy: -margin)
    }

    /// L'icône complète du dossier, dans toutes les tailles attendues par macOS.
    static func icon(for apps: [AppItem]) -> NSImage {
        let image = NSImage(size: NSSize(width: 512, height: 512))
        for points in [16, 32, 128, 256, 512] {
            for scale in [1, 2] {
                let rep = render(apps, pixels: points * scale)
                rep.size = NSSize(width: points, height: points)
                image.addRepresentation(rep)
            }
        }
        return image
    }

    private static func render(_ apps: [AppItem], pixels: Int) -> NSBitmapImageRep {
        NSBitmapImageRep.canvas(pixels: pixels) { canvas in
            let plate = plate(in: canvas)
            let radius = plate.width * cornerRatio
            let shape = NSBezierPath(roundedRect: plate, xRadius: radius, yRadius: radius)
            NSGradient(
                starting: NSColor.white.withAlphaComponent(0.42),
                ending: NSColor.white.withAlphaComponent(0.24)
            )!.draw(in: shape, angle: -90)

            let line = max(1, canvas.width * 0.008)
            let edge = NSBezierPath(
                roundedRect: plate.insetBy(dx: line / 2, dy: line / 2),
                xRadius: radius - line / 2, yRadius: radius - line / 2
            )
            edge.lineWidth = line
            NSColor.white.withAlphaComponent(0.45).setStroke()
            edge.stroke()

            for (index, app) in apps.prefix(maxApps).enumerated() {
                var frame = miniature(index, plate: plate)
                frame.origin.y = canvas.maxY - frame.maxY   // AppKit compte depuis le bas
                app.icon.draw(in: frame)
            }
        }
    }
}
