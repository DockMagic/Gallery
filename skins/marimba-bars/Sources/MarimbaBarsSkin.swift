import DockMagicKit
import SwiftUI

struct MarimbaBarsSkin: DockSkin {
    let id = "marimba-bars"
    let name = "Marimba Bars"
    var shell: SkinShell { .bare }
    var colors: SkinColors {
        SkinColors(palette: .rosewood, hover: .clear, pressed: .clear, selected: .clear,
                   text: Color(hex: 0xfff2d4), secondaryText: Color(hex: 0xf7dfbd),
                   separator: Color(hex: 0xe4b773).opacity(0.72))
    }

    func background(_ c: SkinContext) -> some View {
        let rack = Rack(c)
        ZStack(alignment: .topLeading) {
            Canvas { g, _ in
                rack.orient(&g)
                rack.back(&g, c)
            }
            ForEach(rack.keys.indices, id: \.self) { i in
                MarimbaKey(c: c, key: rack.keys[i], side: rack.side)
            }
        }
        .frame(width: c.size.width, height: c.size.height)
    }
}

extension Color {
    init(hex n: Int) {
        self.init(red: Double(n >> 16) / 255, green: Double(n >> 8 & 255) / 255,
                  blue: Double(n & 255) / 255)
    }
}

// The score runs along x. Each key spans the depth of the Dock along y.
struct Rack {
    let side: Bool
    let width, depth: CGFloat
    let keys: [KeyShape]

    static func local(_ r: CGRect, _ side: Bool) -> CGRect {
        side ? CGRect(x: r.minY, y: r.minX, width: r.height, height: r.width) : r
    }

    init(_ c: SkinContext) {
        let vertical = c.edge != .bottom
        let d = vertical ? c.size.width : c.size.height
        let w = vertical ? c.size.height : c.size.width
        depth = d
        width = w
        side = vertical
        let frames = c.tiles.map { Self.local($0, vertical) }
        let pinEnd = c.pinButton.map { Self.local($0,vertical).maxX + 1 } ?? 0
        keys = frames.enumerated().map { i, tile in
            let left = i == 0 ? max(pinEnd, tile.minX - 6) : (frames[i-1].maxX + tile.minX)/2
            let right = i+1 == frames.count ? min(w, tile.maxX + 6) : (frames[i+1].minX + tile.maxX)/2
            return KeyShape(index: i, slot: left...max(left,right), tile: tile.offsetBy(dx: -left, dy: 0),
                            depth: d, side: vertical, reversed: c.edge == .left)
        }
    }

    func orient(_ g: inout GraphicsContext) {
        if side { g.concatenate(CGAffineTransform(a: 0, b: 1, c: 1, d: 0, tx: 0, ty: 0)) }
    }
}

struct Strike {
    let start: Date
    let origin: CGFloat
    let held: Bool
    let release: Bool
    static let duration = 1.2

    // Half-cosines meet with zero velocity at each turning point.
    func displacement(_ time: Double) -> CGFloat {
        let points: [(Double, CGFloat)]
        if release {
            points = [(0,origin),(0.26,-3),(0.50,1.45),(0.74,-0.55),(1,0)]
        } else if held {
            points = [(0,origin),(0.16,5)]
        } else {
            points = [(0,origin),(0.20,5),(0.50,-3),(0.71,1.55),(0.88,-0.6),(1,0)]
        }
        for (a,b) in zip(points, points.dropFirst()) where time <= b.0 {
            let t = min(1,max(0,(time-a.0)/(b.0-a.0)))
            return a.1 + (b.1-a.1)*(1-cos(.pi*t))*0.5
        }
        return held ? 5 : 0
    }

    static func wave(_ seconds: Double, echo: Bool) -> (reach: CGFloat, light: CGFloat) {
        let t = min(1, max(0, (seconds - (echo ? 0.27 : 0)) / 0.93))
        let reach = 1 - pow(1-min(1,t*1.25), 1.55)
        let light = min(1,t*7) * min(1,(1-t)*2.4) * (echo ? 0.75 : 1)
        return (reach, light)
    }
}

private struct MarimbaKey: View {
    let c: SkinContext
    let key: KeyShape
    let side: Bool
    @Environment(\.accessibilityReduceMotion) private var reduced
    @State private var strike: Strike?
    private var pressed: Bool { c.pressedIndex == key.index }
    private var hovered: Bool { c.hoveredIndex == key.index }

    var body: some View {
        Group {
            if let strike, c.dockVisible, !reduced, !c.isPreview {
                DMAnimation(c, fps: 30) { _ in
                    let time = Date().timeIntervalSince(strike.start)
                    drawing(strike.displacement(time), time)
                }
            } else {
                let preview = c.isPreview && hovered
                drawing(pressed ? 5 : (preview ? -3 : 0), preview || (reduced && hovered) ? 0.5 : 1.2)
            }
        }
        .frame(width: side ? key.depth : key.length, height: side ? key.length : key.depth)
        .offset(x: side ? 0 : key.slot.lowerBound, y: side ? key.slot.lowerBound : 0)
        .onChange(of: hovered) { _, over in
            if over && !pressed { hit(false) }
        }
        .onChange(of: pressed) { _, down in hit(!down) }
        .onChange(of: c.dockVisible) { _, visible in if !visible { strike = nil } }
        .onChange(of: reduced) { _, _ in strike = nil }
        .task(id: strike?.start) {
            guard let current = strike else { return }
            try? await Task.sleep(for: .seconds(Strike.duration))
            if !Task.isCancelled && strike?.start == current.start { strike = nil }
        }
    }

    private func hit(_ release: Bool) {
        guard !c.isPreview, !reduced, c.dockVisible else { return }
        let now = Date()
        let old = strike.map { $0.displacement(now.timeIntervalSince($0.start)) }
        strike = Strike(start: now, origin: old ?? (release ? 5 : 0), held: pressed, release: release)
    }

    private func drawing(_ dip: CGFloat, _ time: Double) -> some View {
        Canvas { g, _ in
            if side { g.concatenate(CGAffineTransform(a: 0, b: 1, c: 1, d: 0, tx: 0, ty: 0)) }
            key.paint(&g, dip, time, pressed)
        }
    }
}
