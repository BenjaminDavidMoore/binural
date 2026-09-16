// Renders the Binaural app icon (the web app's favicon: headphone arc, ear cups, "B") at 1024px to
// Binaural/Assets.xcassets/AppIcon.appiconset/AppIcon.png. iOS applies the rounded mask itself.
// Run from ios/: swift Tools/make_icon.swift
import AppKit

let size: CGFloat = 1024
let cs = CGColorSpace(name: CGColorSpace.sRGB)!
let ctx = CGContext(data: nil, width: Int(size), height: Int(size), bitsPerComponent: 8, bytesPerRow: 0, space: cs, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
func rgb(_ v: UInt32) -> CGColor { CGColor(colorSpace: cs, components: [CGFloat((v >> 16) & 0xFF) / 255, CGFloat((v >> 8) & 0xFF) / 255, CGFloat(v & 0xFF) / 255, 1])! }

// Background: the app's top-of-page gradient, dark navy with a purple bloom.
ctx.setFillColor(rgb(0x0A0C12)); ctx.fill(CGRect(x: 0, y: 0, width: size, height: size))
let bloom = CGGradient(colorsSpace: cs, colors: [CGColor(colorSpace: cs, components: [0xA7/255, 0x8B/255, 0xFA/255, 0.32])!, CGColor(colorSpace: cs, components: [0xA7/255, 0x8B/255, 0xFA/255, 0])!] as CFArray, locations: [0, 1])!
ctx.drawRadialGradient(bloom, startCenter: CGPoint(x: size/2, y: size*0.98), startRadius: 0, endCenter: CGPoint(x: size/2, y: size*0.98), endRadius: size*0.75, options: [])

// Mark in the favicon's 64x64 box, scaled to ~72% of the icon, centred. Flip so SVG y goes down.
let scale = size * 0.72 / 64
ctx.translateBy(x: (size - 64*scale)/2, y: size - (size - 64*scale)/2)
ctx.scaleBy(x: scale, y: -scale)

// Headband arc: M 13 38 V 30 A 19 19 0 0 1 51 30 V 38
let band = CGMutablePath()
band.move(to: CGPoint(x: 13, y: 38)); band.addLine(to: CGPoint(x: 13, y: 30))
band.addArc(center: CGPoint(x: 32, y: 30), radius: 19, startAngle: .pi, endAngle: 0, clockwise: false)
band.addLine(to: CGPoint(x: 51, y: 38))
ctx.setStrokeColor(rgb(0xA78BFA)); ctx.setLineWidth(3); ctx.setLineCap(.round); ctx.setLineJoin(.round)
ctx.addPath(band); ctx.strokePath()

// Ear cups.
ctx.setFillColor(rgb(0x60A5FA))
for x in [7.0, 48.0] { ctx.addPath(CGPath(roundedRect: CGRect(x: x, y: 34, width: 9, height: 16), cornerWidth: 3, cornerHeight: 3, transform: nil)); ctx.fillPath() }

// The "B".
let font = NSFont.systemFont(ofSize: 28, weight: .heavy)
let attrs: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: NSColor.white]
let line = CTLineCreateWithAttributedString(NSAttributedString(string: "B", attributes: attrs))
let bounds = CTLineGetBoundsWithOptions(line, .useGlyphPathBounds)
ctx.saveGState()
ctx.translateBy(x: 32 - bounds.midX, y: 46); ctx.scaleBy(x: 1, y: -1)
CTLineDraw(line, ctx)
ctx.restoreGState()

let cg = ctx.makeImage()!
let rep = NSBitmapImageRep(cgImage: cg)
let png = rep.representation(using: .png, properties: [:])!
let out = URL(fileURLWithPath: CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "Binaural/Assets.xcassets/AppIcon.appiconset/AppIcon.png")
try! png.write(to: out)
print("wrote", out.path, rep.pixelsWide, "x", rep.pixelsHigh)
