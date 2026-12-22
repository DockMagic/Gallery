import AppKit
import SwiftUI
import DockMagicKit

func close(_ a: Double, _ b: Double) -> Bool { abs(a - b) < 0.00001 }

func sameRect(_ a: CGRect?, _ b: CGRect) -> Bool {
    guard let a else { return false }
    return close(a.minX, b.minX) && close(a.minY, b.minY) && close(a.maxX, b.maxX) && close(a.maxY, b.maxY)
}

let speeds = RelayMotion.speeds
expect(speeds.count == 3 && speeds[0] > 0 && speeds[1] > speeds[0] && speeds[2] > speeds[1], "Three distinct drift rates")
expect(close(RelayMotion.phase(-0.1), 0.9) && close(RelayMotion.phase(4), 0), "Phase wraps in both directions")
let period = RelayMotion.period
let night = RelayMotion.sunColor(RelayMotion.daylight(0)).resolve(in: EnvironmentValues())
let noon = RelayMotion.sunColor(RelayMotion.daylight(12)).resolve(in: EnvironmentValues())
expect(noon.red > night.red && noon.green > night.green && noon.blue < night.blue, "Warmer daylight")
expect(close(RelayMotion.daylight(0), 0) && close(RelayMotion.daylight(12), 1), "Light extremes")
expect(close(RelayMotion.daylight(6), 0.5) && close(RelayMotion.daylight(18), 0.5), "Twilight")
var smooth = true
for minute in 0..<1440 {
    let h = Double(minute) / 60
    let a = RelayMotion.daylight(h), b = RelayMotion.daylight(h + 1/60)
    smooth = smooth && (0...1).contains(a) && abs(a-b) < 0.007 && close(a, RelayMotion.daylight(h+24))
    smooth = smooth && (h < 12 ? a <= b : a >= b)
}
expect(smooth, "Smooth, periodic minute steps across a day")
let date = Calendar.current.date(from: DateComponents(year: 2026, month: 5, day: 1, hour: 6, minute: 30))!
expect(close(RelayMotion.light(at: date), RelayMotion.daylight(6.5)), "Local time includes minutes")

func sampleDock(_ edge: DockEdge, _ length: CGFloat, _ depth: CGFloat, _ hover: Int?, _ press: Int? = nil) -> SkinContext {
    let gap: CGFloat = edge == .bottom ? 6 : 3
    let width = (length - 24) / 3
    let tiles = (0...2).map { i -> CGRect in
        let x = 6 + CGFloat(i) * (width + 6)
        if edge == .bottom { return CGRect(x: x, y: gap, width: width, height: depth - 2 * gap) }
        return CGRect(x: gap, y: x, width: depth - 2 * gap, height: width)
    }
    let size = edge == .bottom ? CGSize(width: length, height: depth) : CGSize(width: depth, height: length)
    return SkinContext(size: size, edge: edge, tiles: tiles, hoveredIndex: hover, pressedIndex: press)
}

let edges: [DockEdge] = [.bottom, .left, .right]
for edge in edges {
    for length: CGFloat in [130, 320, 575, 1388, 2400] {
        let c = sampleDock(edge, length, 60, 1)
        let scene = RelayLayout(c)
        expect(sameRect(scene.focus?.applying(scene.toScreen), c.tiles[1]), "Hover matches tile on \(edge)")
        expect(RelayLayout(sampleDock(edge, length, 60, nil)).focus == nil, "No hover")
        expect(RelayLayout(sampleDock(edge, length, 60, 10)).focus == nil, "Ignore stale index")
        let p = RelayLayout(sampleDock(edge, length, 60, 1, 2))
        expect(sameRect(p.focus?.applying(p.toScreen), c.tiles[2]), "Press takes precedence")
        let outer = CGPoint(x: scene.length/2, y: scene.depth).applying(scene.toScreen)
        expect(edge == .bottom ? outer.y == c.size.height : outer.x == (edge == .left ? 0 : c.size.width), "Planet faces outward")
        let rise = scene.horizon(0.5)
        expect(rise < scene.depth && rise > scene.focus!.maxY && scene.horizon(0) > rise, "Horizon clears tiles")
        let field = StarField(scene)
        expect(field.layers.count == 3 && field.layers.allSatisfy { !$0.isEmpty } && field.count <= 420, "Bounded star count")
        for k in speeds.indices {
            expect(close(field.offsets(1)[k] * field.span, speeds[k]), "Drift in points per second")
            let phase = field.offsets(field.span / speeds[k])[k]
            expect(min(phase, 1 - phase) < 0.00001, "Seamless star wrap")
        }
        let velocity = scene.satellite(0, at: 1).x - scene.satellite(0, at: 0).x
        expect((54...66).contains(length/velocity), "About a minute on screen")
        var valid = true
        for tick in 0..<Int(period * 10) {
            let t = Double(tick)/10
            let a = scene.satellite(0, at: t), b = scene.satellite(1, at: t)
            valid = valid && close(abs(a.x - b.x), (length + 24) / 2)
            valid = valid && [a,b].allSatisfy { $0.y > 0 && $0.y < scene.sky }
            for tile in scene.plates {
                let source = scene.nearest(a, b, to: tile)
                let other = source == a ? b : a
                valid = valid && (6...(length - 6)).contains(source.x)
                if (6...(length - 6)).contains(other.x) {
                    let ds = hypot(source.x - tile.midX, source.y - tile.minY)
                    let d2 = hypot(other.x - tile.midX, other.y - tile.minY)
                    valid = valid && ds <= d2
                }
            }
        }
        expect(valid, "Nearest visible relay throughout both crossings on \(edge) at \(length)")
    }
}

// Sample the actual skin under both text colours, including the host state tint.
func luminance(_ color: NSColor) -> Double {
    let rgb = color.usingColorSpace(.sRGB)!
    func linear(_ v: CGFloat) -> CGFloat { v <= 0.04045 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4) }
    return 0.2126 * linear(rgb.redComponent) + 0.7152 * linear(rgb.greenComponent) + 0.0722 * linear(rgb.blueComponent)
}

MainActor.assumeIsolated {
    let skin = OrbitalRelaySkin()
    let colors = skin.colors
    let text = min(luminance(NSColor(colors.text!)), luminance(NSColor(colors.secondaryText!)))
    for edge in edges {
        for length: CGFloat in [150, 780] {
            for pressed in [false, true] {
                let c = sampleDock(edge, length, length == 150 ? 38 : 77, 1, pressed ? 1 : nil)
                let tile = c.tiles[1]
                let tint = pressed ? colors.pressed! : colors.hover!
                let view = ZStack {
                    skin.background(c)
                    tint.frame(width: tile.width, height: tile.height).position(x: tile.midX, y: tile.midY)
                }.frame(width: c.size.width, height: c.size.height)
                guard let cg = ImageRenderer(content: view).cgImage else {
                    expect(false, "Render skin")
                    continue
                }
                let bm = NSBitmapImageRep(cgImage: cg)
                var brightest = 0.0
                for rect in c.tiles {
                    for x in Int(rect.minX + 4)..<Int(rect.maxX - 4) {
                        for y in Int(rect.minY + 4)..<Int(rect.maxY - 4) {
                            brightest = max(brightest, luminance(bm.colorAt(x: x, y: y)!))
                        }
                    }
                }
                let ratio = (text + 0.05) / (brightest + 0.05)
                print(edge, length, pressed ? "pressed" : "hover", ratio)
                expect(ratio >= 4.5, "Pale blue and white text contrast")
            }
        }
    }
}
