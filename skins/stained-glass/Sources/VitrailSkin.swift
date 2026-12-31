import DockMagicKit
import SwiftUI

struct VitrailSkin: DockSkin {
    let id = "vitrail"
    let name = "Stained Glass"
    var colors: SkinColors {
        SkinColors(palette: .midnight, hover: .clear, pressed: .black.opacity(0.13),
                   selected: .black.opacity(0.12), text: .white,
                   secondaryText: Color(white: 0.96), separator: .white.opacity(0.72))
    }

    func background(_ c: SkinContext) -> some View {
        Canvas { g, size in
            let step = max(10, min(size.width, size.height) / 3.6)
            let cols = Int(ceil(size.width / step)) + 2
            let rows = Int(ceil(size.height / step)) + 2
            var focus: CGRect?
            if let i = c.pressedIndex ?? c.hoveredIndex, c.tiles.indices.contains(i) {
                focus = c.tiles[i]
            }
            switch c.pressedControl ?? c.hoveredControl {
            case .add: focus = c.addButton
            case .settings: focus = c.settingsButton
            case .pin: focus = c.pinButton
            default: break
            }
            let bounds = CGRect(origin: .zero, size: size)
            g.fill(Path(bounds), with: .color(.black))
            var seeds = [CGPoint]()
            for y in 0..<rows {
                for x in 0..<cols {
                    let k = x + y * 7919
                    seeds.append(CGPoint(x: (CGFloat(x) - 0.94 + random(k)*0.88)*step,
                                         y: (CGFloat(y) - 0.94 + random(k+823)*0.88)*step))
                }
            }
            for i in seeds.indices {
                let p = seeds[i]
                let x = i % cols, y = i / cols
                var polygon = [CGPoint(x: -2, y: -2), CGPoint(x: 2, y: -2),
                               CGPoint(x: 2, y: 2), CGPoint(x: -2, y: 2)]
                // Clip in local units against neighbouring perpendicular bisectors.
                for v in max(0,y-3)...min(rows-1,y+3) {
                    for u in max(0,x-3)...min(cols-1,x+3) {
                        let j = u + v*cols
                        if i == j { continue }
                        let q = seeds[j]
                        let dx = (q.x-p.x)/step, dy = (q.y-p.y)/step
                        let d = (dx*dx + dy*dy)/2
                        if d > 4.5 { continue }
                        var clipped = [CGPoint]()
                        guard var a = polygon.last else { continue }
                        var da = a.x*dx + a.y*dy - d
                        for b in polygon {
                            let db = b.x*dx + b.y*dy - d
                            if (da > 0) != (db > 0) {
                                let t = da/(da-db)
                                clipped.append(CGPoint(x:a.x+t*(b.x-a.x), y:a.y+t*(b.y-a.y)))
                            }
                            if db <= 0 { clipped.append(b) }
                            a = b
                            da = db
                        }
                        polygon = clipped
                    }
                }
                var path = Path()
                path.addLines(polygon.map { CGPoint(x:p.x+$0.x*step, y:p.y+$0.y*step) })
                path.closeSubpath()
                guard path.boundingRect.intersects(bounds) else { continue }
                let k = x + y*7919
                let hues: [Double] = [0.61,0.54,0.46,0.72,0.96,0.08,0.12,0.65,0.88,0.59]
                let hue = hues[Int(random(k+359)*CGFloat(hues.count))]
                var light = 0.0
                if let f = focus {
                    let dx = max(0, abs(p.x-f.midX)-f.width/2)
                    let dy = max(0, abs(p.y-f.midY)-f.height/2)
                    light = Double(min(1, max(0, 1.45-hypot(dx,dy)/(step*1.35))))
                }
                let power = min(1, 0.64 + 0.21*Double(random(k+114)) + light*0.52)
                let glow = Color(hue:hue, saturation:0.73-light*0.47, brightness:power)
                let body = Color(hue:hue, saturation:0.94-light*0.21, brightness:power*(0.76+light*0.24))
                let rim = Color(hue:hue, saturation:0.96, brightness:power*(0.29+light*0.3))
                let center = CGPoint(x:p.x-step*0.13, y:p.y-step*0.17)
                g.fill(path, with:.radialGradient(Gradient(colors:[glow,body,rim]), center:center,
                                                  startRadius:0, endRadius:step*0.86))
                let lead = max(1.3, step*0.092)
                var glass = g
                glass.clip(to:path)
                glass.stroke(path, with:.linearGradient(Gradient(colors:[.white.opacity(0.48),.clear,.black.opacity(0.4)]),
                              startPoint:center, endPoint:p), lineWidth:lead+1.25)
                g.stroke(path, with:.color(Color(white:0.022)), style:StrokeStyle(lineWidth:lead,lineJoin:.round))
            }
            for frame in c.occupied {
                let rect = frame.insetBy(dx:1,dy:1)
                let pane = Path(roundedRect:rect, cornerRadius:min(10,rect.height*0.28,rect.width*0.28))
                g.fill(pane, with:.color(Color(red:0.012,green:0.014,blue:0.065).opacity(0.69)))
                if frame == focus {
                    var halo = g
                    halo.clip(to:pane)
                    halo.blendMode = .plusLighter
                    for width in [0.44, 0.27, 0.13] {
                        halo.stroke(pane, with:.color(.white.opacity(0.09)), lineWidth:step*width)
                    }
                }
            }
        }
    }

    private func random(_ seed: Int) -> CGFloat {
        let v = sin(Double(seed)*12.9898+78.233)*43758.5453
        return CGFloat(v-floor(v))
    }
}
