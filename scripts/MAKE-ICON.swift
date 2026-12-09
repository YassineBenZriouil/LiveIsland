// Draws the LiveIsland icon in the YBZ Design System: a flat black body on Apple's macOS
// icon grid (an 824 pt body centered on a 1024 pt canvas), with a white line-drawn MacBook
// whose screen carries a solid white island at the top centre, holding a black live dot.
// Black, white and greys only; no gradients, glows or shadows. Same family as Splits.
//
//   swift scripts/MAKE-ICON.swift <output.png>
import AppKit

let size: CGFloat = 1024
let body = CGRect(x: 100, y: 100, width: 824, height: 824)
let cornerRadius: CGFloat = 185
let stroke: CGFloat = 46

func gray(_ white: CGFloat) -> CGColor {
    CGColor(srgbRed: white, green: white, blue: white, alpha: 1)
}

let context = CGContext(
    data: nil, width: Int(size), height: Int(size), bitsPerComponent: 8, bytesPerRow: 0,
    space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
// Draw in top-down coordinates so the numbers read like the picture.
context.translateBy(x: 0, y: size)
context.scaleBy(x: 1, y: -1)

func roundedRect(_ rect: CGRect, _ radius: CGFloat) -> CGPath {
    CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil)
}

// Body: pure black with a hairline #2a2a2a edge (border-input) so it holds on dark wallpapers.
let bodyPath = roundedRect(body, cornerRadius)
context.addPath(bodyPath)
context.setFillColor(gray(0))
context.fillPath()
context.addPath(roundedRect(body.insetBy(dx: 2, dy: 2), cornerRadius - 2))
context.setStrokeColor(gray(0x2a / 255))
context.setLineWidth(4)
context.strokePath()

// Screen: a white outline, the same weight and corner feel as the Splits monitor.
let screenOuter = CGRect(x: 240, y: 268, width: 544, height: 384)
context.addPath(roundedRect(screenOuter.insetBy(dx: stroke / 2, dy: stroke / 2), 80 - stroke / 2))
context.setStrokeColor(gray(1))
context.setLineWidth(stroke)
context.strokePath()

// The island: a solid white pill hanging from the top bezel, centred.
let screenInnerTop = screenOuter.minY + stroke
let island = CGRect(x: 512 - 120, y: screenInnerTop - 1, width: 240, height: 76)
context.addPath(roundedRect(island, island.height / 2))
context.setFillColor(gray(1))
context.fillPath()
// Fill the seam so the pill grows out of the bezel like the notch does.
context.fill(CGRect(x: island.minX + 38, y: screenInnerTop - 4, width: island.width - 76, height: 40))

// The live dot inside the island, on its right.
let dot: CGFloat = 30
context.setFillColor(gray(0))
context.fillEllipse(in: CGRect(x: island.maxX - 38 - dot, y: island.midY - dot / 2, width: dot, height: dot))

// Base: the laptop deck, a little wider than the screen.
let base = CGRect(x: 204, y: 710, width: 616, height: stroke)
context.addPath(roundedRect(base, stroke / 2))
context.setFillColor(gray(1))
context.fillPath()

let output = URL(fileURLWithPath: CommandLine.arguments.dropFirst().first ?? "icon.png")
let destination = CGImageDestinationCreateWithURL(output as CFURL, "public.png" as CFString, 1, nil)!
CGImageDestinationAddImage(destination, context.makeImage()!, nil)
guard CGImageDestinationFinalize(destination) else { fatalError("Couldn't write \(output.path)") }
print("Wrote \(output.path)")
