import AppKit

/// Où se trouve l'icône cliquée. Le Dock ne donne pas la position de ses icônes ;
/// au moment du clic, la souris est dessus, et cela évite de demander l'accès Accessibilité.
struct DockAnchor {
    enum Edge { case bottom, left, right }

    let screen: NSScreen
    let edge: Edge
    /// Cadre approximatif de l'icône, en coordonnées écran.
    let tile: CGRect

    static func current() -> DockAnchor {
        let mouse = NSEvent.mouseLocation
        let screen = NSScreen.screens.first { NSMouseInRect(mouse, $0.frame, false) } ?? NSScreen.main ?? NSScreen.screens[0]
        let edge = dockEdge()
        let full = screen.frame, visible = screen.visibleFrame

        let reserved: CGFloat = switch edge {
        case .bottom: visible.minY - full.minY
        case .left: visible.minX - full.minX
        case .right: full.maxX - visible.maxX
        }
        // Dock masqué automatiquement : il ne réserve (presque) rien.
        let thickness = reserved > 20 ? reserved : 70

        let strip: CGRect
        var center: CGPoint
        switch edge {
        case .bottom:
            strip = CGRect(x: full.minX, y: full.minY, width: full.width, height: thickness)
            center = CGPoint(x: mouse.x, y: strip.midY)
        case .left:
            strip = CGRect(x: full.minX, y: full.minY, width: thickness, height: full.height)
            center = CGPoint(x: strip.midX, y: mouse.y)
        case .right:
            strip = CGRect(x: full.maxX - thickness, y: full.minY, width: thickness, height: full.height)
            center = CGPoint(x: strip.midX, y: mouse.y)
        }
        // Lancé d'ailleurs que du Dock (Finder, Spotlight) : on part du milieu du bord.
        if !strip.insetBy(dx: -8, dy: -8).contains(mouse) {
            center = CGPoint(x: strip.midX, y: strip.midY)
        }

        let side = thickness * 0.75
        let tile = CGRect(x: center.x - side / 2, y: center.y - side / 2, width: side, height: side)
        return DockAnchor(screen: screen, edge: edge, tile: tile)
    }

    private static func dockEdge() -> Edge {
        let value = CFPreferencesCopyAppValue("orientation" as CFString, "com.apple.dock" as CFString) as? String
        return switch value {
        case "left": .left
        case "right": .right
        default: .bottom
        }
    }
}
