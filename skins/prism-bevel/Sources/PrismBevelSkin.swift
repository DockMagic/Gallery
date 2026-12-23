import DockMagicKit
import SwiftUI

struct PrismBevelSkin: DockSkin {
    let id = "prism-bevel"
    let name = "Prism Bevel"
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 0) }
    var colors: SkinColors {
        SkinColors(palette: .obsidian, hover: .white.opacity(0.04), pressed: .white.opacity(0.12),
                   text: .white, secondaryText: Color(white: 0.9), separator: .white.opacity(0.65))
    }

    func background(_ c: SkinContext) -> some View {
        let side = c.edge != .bottom
        let scale = min(2, max(0.8, (side ? c.size.width : c.size.height) / 49))
        return ZStack {
            Canvas { g, size in
                let bar = CGRect(origin: .zero, size: size)
                cut(&g, bar, 6.8 * scale, true)
                // Broad internal reflections are exposed only in the channels between plates.
                let channel = Gradient(colors: [ice(0.52), ice(0.18), ice(0.26), ice(0.42), ice(0.12)])
                let end = CGPoint(x:side ? size.width : 0, y:side ? 0 : size.height)
                for (one, two) in zip(c.tiles, c.tiles.dropFirst()) {
                    let gap = side
                        ? CGRect(x: 0, y: one.maxY, width: size.width, height: two.minY-one.maxY)
                        : CGRect(x: one.maxX, y: 0, width: two.minX-one.maxX, height: size.height)
                    let exposed = gap.intersection(bar.insetBy(dx:6.8*scale,dy:6.8*scale))
                    if !exposed.isEmpty {
                        g.fill(Path(exposed), with: .linearGradient(channel, startPoint:.zero, endPoint:end))
                    }
                }
                for (i, tile) in c.tiles.enumerated() {
                    let r = plate(tile, side)
                    cut(&g, r, depth(r, scale), false)
                    if i == c.pressedIndex {
                        g.stroke(Path(r.insetBy(dx: 1, dy: 1)), with: .color(.white), lineWidth: 2)
                    }
                }
            }
            if let i = c.hoveredIndex, c.tiles.indices.contains(i) {
                Spectrum(c: c, r: plate(c.tiles[i], side), scale: scale, side: side)
                    .id(i)
            }
        }
    }
}

private func plate(_ tile: CGRect, _ side: Bool) -> CGRect {
    tile.insetBy(dx: side ? 1.25 : -0.2, dy: side ? 0.4 : 1.55)
}

func depth(_ r: CGRect, _ scale: CGFloat) -> CGFloat {
    min(4.6 * scale, min(r.width, r.height) * 0.115)
}

func corners(_ r: CGRect) -> [CGPoint] {
    [CGPoint(x:r.minX,y:r.minY), CGPoint(x:r.maxX,y:r.minY),
     CGPoint(x:r.maxX,y:r.maxY), CGPoint(x:r.minX,y:r.maxY)]
}

private func polygon(_ points: [CGPoint]) -> Path {
    Path { p in
        p.addLines(points)
        p.closeSubpath()
    }
}

private func ice(_ v: Double) -> Color {
    Color(red: v * 0.93, green: v * 0.98, blue: min(1, v * 1.08 + 0.033))
}

// Each face reflects a different strip of the same cool studio light.
private func cut(_ g: inout GraphicsContext, _ r: CGRect, _ d: CGFloat, _ bar: Bool) {
    let inner = r.insetBy(dx:d, dy:d)
    let a = corners(r), b = corners(inner)
    g.fill(Path(r), with: .color(ice(bar ? 0.205 : 0.024)))
    let lights: [[Double]] = [
        [0.34,1,0.84,0.31,0.48,0.92,0.63,0.24,0.94],
        [0.85,0.32,0.17,0.66,0.92,0.28],
        [0.24,0.57,0.21,0.12,0.32,0.78,0.36,0.17,0.46],
        [0.85,0.44,0.18,0.76,1,0.43]
    ]
    for i in 0..<4 {
        let j = (i+1)%4
        let along = i % 2 == 0 ? r.width : r.height
        let across = i % 2 == 0 ? r.height : r.width
        let start = a[i]
        let end = a[j]
        let normal = CGPoint(x:start.x+(a[(i+3)%4].x-start.x)*d/across,
                             y:start.y+(a[(i+3)%4].y-start.y)*d/across)
        let facet = polygon([start,end,b[j],b[i]])
        let length = min(along, 160*d/5)
        let tilt = CGPoint(x:end.x+(normal.x-start.x)*length/d*0.46,
                           y:end.y+(normal.y-start.y)*length/d*0.46)
        g.fill(facet, with: .linearGradient(Gradient(colors:lights[i].map(ice)), startPoint:start,endPoint:tilt))
        let shade: [Color] = [.white.opacity(0.78), .black.opacity(0.08),
                              .black.opacity(bar ? 0.14 : 0.36), .black.opacity(0.8),
                              .white.opacity(bar ? 0.34 : 0.035)]
        g.fill(facet, with: .linearGradient(Gradient(colors:shade),startPoint:start,endPoint:normal))
        let mid = CGPoint(x:start.x+(normal.x-start.x)*0.41,y:start.y+(normal.y-start.y)*0.41)
        let far = CGPoint(x:end.x+(mid.x-start.x),y:end.y+(mid.y-start.y))
        var reflection = g
        reflection.clip(to:facet)
        reflection.fill(polygon([start,end,far]),with:.color(.white.opacity(i == 0 ? 0.36 : 0.19)))
        let wedge = min(0.32, 2.8*d/along)
        let tip = CGPoint(x:start.x+(end.x-start.x)*wedge, y:start.y+(end.y-start.y)*wedge)
        reflection.fill(polygon([start,b[i],tip]),with:.color(.white.opacity(i%2 == 0 ? 0.46 : 0.18)))
        let edge = CGPoint(x:end.x+(start.x-end.x)*wedge, y:end.y+(start.y-end.y)*wedge)
        reflection.fill(polygon([end,b[j],edge]),with:.color(.black.opacity(0.39)))
    }
    g.stroke(Path(r.insetBy(dx:0.35,dy:0.35)),with:.color(.white.opacity(0.65)),lineWidth:0.7)
}

func phase(_ r: CGRect, _ side: Bool, _ t: Double) -> CGFloat {
    let origin = side ? r.width + r.height/2 : r.width/2
    return origin + 2*(r.width+r.height)*min(1,t/4.5)
}

func strength(_ t: Double) -> Double {
    max(0, min(1, (5.6-t)/1.1))
}

private struct Spectrum: View {
    let c: SkinContext
    let r: CGRect
    let scale: CGFloat
    let side: Bool
    @State private var start = Date()
    @Environment(\.accessibilityReduceMotion) private var reduced
    @State private var finished = false

    var body: some View {
        if reduced {
            light(0)
        } else if !finished {
            DMAnimation(c, fps: 12) { _ in
                light(max(0, Date().timeIntervalSince(start)))
            }
            .task {
                do {
                    try await Task.sleep(for: .seconds(5.7))
                    finished = true
                } catch { return }
            }
        }
    }

    func light(_ t: Double) -> some View {
        Canvas { g, size in
            let d = depth(r,scale)
            let a = corners(r.insetBy(dx:0.65,dy:0.65))
            let b = corners(r.insetBy(dx:d*0.72,dy:d*0.72))
            let total = 2*(r.width+r.height)
            let center = phase(r, side, t)
            let colors: [Color] = [.red,.orange,.yellow,.green,.cyan,.blue,.purple]
            g.opacity = strength(t)
            var offset: CGFloat = 0
            for i in 0..<4 {
                let j = (i+1)%4
                let len = i%2 == 0 ? r.width : r.height
                let facet = polygon([a[i],a[j],b[j],b[i]])
                let span = total * 0.34
                for turn in -2...1 {
                    let lo = center + CGFloat(turn)*total - span/2 - offset
                    if lo < len && lo+span > 0 {
                        func point(_ distance: CGFloat) -> CGPoint {
                            CGPoint(x:a[i].x+(a[j].x-a[i].x)*distance/len,
                                    y:a[i].y+(a[j].y-a[i].y)*distance/len)
                        }
                        let rainbow = Gradient(colors:[.red.opacity(0)] + colors + [.purple.opacity(0)])
                        g.fill(facet,with:.linearGradient(rainbow,startPoint:point(lo),endPoint:point(lo+span)))
                    }
                }
                offset += len
            }
            let x = side ? r.maxX : r.midX
            let y = side ? r.midY : r.minY
            func ray(_ u: CGFloat, _ v: CGFloat) -> CGPoint {
                side ? CGPoint(x:x+v,y:y+u) : CGPoint(x:x+u,y:y-v)
            }
            let reach = (side ? size.width-x : y) + 1
            let width = min(34*scale, (side ? r.height : r.width)*0.85)
            g.opacity = strength(t)*0.8
            for k in 0..<7 {
                let l = width*(CGFloat(k)/7-0.5)
                let h = l+width/7
                let color = colors[k]
                g.fill(polygon([ray(l*0.18,-1),ray(h*0.18,-1),ray(h,reach),ray(l,reach)]),
                       with:.linearGradient(Gradient(colors:[color,color.opacity(0.82),color.opacity(0)]),
                                            startPoint:ray(0,0),endPoint:ray(0,reach)))
            }
        }
    }
}

