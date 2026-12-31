import DockMagicKit
import SwiftUI

struct ObsidianFlowSkin: DockSkin {
    let id = "obsidian-flow"
    let name = "Obsidian Flow"
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 0) }
    var colors: SkinColors {
        SkinColors(palette: .obsidian, hover: .clear,
                   pressed: .white.opacity(0.055), selected: .white.opacity(0.07),
                   text: .white, secondaryText: .white.opacity(0.92),
                   separator: .white.opacity(0.48))
    }

    static func phase(_ seconds: Double) -> Double? {
        let t = seconds.truncatingRemainder(dividingBy: 54)
        return t >= 0 && t < 16 ? t / 16 : nil
    }

    static func sweep(_ length: CGFloat, _ f: Double) -> (CGFloat, CGFloat) {
        let radius = min(240, length*0.27)
        return ((length + 2*radius)*f - radius, radius)
    }

    static func cuts(_ width: CGFloat, _ h: CGFloat) -> [(CGFloat, CGFloat, CGFloat, Bool, CGFloat)] {
        guard h > 0, width > 0 else { return [] }
        var result: [(CGFloat, CGFloat, CGFloat, Bool, CGFloat)] = []
        var x = -0.55 * h
        var seed: UInt64 = 1729
        func sample() -> CGFloat {
            seed = (seed * 48271) % 2147483647
            return CGFloat(seed) / 2147483647
        }
        while x < width {
            let span = h * (1.74 + sample() * 2.36)
            let depth = h * (0.43 + sample() * 0.55)
            result.append((x,span,depth,sample() > 0.51, sample()))
            x += span * (0.56 + sample() * 0.39)
        }
        return result
    }

    static func glint(_ r: CGRect, _ h: CGFloat) -> CGRect {
        r.insetBy(dx:-2,dy:-max(5,h*0.15))
    }

    func background(_ c: SkinContext) -> some View {
        ZStack {
            Canvas { g, size in
                let side = c.edge != .bottom
                let w = side ? size.height : size.width
                let h = side ? size.width : size.height
                guard h > 0 else { return }
                func local(_ r: CGRect) -> CGRect {
                    guard side else { return r }
                    return CGRect(x: r.minY, y: c.edge == .left ? h-r.maxX : r.minX,
                                  width: r.height, height: r.width)
                }
                if side {
                    g.translateBy(x: c.edge == .left ? h : 0, y: 0)
                    g.rotate(by: .degrees(90))
                    if c.edge == .right { g.scaleBy(x: 1, y: -1) }
                }
                let slab = Path(CGRect(x: 0,y: 0,width: w,height: h))
                let silver = Color(red: 0.86, green: 0.90, blue: 0.94)
                let olive = Color(red: 0.69, green: 0.73, blue: 0.42)
                g.fill(slab, with: .color(Color(red:0.018,green:0.021,blue:0.026)))
                var focus: CGRect?
                if let i = c.pressedIndex ?? c.hoveredIndex, c.tiles.indices.contains(i) {
                    focus = c.tiles[i]
                } else {
                    switch c.pressedControl ?? c.hoveredControl {
                    case .add: focus = c.addButton
                    case .settings: focus = c.settingsButton
                    case .pin: focus = c.pinButton
                    default: break
                    }
                }
                var outside = g
                var protected = Path()
                for frame in c.occupied { protected.addRect(local(frame)) }
                outside.clip(to:protected,options:.inverse)

                // A steep shoulder rolls into a longer, shallow break. Both ends
                // terminate beyond the stone, leaving no radial seams.
                func scar(_ x: CGFloat, _ span: CGFloat, _ depth: CGFloat,
                          _ bottom: Bool, _ skew: CGFloat) -> Path {
                    let y = bottom ? h+1 : -1
                    let d = bottom ? -depth : depth
                    let peak = x + span*(0.21 + 0.56*skew)
                    var p = Path()
                    p.move(to:CGPoint(x:x,y:y))
                    p.addCurve(to:CGPoint(x:peak,y:y+d),
                               control1:CGPoint(x:x+span*0.025,y:y+d*0.68),
                               control2:CGPoint(x:peak-(peak-x)*0.56,y:y+d*1.04))
                    p.addCurve(to:CGPoint(x:x+span,y:y),
                               control1:CGPoint(x:peak+(x+span-peak)*0.51,y:y+d*0.96),
                               control2:CGPoint(x:x+span*0.89,y:y+d*0.37))
                    return p
                }
                var ridges: [Path] = []
                for (i,cut) in Self.cuts(w,h).enumerated() {
                    let (x,span,d,below,k) = cut
                    let lip = scar(x,span,d,below,k)
                    ridges.append(lip)
                    let a = CGPoint(x:x,y:below ? h : 0)
                    let b = CGPoint(x:x+span,y:below ? 0 : h)
                    g.fill(lip,with:.linearGradient(Gradient(colors:[
                        Color(white:0.14),Color(white:0.029),.black,Color(white:0.115)]),
                        startPoint:a,endPoint:b))
                    let inside = scar(x+span*(0.035+k*0.16),span*(0.72+k*0.07),
                                      d*(0.56+0.25*k),below,k*0.8)
                    g.fill(inside,with:.color(.black.opacity(0.57)))
                    ridges.append(inside)
                    let fine = scar(x+span*0.015,span*0.92,d*(0.87+0.08*k),below,k)
                    let edges: [Path] = i%3 == 1 ? [lip,inside] : [lip,inside,fine]
                    for (j,line) in edges.enumerated() {
                        let tint = j == 1 ? olive : silver
                        g.stroke(line,with:.linearGradient(Gradient(colors:[
                            tint.opacity(0.19),tint.opacity(0.06),tint.opacity(0.18),.clear]),
                            startPoint:a,endPoint:b),lineWidth:j == 0 ? 0.85 : 0.55)
                        outside.stroke(line,with:.color(tint.opacity(j == 0 ? 0.67 : 0.48)),
                                       lineWidth:j == 0 ? 0.95 : 0.72)
                    }
                }
                // Wide reflections share a single surface across the separate breaks.
                for (x,span,d,below,k) in [(-0.32,0.83,0.67,false,0.36),
                                           (0.18,1.04,0.44,true,0.83),
                                           (0.72,0.62,0.85,false,0.25)] {
                    let curve = scar(x*w,span*w,d*h,below,k)
                    g.fill(curve,with:.linearGradient(Gradient(colors:[
                        silver.opacity(0.15),silver.opacity(0.055),.clear]),
                        startPoint:CGPoint(x:x*w,y:below ? h : 0),
                        endPoint:CGPoint(x:(x+span)*w,y:below ? 0 : h)))
                }
                if let focus {
                    let r = local(focus)
                    var flash = outside
                    flash.clip(to:Path(Self.glint(r,h)))
                    for ridge in ridges {
                        flash.stroke(ridge,with:.color(.white.opacity(0.94)),lineWidth:1.28)
                    }
                    // Skimming fractures lie in the exposed margins only.
                    for (offset,fraction,lower,k) in [(0.03,0.65,false,0.23),(0.95,0.59,true,0.81)] {
                        let gap = lower ? h-r.maxY : r.minY
                        let span = min(h*1.37,r.width*fraction)
                        let x = r.minX + (r.width-span)*offset
                        let depth = max(2,gap+0.4)
                        let edge = scar(x,span,depth,lower,k)
                        flash.stroke(edge,with:.color(.white.opacity(0.98)),lineWidth:1.25)
                        let echo = scar(x+span*0.13,span*0.71,depth*0.68,lower,k*0.8)
                        flash.stroke(echo,with:.color(silver.opacity(0.8)),lineWidth:0.7)
                    }
                }
                g.fill(Path(CGRect(x:0,y:0,width:w,height:1)),with:.color(.white.opacity(0.92)))
                g.fill(Path(CGRect(x:0,y:h-0.6,width:w,height:0.6)),with:.color(silver.opacity(0.48)))
            }
            DMAnimation(c, fps: 8) { t in
                if let f = Self.phase(t) {
                    Canvas { g, size in
                        let side = c.edge != .bottom
                        let length = side ? size.height : size.width
                        let (center, radius) = Self.sweep(length, f)
                        func point(_ x: CGFloat) -> CGPoint {
                            side ? CGPoint(x: x*0.32,y:x+center) : CGPoint(x:x+center,y:x*0.32)
                        }
                        g.fill(Path(CGRect(origin:.zero,size:size)),with:.linearGradient(
                            Gradient(colors:[.clear,.white.opacity(0.02),.white.opacity(0.085),.white.opacity(0.033),.clear]),
                            startPoint:point(-radius),endPoint:point(radius)))
                    }
                }
            }
        }.clipped()
    }
}
