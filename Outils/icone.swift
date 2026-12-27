// Dessine Ressources/AppIcon.icns. À relancer seulement pour changer l'icône :
//   xcrun --sdk macosx swift Outils/icone.swift
import AppKit

let work = FileManager.default.temporaryDirectory.appending(path: "AppIcon.iconset")
try? FileManager.default.removeItem(at: work)
try FileManager.default.createDirectory(at: work, withIntermediateDirectories: true)

func draw(_ s: CGFloat) {
    func rounded(_ rect: CGRect, _ radius: CGFloat) -> NSBezierPath { NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius) }
    let plate = CGRect(x: 0, y: 0, width: s, height: s).insetBy(dx: s * 100 / 1024, dy: s * 100 / 1024)
    let side = plate.width
    NSGradient(starting: NSColor(red: 0.25, green: 0.29, blue: 0.33, alpha: 1), ending: NSColor(red: 0.12, green: 0.14, blue: 0.17, alpha: 1))!
        .draw(in: rounded(plate, side * 0.26), angle: -90)
    let folder = plate.insetBy(dx: side * 0.17, dy: side * 0.17)
    NSColor.white.withAlphaComponent(0.2).setFill()
    rounded(folder, folder.width * 0.26).fill()
    let gap = folder.width * 0.075, inset = folder.width * 0.14
    let cell = (folder.width - 2 * inset - 2 * gap) / 3
    for row in 0..<3 {
        for column in 0..<3 {
            (row == 1 && column == 1 ? NSColor(red: 1, green: 0.62, blue: 0.2, alpha: 1) : .white).setFill()
            rounded(CGRect(x: folder.minX + inset + CGFloat(column) * (cell + gap), y: folder.minY + inset + CGFloat(row) * (cell + gap), width: cell, height: cell), cell * 0.27).fill()
        }
    }
}

for points in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let pixels = points * scale
        let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
        draw(CGFloat(pixels))
        try rep.representation(using: .png, properties: [:])!.write(to: work.appending(path: "icon_\(points)x\(points)\(scale == 2 ? "@2x" : "").png"))
    }
}
let iconutil = try Process.run(URL(filePath: "/usr/bin/iconutil"), arguments: ["-c", "icns", work.path, "-o", "Ressources/AppIcon.icns"])
iconutil.waitUntilExit()
