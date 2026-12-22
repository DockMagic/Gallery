import DockMagicKit
import SwiftUI

struct AfterShowerSkin: DockSkin {
    let id = "after-shower"
    let name = "After Shower"
    var colors: SkinColors {
        SkinColors(hover: .clear, pressed: .clear, selected: .blue.opacity(0.08),
                   text: Color(red: 0.035, green: 0.15, blue: 0.29),
                   secondaryText: Color(red: 0.045, green: 0.17, blue: 0.32),
                   separator: .blue.opacity(0.42))
    }
    func background(_ c: SkinContext) -> some View { Sky(c: c) }
}

struct Sky: View {
    let c: SkinContext
    static let bands = [0xff6267, 0xff993c, 0xffdf38, 0x38cf89, 0x349bff, 0x9962ef]
    static func drift(_ time: Double, _ i: Int) -> CGFloat {
        sin(time * (0.072 + Double(i % 3) * 0.012) + Double(i) * 2.4)
    }

    static func foot(_ r: CGRect, _ echo: Bool, _ f: CGFloat) -> CGFloat {
        min(r.width, r.height * 4) * (echo ? f * 0.038 : 0.085 + f * 0.1)
    }

    static let hoverWash = 0.32

    static func cloudSlots(_ tiles: [CGRect], side: Bool) -> [CGRect] {
        guard let first = tiles.first else { return [] }
        let length = side ? first.width : first.height
        let area = tiles.reduce(CGRect.null) { $0.union($1) }
        let width = min(length * (side ? 0.59 : 1.05), area.width * 0.72, area.height * 1.1)
        let count = min(side ? 2 : 3, max(1,Int((side ? area.height : area.width)/(length*(side ? 3 : 8)))))
        var slots = [CGRect]()
        for i in 0..<count {
            let u = (CGFloat(i)+0.5)/CGFloat(count)
            let target = side ? area.minY + u*area.height : area.minX + u*area.width
            let gaps = zip(tiles,tiles.dropFirst()).map { a,b in
                side ? (a.maxY+b.minY)/2 : (a.maxX+b.minX)/2
            }
            let center = gaps.min { abs($0-target) < abs($1-target) } ?? target
            let near = abs(center-target) < length*1.5 ? center : target
            let x = side ? area.midX : min(area.maxX-width*0.64,max(area.minX+width*0.64,near))
            let y = side ? min(area.maxY-width*0.31,max(area.minY+width*0.31,near)) : area.maxY-width*0.26
            slots.append(CGRect(x:x-width/2,y:y-width/2,width:width,height:width))
        }
        return slots
    }

    // Each ribbon has nested cubic boundaries, so even a shallow bow has a full spectrum at its feet.
    func bow(_ g: inout GraphicsContext, _ r: CGRect, strength: Double) {
        for echo in [true, false] {
            func curve(_ step: Int) -> [CGPoint] {
                let f = CGFloat(step) / 6
                if side {
                    let dx = r.width * (echo ? 0.095*f : 0.13+0.18*f)
                    let dy = min(r.height*0.55,r.width) * (echo ? 0.22*f : 0.33+0.39*f)
                    let y = r.minY+dy
                    let left = r.minX+dx, right = r.maxX-dx
                    let shoulder = min((r.maxY-y)*0.55,r.width*0.95)
                    let tangent = (right-left)*0.48
                    return [CGPoint(x:left,y:r.maxY),CGPoint(x:left,y:y+shoulder),
                            CGPoint(x:r.midX-tangent,y:y),CGPoint(x:r.midX,y:y),
                            CGPoint(x:r.midX+tangent,y:y),CGPoint(x:right,y:y+shoulder),
                            CGPoint(x:right,y:r.maxY)]
                }
                let inset = Self.foot(r, echo, f) / r.width
                let top = echo ? f * 0.155 : 0.23 + f * 0.34
                let y = r.maxY - r.height * (1 - top) * 4 / 3
                let x = r.width * inset
                return [CGPoint(x: r.minX+x,y: r.maxY), CGPoint(x: r.minX+x+r.width*0.085,y: y),
                        CGPoint(x: r.maxX-x-r.width*0.085,y: y), CGPoint(x: r.maxX-x,y: r.maxY)]
            }
            var layer = g
            layer.opacity = strength * (echo ? 0.62 : 1)
            layer.drawLayer { layer in
                for i in 0..<6 {
                    let a = curve(i), b = curve(i+1)
                    var p = Path()
                    p.move(to: a[0])
                    p.addCurve(to: a[3], control1: a[1], control2: a[2])
                    if side {
                        p.addCurve(to:a[6],control1:a[4],control2:a[5])
                        p.addLine(to:b[6])
                        p.addCurve(to:b[3],control1:b[5],control2:b[4])
                    } else {
                        p.addLine(to:b[3])
                    }
                    p.addCurve(to: b[0], control1: b[2], control2: b[1])
                    p.closeSubpath()
                    let rgb = Self.bands[echo ? 5-i : i]
                    let color = Color(red: Double(rgb >> 16)/255, green: Double(rgb >> 8 & 255)/255, blue: Double(rgb & 255)/255)
                    layer.fill(p, with: .color(color))
                    layer.stroke(p, with: .color(color), lineWidth: 0.45)
                }
            }
        }
    }

    var side: Bool { c.edge != .bottom }
    var field: CGRect { c.tiles.reduce(CGRect.null) { $0.union($1) } }
    var active: Int? { c.pressedIndex ?? c.hoveredIndex }

    var body: some View {
        ZStack {
            LinearGradient(colors: [Color(red: 0.37, green: 0.76, blue: 0.99),
                                    Color(red: 0.82, green: 0.95, blue: 1)], startPoint: .top, endPoint: .bottom)
            Canvas { g, size in
                let w = size.width, h = size.height
                let bottom = [c.settingsButton,c.addButton,c.pinButton,c.separator].compactMap { $0?.maxY }.max() ?? 0
                let depth = min(7, (side ? w : h) * 0.14, max(0,h-bottom)*0.94)
                for front in [false,true] {
                    var p = Path()
                    p.move(to: CGPoint(x: 0,y: h))
                    let count = max(16,Int(w/5))
                    for i in 0...count {
                        let x = w * CGFloat(i)/CGFloat(count)
                        let wave = sin(x / min(42,w/6) + (front ? 3 : 0))
                        p.addLine(to: CGPoint(x: x,y: h-depth*((front ? 0.47 : 0.82)+0.23*wave)))
                    }
                    p.addLine(to: CGPoint(x: w,y: h))
                    g.fill(p, with: .color(front ? Color(red: 0.32,green: 0.76,blue: 0.36) : Color(red: 0.65,green: 0.88,blue: 0.38)))
                }
                guard !c.tiles.isEmpty else { return }
                let arch = side ? CGRect(x:0.5,y:field.minY,width:w-1,height:field.height)
                                : CGRect(x:field.minX,y:1,width:field.width,height:h-depth-1)
                bow(&g, arch, strength: side ? 0.81 : 0.49)
                if let i = active, c.tiles.indices.contains(i) {
                    var local = g
                    local.clip(to: Path(c.tiles[i].insetBy(dx:side ? -w : 0,dy:side ? 0 : -h)))
                    bow(&local, arch, strength: 1)
                }
            }
            let slots = Self.cloudSlots(c.tiles,side:side)
            DMAnimation(c, fps: 6) { time in
                Canvas { g, _ in
                    for (i,slot) in slots.enumerated() {
                        let width = slot.width
                        let x = slot.midX + Self.drift(time,i)*width*0.12
                        let y = slot.midY
                        var cloud = Path()
                        for (dx,dy,r) in [(-0.32,0.035,0.18),(-0.087,-0.05,0.245),(0.14,0.0,0.185),(0.335,0.05,0.165)] {
                            cloud.addEllipse(in: CGRect(x:x+(dx-r)*width,y:y+(dy-r)*width,width:2*r*width,height:2*r*width))
                        }
                        cloud.addEllipse(in:CGRect(x:x-width*0.32,y:y-width*0.12,width:width*0.63,height:width*0.34))
                        let shade = Gradient(colors:[.white,.white.opacity(0.93),Color(red:0.63,green:0.82,blue:0.98).opacity(0.58)])
                        g.fill(cloud,with:.linearGradient(shade,startPoint:CGPoint(x:x,y:y-width*0.29),endPoint:CGPoint(x:x,y:y+width*0.22)))
                        for (dx,dy,r) in [(-0.1,-0.15,0.17),(0.15,-0.07,0.12),(-0.32,0,0.11)] {
                            let light = CGPoint(x:x+width*dx,y:y+width*dy)
                            g.fill(cloud,with:.radialGradient(Gradient(colors:[.white,.white.opacity(0)]),center:light,startRadius:0,endRadius:width*r))
                        }
                    }
                }
            }
            Canvas { g, _ in
                for (i,t) in c.tiles.enumerated() {
                    let p = Path(roundedRect:t,cornerRadius:min(9,min(t.width,t.height)*0.21))
                    g.fill(p,with:.color(.white.opacity(active == i ? Self.hoverWash : (side ? 0.52 : 0.62))))
                    g.stroke(p,with:.color(active == i ? Color.blue.opacity(c.pressedIndex == i ? 0.85 : 0.42) : .white.opacity(0.38)),lineWidth:active == i ? 1.6 : 0.7)
                }
                for (control,frame) in [(SkinControl.add,c.addButton),(.settings,c.settingsButton),(.pin,c.pinButton)] {
                    if let f = frame, c.hoveredControl == control || c.pressedControl == control {
                        g.fill(Path(roundedRect:f,cornerRadius:5),with:.color(.white.opacity(c.pressedControl == control ? 0.95 : 0.65)))
                    }
                }
            }
        }
    }
}
