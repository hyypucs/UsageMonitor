import AppKit

let size = CGSize(width: 1024, height: 1024)
let image = NSImage(size: size)

image.lockFocus()

// 1. Background rounded rect (macOS icon squircle style)
let bgRect = CGRect(x: 64, y: 64, width: 896, height: 896)
let bgPath = NSBezierPath(roundedRect: bgRect, xRadius: 200, yRadius: 200)

let gradient = NSGradient(colors: [
    NSColor(calibratedRed: 0.09, green: 0.11, blue: 0.22, alpha: 1.0),
    NSColor(calibratedRed: 0.16, green: 0.20, blue: 0.38, alpha: 1.0)
])!
gradient.draw(in: bgPath, angle: -45)

// Subtle inner border
NSColor.white.withAlphaComponent(0.15).setStroke()
bgPath.lineWidth = 6
bgPath.stroke()

// 2. Three usage gauge bars (representing Claude, AGY, Codex)
let barConfigs: [(y: CGFloat, ratio: CGFloat, color: NSColor)] = [
    (620, 0.85, NSColor(calibratedRed: 0.35, green: 0.78, blue: 0.98, alpha: 1.0)),
    (470, 0.65, NSColor(calibratedRed: 0.52, green: 0.92, blue: 0.62, alpha: 1.0)),
    (320, 0.42, NSColor(calibratedRed: 0.98, green: 0.68, blue: 0.32, alpha: 1.0))
]

let trackX: CGFloat = 210
let trackWidth: CGFloat = 604
let barHeight: CGFloat = 74

for cfg in barConfigs {
    let trackRect = CGRect(x: trackX, y: cfg.y, width: trackWidth, height: barHeight)
    let trackPath = NSBezierPath(roundedRect: trackRect, xRadius: 37, yRadius: 37)
    NSColor.white.withAlphaComponent(0.14).setFill()
    trackPath.fill()

    let fillRect = CGRect(x: trackX, y: cfg.y, width: trackWidth * cfg.ratio, height: barHeight)
    let fillPath = NSBezierPath(roundedRect: fillRect, xRadius: 37, yRadius: 37)
    cfg.color.setFill()
    fillPath.fill()
}

image.unlockFocus()

guard let tiffData = image.tiffRepresentation,
      let bitmap = NSBitmapImageRep(data: tiffData),
      let pngData = bitmap.representation(using: .png, properties: [:]) else {
    fatalError("Failed to generate PNG")
}

let outputURL = URL(fileURLWithPath: "build/icon_1024.png")
try pngData.write(to: outputURL)
print("Generated \(outputURL.path)")
