import SwiftUI
import AppKit

let cycle = 6.5
for i in 0..<60 {
    let t = Double(i) * cycle
    let start = Glint(time: t, count: 300)
    let peak = Glint(time: t + 3.25, count: 300)
    let end = Glint(time: t + 6.5, count: 300)
    expect(start.intensity == 0 && end.intensity == 0, "No flash on handoff")
    expect(peak.intensity == 1 && peak.index == start.index, "One peak in 6.5 seconds")
    expect(end.index != start.index && (0..<300).contains(start.index), "Move between crystals")
    let p = Glint.spark(time: t, offset: 0.32).glow
    expect((0...1).contains(p) && abs(p - Glint.spark(time: t+3.8, offset: 0.32).glow) < 1e-10, "Sparkle repeats")
}

func luminance(_ pixel: NSColor) -> CGFloat {
    let c = pixel.usingColorSpace(.sRGB)!
    func channel(_ v: CGFloat) -> CGFloat {
        let x = v * c.alphaComponent + (1 - c.alphaComponent)
        return x <= 0.04045 ? x/12.92 : pow((x + 0.055)/1.055, 2.4)
    }
    return 0.2126*channel(c.redComponent) + 0.7152*channel(c.greenComponent) + 0.0722*channel(c.blueComponent)
}

@MainActor
func verify(_ width: Int, _ height: Int, _ state: Int) {
    let size = CGSize(width: width, height: height)
    let stone = Geode(size: size)
    let vertical = height > width
    let depth = CGFloat(min(width, height))
    let length = CGFloat(max(width, height))
    let margin: CGFloat = vertical ? 2 : 4
    let unit = stone.unit
    let same = Geode(size: size)
    expect(same.outline == stone.outline, "Stable silhouette")
    expect(stone.gems.map(\.tip) == same.gems.map(\.tip), "Stable points")
    expect(stone.gems.allSatisfy { (0...4).contains($0.tone) }, "Palette")
    expect(stone.lip.allSatisfy { CGRect(origin: .zero, size: size).contains($0.outer) }, "Rock within bar")
    let n = max(1, Int((length - depth*0.75)/(depth * 1.6)))
    let pitch = (length - depth*0.75)/CGFloat(n)
    var frames: [CGRect] = []
    for i in 0..<n {
        let x = CGFloat(i)*pitch + 6*unit
        let tile = pitch - 8*unit
        let h = depth - 2*margin
        frames.append(vertical ? CGRect(x:margin,y:x,width:h,height:tile) : CGRect(x:x,y:margin,width:tile,height:h))
    }
    let button = CGRect(x: CGFloat(width)-depth*0.54, y: CGFloat(height)-depth*0.54, width:depth*0.36,height:depth*0.36)
    frames.append(button)
    let target: CGRect? = state == 0 || state == 4 ? nil : state == 3 ? button : frames[n/2]
    let items = frames
    let safeArea = Geode.contentArea(items)
    let canvas = ZStack {
        StoneBed(geode: stone, frames: items)
        if let target {
            Canvas { g, _ in stone.flare(&g, frame: target, pressed: state == 2, safeArea: safeArea) }
        }
        if state == 4 {
            Canvas { g, _ in
                for item in items { g.fill(Path(item), with: .color(mineral(0x9874ff, 0.10))) }
            }
        }
        Canvas { g, _ in
            stone.animate(&g, time: state == 1 ? 1.9 : 3.25, target: target, vertical: vertical, safeArea: safeArea)
        }
    }.frame(width: size.width, height: size.height)
    let renderer = ImageRenderer(content: canvas)
    let bmp = NSBitmapImageRep(cgImage: renderer.cgImage!)
    expect(bmp.colorAt(x:0, y:0)!.alphaComponent == 0, "Cut corner")
    var worst = CGFloat(21)
    var at = CGPoint.zero
    for f in items {
        let inset: CGFloat = f == button ? 3 : 4
        let area = f.insetBy(dx: inset, dy: inset)
        for y in Int(ceil(area.minY))..<Int(floor(area.maxY)) {
            for x in Int(ceil(area.minX))..<Int(floor(area.maxX)) {
                let ratio = 1.05 / (0.05 + luminance(bmp.colorAt(x:x,y:y)!))
                if ratio < worst { worst = ratio; at = CGPoint(x:x,y:y) }
            }
        }
    }
    print(width, height, state, String(format: "%.2f", Double(worst)), at)
    expect(worst >= 4.5, "White text contrast across the content area")
}

MainActor.assumeIsolated {
    for (w,h) in [(90,32),(48,140),(870,48),(56,420),(1600,80),(72,1600)] {
        for state in 0...4 { verify(w,h,state) }
    }
}
