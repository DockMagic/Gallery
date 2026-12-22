import SwiftUI
import AppKit

@MainActor func samplePool(vertical: Bool, depth: Double, gap: Double, t: Double, state: Int, age: Double = 0.64) {
    func rect(_ x: Double, _ y: Double, _ w: Double, _ h: Double) -> CGRect {
        vertical ? CGRect(x:y,y:x,width:h,height:w) : CGRect(x:x,y:y,width:w,height:h)
    }
    let area = rect(0,0,depth*6+gap*2+24,depth)
    let tiles = (0..<3).map { rect(12+Double($0)*(depth*2+gap), 5, depth*2, depth-10) }
    let hover = state != 0
    let pool = PoolLayout(vertical:vertical, size:area.size, frames:tiles, obstacles:tiles, hovered:hover ? 1 : nil, pressed:state == 2 ? 1 : nil)
    let event = Disturbance(start:t-age,tile:pool.hover,opening:pool.nearest)
    let art = ZStack {
        Canvas { g, _ in
            pool.orient(&g)
            pool.drawBed(&g)
        }
        WaterSurface(pool:pool,t:t,event:event,still:false)
        if hover {
            Canvas { g, _ in
                g.fill(Path(tiles[1]),with:.color(state == 2 ? TidePoolSkin.downFill : TidePoolSkin.focusFill))
            }
        }
    }.frame(width:area.width,height:area.height)
    let view = ImageRenderer(content:art)
    guard let cg = view.cgImage else { expect(false,"render"); return }
    let bitmap = NSBitmapImageRep(cgImage:cg)
    func linear(_ v:Double)->Double { v <= 0.04045 ? v/12.92 : pow((v+0.055)/1.055,2.4) }
    var lowest = 21.0, count = 0, below = 0, worst = CGPoint.zero
    for tile in tiles {
        let safe = tile.insetBy(dx:4,dy:4)
        for y in Int(safe.minY)..<Int(safe.maxY) {
            for x in Int(safe.minX)..<Int(safe.maxX) {
                let c = bitmap.colorAt(x:x,y:y)!.usingColorSpace(.sRGB)!
                let l = 0.2126*linear(c.redComponent) + 0.7152*linear(c.greenComponent) + 0.0722*linear(c.blueComponent)
                let contrast = 1.05/(l+0.05)
                count += 1
                if contrast < 4.5 { below += 1 }
                if contrast < lowest { lowest = contrast; worst = CGPoint(x:x,y:y) }
            }
        }
    }
    expect(below == 0, "white text meets 4.5:1")
    if below > 0 { print("vertical",vertical,"size",depth,"state",state,"min",lowest,"below",below,"of",count,"worst",worst) }
    print(lowest)
}
MainActor.assumeIsolated {
for vertical in [true,false] {
    for depth in [46.0,77.0,96.0] {
        for state in 0...2 { samplePool(vertical:vertical,depth:depth,gap:vertical ? 6 : 10,t:2.2,state:state) }
    }
    for (t, age) in [(0.0,0.0), (1.1,0.28), (3.8,0.42), (6.14,0.83), (9.7,1.4), (14.4,3.0)] {
        samplePool(vertical:vertical, depth:88, gap:vertical ? 6 : 10, t:t, state:1, age:age)
    }
}
}

func layout(_ count: Int, side: Bool, gap: Double, height: Double, index: Int?) -> PoolLayout {
    func transform(_ r: CGRect) -> CGRect {
        side ? CGRect(x: r.minY, y: r.minX, width: r.height, height: r.width) : r
    }
    var offset = 12.0
    var frames: [CGRect] = []
    for i in 0..<count {
        let width = (0.88 + Double(i % 4)) * height
        let r = CGRect(x: offset, y: 4, width: width, height: height)
        frames.append(transform(r))
        offset = r.maxX + gap
    }
    let size = transform(CGRect(x: 0, y: 0, width: offset + 42, height: height + 8)).size
    let button = transform(CGRect(x: offset, y: 4, width: 18, height: 18))
    return PoolLayout(vertical: side, size: size, frames: frames, obstacles: frames + [button],
                      hovered: index, pressed: nil)
}

for count in [0, 1, 2, 3, 4, 5, 6, 7, 24] {
    for side in [false, true] {
        for gap in [0.0, 2, 4, 6, 10, 15] {
            for height in [23.0, 55, 85] {
                let pool = layout(count, side: side, gap: gap, height: height, index: count-1)
                if count < 2 || gap < 3 {
                    expect(pool.life.isEmpty, "No animals without a free gap")
                    continue
                }
                expect(pool.life.filter { $0.kind == .star }.count == 1, "One star")
                expect((1...2).contains(pool.life.filter { $0.kind == .limpet }.count), "One or two limpets")
                expect(pool.life.contains { $0.kind == .anemone }, "Anemone present")
                for (i, a) in pool.life.enumerated() {
                    expect(pool.bounds.filter { !pool.tiles.contains($0) }.allSatisfy { !$0.intersects(a.area) }, "Clear of controls")
                    expect(pool.life.dropFirst(i+1).allSatisfy { !$0.area.intersects(a.area) }, "Separate animals")
                }
                for tile in pool.tiles {
                    guard let j = Resident.closest(to: tile, in: pool.life) else {
                        expect(false, "Needs a nearest anemone")
                        continue
                    }
                    func d(_ a: Resident) -> CGFloat { hypot(a.center.x-tile.midX, a.center.y-tile.midY) }
                    expect(pool.life[j].kind == .anemone, "Only anemones open")
                    expect(pool.life.allSatisfy { $0.kind != .anemone || d($0) >= d(pool.life[j]) }, "Closest to ripple source")
                }
            }
        }
    }
}
let gapTiles = [CGRect(x: 0, y: 0, width: 48, height: 55), CGRect(x: 58, y: 0, width: 48, height: 55)]
let blocked = CGRect(x: 52, y: 0, width: 2, height: 55)
expect(Resident.place(in: gapTiles, avoiding: gapTiles + [blocked], depth: 55).isEmpty, "Separator stays clear")
let first = layout(6, side: false, gap: 10, height: 55, index: 0)
let second = layout(6, side: false, gap: 10, height: 55, index: 5)
let none = layout(6, side: false, gap: 10, height: 55, index: nil)
let entry = Disturbance().moved(to: first, at: 1)
let a = first.nearest!, b = second.nearest!
expect(a != b, "Different nearest anemones")
expect(entry.bloom(a, at: 1) == 0 && entry.bloom(a, at: 1.65) == 1, "Ease open and stay open")
expect(entry.bloom(b, at: 2) == 0, "The other stays closed")
let shift = entry.moved(to: second, at: 1.32)
expect(abs(shift.bloom(a, at: 1.32) - 0.5) < 0.0001, "Moving halfway through opening is continuous")
expect(shift.bloom(a, at: 2.2) == 0 && shift.bloom(b, at: 2.2) == 1, "Old closes as new opens")
let leave = shift.moved(to: none, at: 2.3)
expect(leave.bloom(b, at: 3.2) == 0, "Return to rest")
for n in 0...1 {
    var radius = 0.0
    for tick in 0...27 {
        let t = 1.001 + Double(n)*0.34 + Double(tick)*0.08
        if let wave = entry.wave(n, at: t) {
            expect(wave.radius > radius && (0...1).contains(wave.alpha), "Gentle expanding ring")
            radius = wave.radius
        } else { expect(false, "Ripple should still be visible") }
    }
    expect(entry.wave(n, at: 0.9) == nil && entry.wave(n, at: 3.61) == nil, "Finite wave")
}

// Check the actual tentacle end points, including the long central arm.
let bud = first.life[a]
let folded = (0..<14).map { bud.tip($0, open: 0) }
let spread = (0..<14).map { bud.tip($0, open: 1) }
let foldedWidth = folded.map { $0.x }.max()! - folded.map { $0.x }.min()!
let spreadWidth = spread.map { $0.x }.max()! - spread.map { $0.x }.min()!
expect(foldedWidth >= 13 && spreadWidth > foldedWidth * 1.65, "Obvious change in fan width")
expect(spread[7].y - folded[7].y > 5, "Tentacles extend into the gap")
for creature in first.life where creature.kind != .anemone {
    expect((14...19).contains(creature.area.width), "Rim creature size")
}

// Adding control frames must not alter a single background pixel. Compare
// against a bare stretch of coast, including overlapping button frames.
@MainActor func checkControls(side: Bool) {
    func rect(_ x: Double, _ y: Double, _ w: Double, _ h: Double) -> CGRect {
        side ? CGRect(x:y,y:x,width:h,height:w) : CGRect(x:x,y:y,width:w,height:h)
    }
    let size = rect(0,0,184,68).size
    let tile = rect(32,5,100,58)
    let buttons = [rect(9,24,20,20), rect(142,8,27,27), rect(142,33,27,27)]
    func render(_ frames: [CGRect], _ obstacles: [CGRect]) -> NSBitmapImageRep? {
        let pool = PoolLayout(vertical:side, size:size, frames:frames, obstacles:obstacles, hovered:nil, pressed:nil)
        let art = ZStack {
            Canvas { g, _ in
                pool.orient(&g)
                pool.drawBed(&g)
            }
            WaterSurface(pool:pool, t:2.4, event:Disturbance(), still:true)
        }.frame(width:size.width, height:size.height)
        guard let image = ImageRenderer(content:art).cgImage else { return nil }
        return NSBitmapImageRep(cgImage:image)
    }
    guard let coast = render([], []), let dock = render([tile], [tile] + buttons) else {
        expect(false, "Control render")
        return
    }
    var changed = 0
    for x in 0..<dock.pixelsWide {
        for y in 0..<dock.pixelsHigh {
            if coast.colorAt(x:x,y:y) != dock.colorAt(x:x,y:y) { changed += 1 }
        }
    }
    expect(changed == 0, "No solid fills or seams behind controls")
}
MainActor.assumeIsolated {
    checkControls(side:false)
    checkControls(side:true)
}
