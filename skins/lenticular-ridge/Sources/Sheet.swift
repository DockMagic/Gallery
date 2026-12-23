import SwiftUI

private typealias Ink = SIMD3<Double>

private func pigment(_ first: Ink, _ next: Ink, _ t: CGFloat) -> Color {
    let p = (first + (next - first) * Double(t)) / 255
    return Color(red: p.x, green: p.y, blue: p.z)
}

private func cut(_ r: CGRect, _ amount: CGFloat) -> Path {
    let k = min(amount, r.width * 0.4, r.height * 0.4)
    let a = r.minX, b = r.maxX, u = r.minY, v = r.maxY
    var path = Path()
    path.addLines([CGPoint(x:a+k,y:u), CGPoint(x:b-k,y:u), CGPoint(x:b,y:u+k),
                   CGPoint(x:b,y:v-k), CGPoint(x:b-k,y:v), CGPoint(x:a+k,y:v),
                   CGPoint(x:a,y:v-k), CGPoint(x:a,y:u+k)])
    path.closeSubpath()
    return path
}

struct Sheet {
    let bar: CGRect
    let side: Bool
    let slots: [CGRect]
    let tileCount: Int
    let roll: Angles
    let pressure: Angles
    let navy = Color(red: 0.018, green: 0.052, blue: 0.132)

    private func ridge(_ g: inout GraphicsContext, x: CGFloat, width: CGFloat,
                       leading: CGFloat, trailing: CGFloat, peak: CGFloat, mint: CGFloat) {
        // Each face has its own light ramp, with a sharp break at the apex.
        func stop(_ a: Ink, _ b: Ink, _ f: CGFloat) -> Gradient.Stop {
            .init(color: pigment(a, b, mint), location: f)
        }
        let stops = [
            stop([2,10,47], [1,37,54], 0),
            stop([6,47,169], [3,104,100], peak * 0.13),
            stop([15,87,248], [22,206,156], peak * 0.84),
            stop([85,171,255], [124,255,220], peak),
            stop([255,186,71], [201,255,230], peak),
            stop([255,120,14], [68,250,186], peak + 0.21 * (1 - peak)),
            stop([247,78,5], [24,214,156], peak + 0.78 * (1 - peak)),
            stop([97,22,13], [0,87,81], peak + 0.94 * (1 - peak)),
            stop([9,8,34], [0,41,56], 1)
        ]
        let start = CGPoint(x: x, y: bar.midY)
        let slope = (leading + (trailing - leading) * peak) / max(1, bar.midY)
        let d = width / (1 + slope * slope)
        let end = CGPoint(x: x + d, y: start.y - d * slope)
        var path = Path()
        path.addLines([CGPoint(x:x-leading,y:0), CGPoint(x:x+width-trailing,y:0),
                       CGPoint(x:x+width+trailing,y:bar.height), CGPoint(x:x+leading,y:bar.height)])
        path.closeSubpath()
        g.fill(path, with: .linearGradient(Gradient(stops: stops), startPoint:start, endPoint:end))
    }

    private func drawFolds(_ g: inout GraphicsContext) {
        let edges = Fold.divisions(length: bar.width, side: side)
        let active = slots.indices.filter { roll[$0] > 0 || pressure[$0] > 0 }
        let skews = edges.enumerated().map {
            Fold.slant($0.offset, x:$0.element, length:bar.width, thickness:bar.height)
        }
        for (i,x) in edges.dropLast().enumerated() {
            let w = edges[i+1] - x
            let middle = x + w / 2
            let k = CGFloat(i+1)
            let rest = 0.58 + 0.33 * sin(k * 0.51 + 0.6) + 0.055 * cos(k * 0.82)
            var wave: CGFloat = 0
            for a in active {
                wave = max(wave, Fold.wave(abs(middle - slots[a].midX), roll[a]))
            }
            let peak = Fold.crest(rest, wave, 0, 0)
            ridge(&g, x:x, width:w, leading:skews[i], trailing:skews[i+1], peak:peak, mint:0)

            for a in active {
                let r = slots[a]
                let area = a < tileCount ? CGRect(x: r.minX - (side ? 3 : 5), y: 0,
                    width: r.width + (side ? 6 : 10), height: bar.height) : r.insetBy(dx:-2,dy:-2)
                guard x < area.maxX + 16, x + w > area.minX - 16 else { continue }
                let distance = min(1, abs(middle - area.midX) / (area.width * 0.5 + 9))
                let mint = max(Fold.mint(distance, roll[a]), pressure[a])
                guard mint > 0 else { continue }
                let turn = Fold.crest(rest, wave, mint, pressure[a])
                var local = g
                local.clip(to: a < tileCount ? Path(area) : cut(area, 6))
                ridge(&local, x:x, width:w, leading:skews[i], trailing:skews[i+1], peak:turn, mint:mint)
            }
        }
    }

    // The flutes run over the shoulder of the recess. Four mitres
    // change the lighting direction at the ends, retaining the same ink.
    private func shoulder(_ g: inout GraphicsContext, rect r: CGRect, cut k: CGFloat,
                          depth: CGFloat, end: CGFloat, press: CGFloat) {
        let x = r.minX, X = r.maxX, y = r.minY, Y = r.maxY
        let d = min(depth, max(0, y), max(0, bar.height - Y))
        let e = min(end, x, bar.width-X)
        let a = k / 2
        let inner: [CGPoint] = [
            .init(x:x+k,y:y), .init(x:X-k,y:y), .init(x:X,y:y+k), .init(x:X,y:Y-k),
            .init(x:X-k,y:Y), .init(x:x+k,y:Y), .init(x:x,y:Y-k), .init(x:x,y:y+k)
        ]
        let outer: [CGPoint] = [
            .init(x:x+a,y:y-d), .init(x:X-a,y:y-d), .init(x:X+e,y:y+a), .init(x:X+e,y:Y-a),
            .init(x:X-a,y:Y+d), .init(x:x+a,y:Y+d), .init(x:x-e,y:Y-a), .init(x:x-e,y:y+a)
        ]
        let light = [-0.5, -0.27, 0.12, 0.31, 0.17, -0.08, -0.4, -0.62]
        for i in 0..<8 {
            let j = (i + 1) % 8
            let l = light[i] * (1 - 2 * press)
            let color = l > 0 ? Color.white : Color.black
            let start = CGPoint(x:(outer[i].x + outer[j].x)/2, y:(outer[i].y + outer[j].y)/2)
            let stop = CGPoint(x:(inner[i].x + inner[j].x)/2, y:(inner[i].y + inner[j].y)/2)
            guard start != stop else { continue }
            var face = Path()
            face.addLines([outer[i],outer[j],inner[j],inner[i]])
            face.closeSubpath()
            let sheen = Gradient(colors:[color.opacity(abs(l)*0.35), color.opacity(abs(l))])
            g.fill(face, with:.linearGradient(sheen, startPoint:start, endPoint:stop))
        }
    }

    func draw(_ g: inout GraphicsContext) {
        g.fill(Path(bar), with: .color(navy))
        drawFolds(&g)
        // A common rolled edge catches light across the whole sheet.
        let lip = Gradient(stops: [
            .init(color:.black.opacity(0.55), location:0),
            .init(color:.white.opacity(0.32), location:0.024),
            .init(color:.white.opacity(0), location:0.054),
            .init(color:.black.opacity(0.03), location:0.11),
            .init(color:.black.opacity(0.07), location:0.88),
            .init(color:.white.opacity(0.19), location:0.955),
            .init(color:.black.opacity(0.63), location:1)
        ])
        g.fill(Path(bar), with:.linearGradient(lip, startPoint:.zero, endPoint:CGPoint(x:0,y:bar.height)))
        let edge = Gradient(colors:[.black.opacity(0.54),.white.opacity(0.22),.white.opacity(0)])
        let cap = min(4, bar.width / 2)
        for x in [bar.minX, bar.maxX] {
            let inside = x == 0 ? cap : -cap
            let end = CGRect(x:min(x, x + inside), y:0, width:cap, height:bar.height)
            g.fill(Path(end), with:.linearGradient(edge, startPoint:CGPoint(x:x,y:0),
                                                 endPoint:CGPoint(x:x+inside,y:0)))
        }
        for (i,r) in slots.enumerated() where !r.isEmpty {
            let button = i >= tileCount
            let rect = button ? r.insetBy(dx:r.width * 0.075, dy:r.height * 0.075) : Fold.window(r, side:side)
            let corner: CGFloat = button ? 4 : min(7, rect.height * 0.12)
            let face = cut(rect, corner)
            let endRoom = (side ? 3.0 : 5.0) + (r.width - rect.width) / 2
            shoulder(&g, rect:rect, cut:corner, depth:button ? 2 : 3.8,
                     end:button ? 2.0 : endRoom, press:pressure[i])
            g.fill(face, with:.color(navy))
        }
    }
}
