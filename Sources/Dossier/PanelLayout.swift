import SwiftUI

/// Toute la géométrie du panneau en fonction de l'avancement de l'ouverture :
/// 0 = l'icône dans le Dock, 1 = dossier ouvert. Repère : l'écran, origine en haut à gauche.
struct PanelLayout {
    static let iconSide: CGFloat = 76
    static let labelHeight: CGFloat = 18
    static let cornerRadius: CGFloat = 38
    static let cell = CGSize(width: 112, height: 112)
    private static let padding: CGFloat = 20
    private static let titleHeight: CGFloat = 50
    private static let dockGap: CGFloat = 14
    private static let screenMargin: CGFloat = 12

    private let closed: CGRect
    private let open: CGRect
    private let columns: Int

    init(anchor: DockAnchor, appCount: Int) {
        let screen = anchor.screen.frame
        func flip(_ rect: CGRect) -> CGRect {
            CGRect(x: rect.minX - screen.minX, y: screen.maxY - rect.maxY, width: rect.width, height: rect.height)
        }
        let tile = flip(anchor.tile)
        let area = flip(anchor.screen.visibleFrame).insetBy(dx: Self.screenMargin, dy: Self.screenMargin)

        func height(_ columns: Int) -> CGFloat {
            let rows = max(1, (appCount + columns - 1) / columns)
            return CGFloat(rows) * Self.cell.height + Self.titleHeight + 2 * Self.padding
        }
        // Un dossier très rempli s'élargit plutôt que de dépasser l'écran.
        var columns = Self.columns(for: appCount)
        while height(columns) > area.height, CGFloat(columns + 1) * Self.cell.width + 2 * Self.padding <= area.width {
            columns += 1
        }
        self.columns = columns
        let size = CGSize(
            width: max(CGFloat(min(columns, max(1, appCount))) * Self.cell.width, 200) + 2 * Self.padding,
            height: height(columns)
        )

        var origin: CGPoint
        switch anchor.edge {
        case .bottom:
            origin = CGPoint(x: tile.midX - size.width / 2, y: area.maxY + Self.screenMargin - Self.dockGap - size.height)
        case .left:
            origin = CGPoint(x: area.minX - Self.screenMargin + Self.dockGap, y: tile.midY - size.height / 2)
        case .right:
            origin = CGPoint(x: area.maxX + Self.screenMargin - Self.dockGap - size.width, y: tile.midY - size.height / 2)
        }
        origin.x = min(max(origin.x, area.minX), area.maxX - size.width)
        origin.y = min(max(origin.y, area.minY), area.maxY - size.height)

        closed = FolderTile.plate(in: tile)
        open = CGRect(origin: origin, size: size)
    }

    /// Trois colonnes comme sur l'icône, puis une grille à peu près carrée au-delà de 9 apps.
    static func columns(for appCount: Int) -> Int {
        max(FolderTile.columns, Int(Double(appCount).squareRoot().rounded(.up)))
    }

    func container(_ t: CGFloat) -> CGRect { lerp(closed, open, t) }

    func corner(_ t: CGFloat) -> CGFloat {
        max(0, lerp(closed.width * FolderTile.cornerRatio, Self.cornerRadius, t))
    }

    func title(_ t: CGFloat) -> CGPoint {
        let frame = container(t)
        return CGPoint(x: frame.midX, y: frame.minY + (Self.padding + Self.titleHeight / 2) * frame.height / open.height)
    }

    func icon(_ index: Int, _ t: CGFloat) -> CGRect {
        // Au-delà de 9 apps, les suivantes sortent de la dernière miniature.
        let start = FolderTile.miniature(min(index, FolderTile.maxApps - 1), plate: closed)
        let column = CGFloat(index % columns), row = CGFloat(index / columns)
        let end = CGRect(
            x: open.minX + Self.padding + column * Self.cell.width + (Self.cell.width - Self.iconSide) / 2,
            y: open.minY + Self.padding + Self.titleHeight + row * Self.cell.height,
            width: Self.iconSide, height: Self.iconSide
        )
        return lerp(start, end, t)
    }
}

func lerp(_ a: CGFloat, _ b: CGFloat, _ t: CGFloat) -> CGFloat { a + (b - a) * t }

func lerp(_ a: CGRect, _ b: CGRect, _ t: CGFloat) -> CGRect {
    CGRect(
        x: lerp(a.minX, b.minX, t), y: lerp(a.minY, b.minY, t),
        width: max(1, lerp(a.width, b.width, t)), height: max(1, lerp(a.height, b.height, t))
    )
}

/// 0 avant `from`, 1 après `to`, linéaire entre les deux.
func ramp(_ t: CGFloat, _ from: CGFloat, _ to: CGFloat) -> CGFloat {
    min(1, max(0, (t - from) / (to - from)))
}
