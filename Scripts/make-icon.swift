// Рисует значок Pasty и собирает .icns.
// Запуск: swift Scripts/make-icon.swift Resources/AppIcon.icns
import AppKit

let output = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "Resources/AppIcon.icns"
let side: CGFloat = 1024

func drawIcon() -> NSBitmapImageRep {
    let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil, pixelsWide: Int(side), pixelsHigh: Int(side),
        bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
        colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)

    // Основа: скруглённый квадрат по сетке значков macOS (824 из 1024).
    let body = NSRect(x: 100, y: 100, width: 824, height: 824)
    let bodyPath = NSBezierPath(roundedRect: body, xRadius: 186, yRadius: 186)
    let gradient = NSGradient(colors: [
        NSColor(srgbRed: 0.96, green: 0.66, blue: 0.42, alpha: 1),
        NSColor(srgbRed: 0.85, green: 0.40, blue: 0.48, alpha: 1),
        NSColor(srgbRed: 0.42, green: 0.29, blue: 0.72, alpha: 1),
        NSColor(srgbRed: 0.17, green: 0.18, blue: 0.43, alpha: 1),
    ], atLocations: [0, 0.35, 0.72, 1], colorSpace: .sRGB)!
    gradient.draw(in: bodyPath, angle: -55)

    // Лёгкий блик сверху.
    NSGraphicsContext.saveGraphicsState()
    bodyPath.addClip()
    let gloss = NSGradient(starting: NSColor.white.withAlphaComponent(0.22), ending: NSColor.white.withAlphaComponent(0))!
    gloss.draw(in: NSRect(x: 100, y: 560, width: 824, height: 364), angle: -90)
    NSGraphicsContext.restoreGraphicsState()

    // Три карточки веером, как в панели истории.
    func card(_ rect: NSRect, angle: CGFloat, alpha: CGFloat) {
        NSGraphicsContext.saveGraphicsState()
        let t = NSAffineTransform()
        t.translateX(by: rect.midX, yBy: rect.midY)
        t.rotate(byDegrees: angle)
        t.translateX(by: -rect.midX, yBy: -rect.midY)
        t.concat()
        let shadow = NSShadow()
        shadow.shadowColor = NSColor.black.withAlphaComponent(0.25)
        shadow.shadowBlurRadius = 30
        shadow.shadowOffset = NSSize(width: 0, height: -12)
        shadow.set()
        NSColor.white.withAlphaComponent(alpha).setFill()
        NSBezierPath(roundedRect: rect, xRadius: 52, yRadius: 52).fill()
        NSGraphicsContext.restoreGraphicsState()
    }
    card(NSRect(x: 250, y: 300, width: 400, height: 470), angle: 14, alpha: 0.45)
    card(NSRect(x: 330, y: 280, width: 400, height: 470), angle: 4, alpha: 0.7)
    let front = NSRect(x: 380, y: 250, width: 400, height: 470)
    card(front, angle: -6, alpha: 0.97)

    // Содержимое передней карточки: шапка и строки текста.
    NSGraphicsContext.saveGraphicsState()
    let t = NSAffineTransform()
    t.translateX(by: front.midX, yBy: front.midY)
    t.rotate(byDegrees: -6)
    t.translateX(by: -front.midX, yBy: -front.midY)
    t.concat()
    NSColor(srgbRed: 0.04, green: 0.52, blue: 1, alpha: 1).setFill()
    NSBezierPath(roundedRect: NSRect(x: front.minX + 44, y: front.maxY - 104, width: 60, height: 60), xRadius: 16, yRadius: 16).fill()
    NSColor(white: 0.75, alpha: 1).setFill()
    NSBezierPath(roundedRect: NSRect(x: front.minX + 124, y: front.maxY - 84, width: 150, height: 22), xRadius: 11, yRadius: 11).fill()
    NSColor(white: 0.32, alpha: 1).setFill()
    for (i, w) in [300.0, 260, 300, 190].enumerated() {
        let y = front.maxY - 180 - CGFloat(i) * 58
        NSBezierPath(roundedRect: NSRect(x: front.minX + 44, y: y, width: w, height: 26), xRadius: 13, yRadius: 13).fill()
    }
    NSGraphicsContext.restoreGraphicsState()

    NSGraphicsContext.restoreGraphicsState()
    return rep
}

let rep = drawIcon()
let fm = FileManager.default
let tmp = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("pasty-icon-\(UUID().uuidString)")
let iconset = tmp.appendingPathComponent("AppIcon.iconset")
try fm.createDirectory(at: iconset, withIntermediateDirectories: true)
let master = tmp.appendingPathComponent("master.png")
try rep.representation(using: .png, properties: [:])!.write(to: master)

let sizes: [(String, Int)] = [
    ("icon_16x16", 16), ("icon_16x16@2x", 32), ("icon_32x32", 32), ("icon_32x32@2x", 64),
    ("icon_128x128", 128), ("icon_128x128@2x", 256), ("icon_256x256", 256), ("icon_256x256@2x", 512),
    ("icon_512x512", 512), ("icon_512x512@2x", 1024),
]
func run(_ path: String, _ args: [String]) throws {
    let p = Process()
    p.executableURL = URL(fileURLWithPath: path)
    p.arguments = args
    p.standardOutput = FileHandle.nullDevice
    try p.run()
    p.waitUntilExit()
    guard p.terminationStatus == 0 else { throw NSError(domain: "icon", code: Int(p.terminationStatus)) }
}
for (name, px) in sizes {
    try run("/usr/bin/sips", ["-z", "\(px)", "\(px)", master.path, "--out", iconset.appendingPathComponent("\(name).png").path])
}
try run("/usr/bin/iconutil", ["-c", "icns", iconset.path, "-o", output])
try? fm.copyItem(at: master, to: URL(fileURLWithPath: output).deletingPathExtension().appendingPathExtension("png"))
print("Значок: \(output)")
