import DockMagicKit
import SwiftUI
import AppKit

var drift = Drift(start: 0)
expectEqual(drift.distance(0), 0, "Starts at rest position")
expectEqual(drift.distance(8), 5.5, "Travel includes the integrated deceleration")
expectEqual(drift.distance(8), drift.distance(800), "No idle rotation")
expectEqual(drift.speed(8), 0, "Completely stops")
expectEqual(Drift.ease(0, over: 0.82), 0, "Bloom starts small")
expectEqual(Drift.ease(0.82, over: 0.82), 1, "Blooms fully")
expect(Drift.ease(1, over: 2.8) < 1, "Flower keeps turning after opening")
expectEqual(Drift.ease(3, over: 2.8), 1, "Flower stops turning")
for t in [0.2, 4, 5.1, 10, 800] {
    let before = drift.distance(t - drift.start)
    let speed = drift.speed(t - drift.start)
    drift.resume(at: t)
    expectEqual(drift.distance(0), before, "No phase jump when changing focus")
    expectEqual(drift.speed(0), speed, "Speed is continuous when changing focus")
    for age in stride(from: 0.01, through: 8.0, by: 0.1) {
        let derivative = (drift.distance(age + 0.001) - drift.distance(age - 0.001)) / 0.002
        expect(abs(derivative - drift.speed(age)) < 0.00001, "Smooth speed curve")
    }
}

func makeBar(_ edge: DockEdge, _ depth: CGFloat, _ count: Int) -> SkinContext {
    let side = edge != .bottom
    func rect(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) -> CGRect {
        side ? CGRect(x: y, y: x, width: h, height: w) : CGRect(x: x, y: y, width: w, height: h)
    }
    var x = depth * (side ? 0.33 : 0.16)
    var tiles = [CGRect]()
    for i in 0..<count {
        let length = depth * [0.79, 1, 1.42, 3.55, 0.88][i % 5]
        tiles.append(rect(x, 4, length, depth - 8))
        x += length + (side ? 3 : 6)
    }
    var c = SkinContext(size: rect(0, 0, x + depth * 0.84, depth).size, edge: edge, tiles: tiles, hoveredIndex: count / 2)
    if side { c.pinButton = rect(3, depth * 0.4, depth * 0.2, depth * 0.2) }
    c.separator = rect(x + 1, depth * 0.2, 1, depth * 0.6)
    c.addButton = rect(x + depth * 0.22, depth * 0.12, depth * 0.35, depth * 0.35)
    c.settingsButton = rect(x + depth * 0.22, depth * 0.53, depth * 0.35, depth * 0.35)
    return c
}

let edges: [DockEdge] = [.bottom, .left, .right]
func clearance(_ p: CGPoint, _ rect: CGRect) -> CGFloat {
    hypot(max(rect.minX - p.x, 0, p.x - rect.maxX), max(rect.minY - p.y, 0, p.y - rect.maxY))
}
func checkWheels(_ c: SkinContext, _ layout: BarLayout) {
    let controls = [c.pinButton, c.separator, c.addButton, c.settingsButton].compactMap { $0 }
    let content = c.tiles.map { $0.insetBy(dx: 4, dy: 4) }
    for (i, lens) in layout.lenses.enumerated() {
        expect(lens.radius >= 4.5, "No tiny settings")
        expect(layout.bounds.insetBy(dx: 2.7, dy: 2.7).contains(lens.bounds), "Whole wheel inside rim")
        expect(controls.allSatisfy { clearance(lens.center, $0) >= lens.radius + 1.74 }, "Controls stay clear")
        expect(content.allSatisfy { clearance(lens.center, $0) >= lens.radius + 0.49 }, "Brass clears content")
        for other in layout.lenses.prefix(i) {
            let delta = hypot(lens.center.x - other.center.x, lens.center.y - other.center.y)
            expect(delta >= lens.radius + other.radius + 2.5, "Distinct settings")
        }
        let a = lens.phase(0), b = lens.phase(3)
        expect(abs(a.angle - b.angle) > 0.25 && abs(a.angle - b.angle) < 0.4, "Slow rotation")
        expect(a.fold != b.fold && a.cut != b.cut, "Facets rearrange independently")
    }
    for (a, b) in zip(c.tiles, c.tiles.dropFirst()) {
        let seam = layout.side ? (a.maxY + b.minY) / 2 : (a.maxX + b.minX) / 2
        expect(layout.lenses.contains { abs((layout.side ? $0.center.y : $0.center.x) - seam) <= 0.5 },
               "A whole wheel at each seam")
    }
}
for edge in edges {
    for depth: CGFloat in [28, 36, 48, 56, 80, 100] {
        for count in [1, 2, 3, 6, 20] {
            let c = makeBar(edge, depth, count)
            let layout = BarLayout(c)
            let controls = [c.pinButton, c.separator, c.addButton, c.settingsButton].compactMap { $0 }
            checkWheels(c, layout)
            expect(layout.flower(count) == nil, "Safe on stale hover")
            for i in c.tiles.indices {
                let f = layout.flower(i)!
                expect(layout.bounds.contains(f), "Bloom fits")
                expect(!controls.contains(where: { f.intersects($0) }), "Bloom clear of controls")
                expect(min(f.width, f.height) >= depth * 0.7, "Full flower across the bar")
                expect(abs(f.midX - c.tiles[i].midX) < 0.01 && abs(f.midY - c.tiles[i].midY) < 0.01, "Centred")
            }
        }
    }
}

// A single tile with the same end spaces as the large preview.
func shortBar(_ edge: DockEdge) -> SkinContext {
    if edge == .bottom {
        var c = SkinContext(size: CGSize(width: 168, height: 77), edge: edge,
                            tiles: [CGRect(x: 12, y: 6, width: 65, height: 65)], hoveredIndex: 0)
        c.separator = CGRect(x: 87, y: 15, width: 1, height: 46)
        c.addButton = CGRect(x: 115, y: 6, width: 30, height: 30)
        c.settingsButton = CGRect(x: 115, y: 41, width: 30, height: 30)
        return c
    }
    var c = SkinContext(size: CGSize(width: 77, height: 160), edge: edge,
                        tiles: [CGRect(x: 3, y: 25, width: 71, height: 71)], hoveredIndex: 0)
    c.pinButton = CGRect(x: 30, y: 4, width: 16, height: 16)
    c.separator = CGRect(x: 15, y: 103, width: 46, height: 1)
    c.addButton = CGRect(x: 13, y: 114, width: 22, height: 22)
    c.settingsButton = CGRect(x: 41, y: 114, width: 22, height: 22)
    return c
}

// Measure the lightest point behind text at several stages of opening and turning.
func luminance(_ r: Double, _ g: Double, _ b: Double) -> Double {
    func linear(_ v: Double) -> Double { v <= 0.04045 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4) }
    return 0.2126 * linear(r) + 0.7152 * linear(g) + 0.0722 * linear(b)
}
MainActor.assumeIsolated {
    let secondary = Glass.pearl.resolve(in: EnvironmentValues())
    let light = luminance(Double(secondary.red), Double(secondary.green), Double(secondary.blue))
    for edge in edges {
        let short = shortBar(edge)
        let layout = BarLayout(short)
        checkWheels(short, layout)
        let tile = short.tiles[0]
        let start = layout.lenses.filter { layout.side ? $0.center.y < tile.minY : $0.center.x < tile.minX }
        let end = layout.lenses.filter { layout.side ? $0.center.y > tile.maxY : $0.center.x > tile.maxX }
        expect(!start.isEmpty && !end.isEmpty, "Keep artwork at both ends")
        if layout.side {
            expect(start.count == 2 && start.allSatisfy { $0.radius >= 10 }, "Large pair flanks the pin")
        } else {
            expect(end.contains { $0.radius >= 10 }, "Large wheel beside the controls")
        }
        // Check the plate layer alone, including the hover highlights.
        for context in [short, makeBar(edge, 77, 6)] {
            let l = BarLayout(context)
            let plates = Canvas { g, _ in Glass.finish(&g, l, context) }
                .frame(width: context.size.width, height: context.size.height)
            let overlay = NSBitmapImageRep(cgImage: ImageRenderer(content: plates).cgImage!)
            for wheel in l.lenses {
                var maxAlpha: CGFloat = 0
                for y in Int(wheel.bounds.minY)...Int(wheel.bounds.maxY) {
                    for x in Int(wheel.bounds.minX)...Int(wheel.bounds.maxX) {
                        let d = hypot(CGFloat(x) + 0.5 - wheel.center.x, CGFloat(y) + 0.5 - wheel.center.y)
                        if d <= wheel.radius {
                            maxAlpha = max(maxAlpha, overlay.colorAt(x: x, y: y)!.alphaComponent)
                        }
                    }
                }
                expect(maxAlpha < 0.01, "Neither half of a wheel is shaded by a plate")
            }
        }
        var brightest = 0.0
        for t in [0.0, 0.4, 1.0, 3.0, 8.0] {
            let c = makeBar(edge, edge == .bottom ? 48 : 56, 6)
            let bar = KaleidoscopeBar(c: c)
            let l = BarLayout(c)
            let view = ZStack {
                Canvas { g, _ in Glass.ground(&g, l) }
                bar.jewels(l, age: t)
                Canvas { g, _ in Glass.finish(&g, l, c) }
            }.frame(width: c.size.width, height: c.size.height)
            let image = NSBitmapImageRep(cgImage: ImageRenderer(content: view).cgImage!)
            for tile in c.tiles {
                for y in Int(tile.minY + 4)..<Int(tile.maxY - 4) {
                    for x in Int(tile.minX + 4)..<Int(tile.maxX - 4) {
                        let rgb = image.colorAt(x: x, y: y)!.usingColorSpace(.sRGB)!
                        brightest = max(brightest, luminance(rgb.redComponent, rgb.greenComponent, rgb.blueComponent))
                    }
                }
            }
        }
        print(edge, "white", 1.05 / (brightest + 0.05), "secondary", (light + 0.05) / (brightest + 0.05))
        expect((light + 0.05) / (brightest + 0.05) >= 4.5, "Small text contrast")
    }
}
