import SwiftUI
import DockMagicKit

struct VelvetMossSkin: DockSkin {
    let id = "velvet-moss"
    let name = "Velvet Moss"
    var colors: SkinColors {
        SkinColors(palette: .evergreen, hover: .clear, pressed: .clear,
                   selected: .white.opacity(0.045), text: .white, secondaryText: .white,
                   separator: .white.opacity(0.8))
    }
    func background(_ c: SkinContext) -> some View { Garden(c: c) }
}

private func ink(_ n: Int) -> Color {
    Color(red: Double(n >> 16)/255, green: Double(n >> 8 & 255)/255, blue: Double(n & 255)/255)
}

struct MossMath {
    static func dew(_ t: Double, _ i: Int) -> Double {
        let p = (t + Double(i)*4.7).truncatingRemainder(dividingBy: 13)
        return p < 3 ? pow(sin(p * .pi / 3), 2) : 0
    }
    static func face(_ r: CGRect, _ a: CGFloat) -> CGRect {
        r.insetBy(dx: 1.6 + a, dy: 2.3 + a).offsetBy(dx: 0, dy: -0.8 + a*2)
    }
}

private func oval(_ x: CGFloat,_ y: CGFloat,_ w: CGFloat,_ h: CGFloat) -> Path {
    Path(ellipseIn: CGRect(x:x-w/2,y:y-h/2,width:w,height:h))
}

private func cushion(_ g: inout GraphicsContext, _ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ bright: Bool) {
    let colors = bright ? [0xc7ed70,0x72b639,0x245825] : [0x93bf47,0x387839,0x0c381f]
    g.fill(oval(x,y,r*2.3,r*2),with:.radialGradient(Gradient(colors:colors.map(ink)),
        center:CGPoint(x:x-r*0.3,y:y-r*0.58),startRadius:0,endRadius:r*1.45))
}

private struct Garden: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) var reduced
    var side: Bool { c.edge != .bottom }
    var blocked: [CGRect] { [c.addButton,c.settingsButton,c.pinButton,c.separator].compactMap{$0} }

    // Keep the cap within the two neighbouring bevels, away from the text baseline.
    var caps: [CGRect] {
        var result = [CGRect]()
        for (a,b) in zip(c.tiles,c.tiles.dropFirst()) {
            let gap = side ? b.minY-a.maxY : b.minX-a.maxX
            let d = min(side ? 16 : 17, gap+11, min(a.height,b.height)*0.43, min(a.width,b.width)*0.43)
            guard d >= 9 else { continue }
            let x = side ? (result.count%2 == 0 ? a.maxX-d/2+1 : a.minX+d/2-1) : a.maxX+gap/2
            let y = side ? a.maxY+gap/2 : a.maxY-d/2+2
            let box = CGRect(x:x-d/2,y:y-d/2,width:d,height:d)
            guard CGRect(origin:.zero,size:c.size).insetBy(dx:2,dy:2).contains(box),
                  !blocked.contains(where:{$0.insetBy(dx:-2,dy:-2).intersects(box)}) else { continue }
            if let last = result.last, (side ? y-last.midY : x-last.midX) < (side ? 135 : 190) { continue }
            result.append(box)
            if result.count == 4 { break }
        }
        // Search the end pockets beside the controls, including the two sides of the pin.
        let bounds = CGRect(origin:.zero,size:c.size).insetBy(dx:3,dy:3)
        let obstacles = blocked+c.tiles+result
        for d in stride(from:CGFloat(20),through:12,by:-1) {
            let inner = (c.addButton?.minX ?? bounds.maxX)-d-2
            let xs = side ? [bounds.minX+4,bounds.maxX-d-4] : [inner,bounds.minX+6,bounds.maxX-d-6]
            for x in xs {
                for y in [bounds.minY+1,bounds.maxY-d-1] {
                    let box = CGRect(x:x,y:y,width:d,height:d)
                    guard bounds.contains(box), !obstacles.contains(where:{$0.insetBy(dx:-1,dy:-1).intersects(box)}) else { continue }
                    return result+[box]
                }
            }
        }
        return result
    }

    var body: some View {
        let mushrooms = caps
        let drops = c.tiles.enumerated().compactMap { i,r -> CGPoint? in
            let pt = side ? CGPoint(x:r.minX+2,y:r.minY+6) : CGPoint(x:r.midX,y:r.minY)
            let box = CGRect(x:pt.x-4,y:pt.y-4,width:8,height:8)
            guard CGRect(origin:.zero,size:c.size).contains(box),
                  !(blocked+mushrooms).contains(where:{$0.intersects(box)}) else { return nil }
            return pt
        }
        ZStack(alignment:.topLeading) {
            Canvas { g,s in
                g.fill(Path(CGRect(origin:.zero,size:s)),with:.color(ink(0x092c1b)))
                for row in 0...Int(s.height/10)+1 {
                    for col in 0...Int(s.width/14)+1 {
                        let n = CGFloat(row*317+col*71)
                        let x = CGFloat(col)*14+5*sin(n)
                        let y = CGFloat(row)*10+4*cos(n*3)
                        let radius = 10+3*sin(n*7)
                        cushion(&g,x,y,radius,false)
                        for j in 0..<11 {
                            let k = n+CGFloat(j)*2.4
                            g.fill(oval(x+radius*cos(k)*0.7,y-2+radius*sin(k)*0.5,1.6,2.2),
                                   with:.color(ink(j%2 == 0 ? 0xcfea65 : 0x092d16).opacity(0.28)))
                        }
                    }
                }
            }
            if let divider = c.separator {
                Capsule().fill(ink(0x082515).opacity(0.68))
                    .frame(width:divider.width+4,height:divider.height+4)
                    .position(x:divider.midX,y:divider.midY)
            }
            ForEach(c.tiles.indices,id:\.self) { i in
                stone(c.tiles[i], c.hoveredIndex == i, c.pressedIndex == i, CGFloat(i)*2.3)
            }
            if let r = c.addButton { stone(r,c.hoveredControl == .add,c.pressedControl == .add) }
            if let r = c.settingsButton { stone(r,c.hoveredControl == .settings,c.pressedControl == .settings) }
            if let r = c.pinButton { stone(r,c.hoveredControl == .pin,c.pressedControl == .pin) }
            Canvas { g,_ in
                for box in mushrooms {
                    var local = g
                    local.translateBy(x:box.minX,y:box.minY)
                    local.scaleBy(x:box.width/12,y:box.height/12)
                    mushroom(&local)
                }
            }
            DMAnimation(c,fps:8) { t in
                Canvas { g,_ in
                    for (i,p) in drops.enumerated() {
                        let power = MossMath.dew(t,i)
                        if power <= 0 { continue }
                        var light = g
                        light.opacity = power
                        light.translateBy(x:p.x,y:p.y)
                        let r = 2+2*power
                        var star = Path()
                        star.move(to:CGPoint(x:0,y:-r))
                        for end in [CGPoint(x:r,y:0),CGPoint(x:0,y:r),CGPoint(x:-r,y:0),CGPoint(x:0,y:-r)] {
                            star.addQuadCurve(to:end,control:.zero)
                        }
                        light.fill(star,with:.color(.white))
                    }
                }
            }
        }
    }
    func stone(_ r: CGRect,_ hover: Bool,_ down: Bool,_ seed: CGFloat = 0) -> some View {
        let amount: CGFloat = down ? 1.2 : hover ? 1 : 0
        return Slate(amount:amount,seed:seed)
            .frame(width:r.width,height:r.height)
            .position(x:r.midX,y:r.midY)
            .animation(reduced ? nil : .easeInOut(duration:0.62),value:amount)
    }
}

private func mushroom(_ g: inout GraphicsContext) {
    g.fill(oval(6,10.5,9,3),with:.color(ink(0x122410)))
    g.fill(oval(6,8,4.8,7.5),with:.color(ink(0xffedbc)))
    var cap = Path()
    cap.move(to:CGPoint(x:0,y:6))
    cap.addCurve(to:CGPoint(x:12,y:6),control1:CGPoint(x:1,y:-2),control2:CGPoint(x:10,y:-2))
    cap.addQuadCurve(to:CGPoint(x:0,y:6),control:CGPoint(x:6,y:8))
    g.fill(cap,with:.linearGradient(Gradient(colors:[ink(0xffda73),ink(0xff551a),ink(0xa92615)]),
                                    startPoint:.zero,endPoint:CGPoint(x:1,y:7)))
    g.fill(oval(4,3,2.4,2),with:.color(.white))
    g.fill(oval(8.5,4.4,1.9,1.8),with:.color(.white))
}

// Sample a rounded, weathered perimeter. Limit the dips on the long axis
// so that even very wide stones still reach both ends of their widgets.
func slab(_ r: CGRect,_ seed: CGFloat) -> Path {
    func curve(_ u: CGFloat) -> CGFloat { (u < 0 ? -1 : 1)*pow(abs(u),r.width > r.height*2 ? 0.48 : 0.62) }
    let amplitude = min(2.6,min(r.width,r.height)*0.066)
    let count = 72
    var points = [CGPoint]()
    for i in 0..<count {
        let t = CGFloat(i)*2*CGFloat.pi/CGFloat(count)
        let drift = sin(3*t+seed)*0.54 + cos(7*t-seed)*0.31 + sin(13*t+seed)*0.15
        let x = r.midX + curve(cos(t))*(r.width/2-amplitude*(0.65+drift))
        let y = r.midY + curve(sin(t))*(r.height/2-amplitude*(0.62+drift))
        points.append(CGPoint(x:x,y:y))
    }
    func midpoint(_ i: Int) -> CGPoint {
        let a = points[i], b = points[(i+1)%count]
        return CGPoint(x:(a.x+b.x)/2,y:(a.y+b.y)/2)
    }
    var path = Path()
    path.move(to:midpoint(count-1))
    for i in points.indices { path.addQuadCurve(to:midpoint(i),control:points[i]) }
    path.closeSubpath()
    return path
}

private struct Slate: View, Animatable {
    var amount: CGFloat
    let seed: CGFloat
    var animatableData: CGFloat {
        get { amount }
        set { amount = newValue }
    }
    var body: some View {
        Canvas { g,size in
            let small = min(size.width,size.height)<25
            let a = min(amount,1)
            let r = MossMath.face(CGRect(origin:.zero,size:size),amount*(small ? 0.4 : 1))
            let path = slab(r,seed)
            g.stroke(path,with:.color(ink(0x051908).opacity(0.48)),lineWidth:5)
            g.stroke(path,with:.color(ink(0x0b1b11).opacity(0.72)),lineWidth:3)
            let lip = slab(r.offsetBy(dx:0,dy:small ? 1 : 2.4-amount*1.5),seed)
            g.stroke(lip,with:.color(ink(0x303431)),lineWidth:2)
            let rock = [0x696c69,0x555958,0x606465,0x494e4e].map{ink($0).opacity(0.91)}
            g.fill(path,with:.linearGradient(Gradient(colors:rock),startPoint:.zero,
                endPoint:CGPoint(x:size.width*0.08,y:size.height)))
            g.stroke(path,with:.linearGradient(Gradient(colors:[ink(0xc5c6b8),ink(0x787b75),ink(0x464a48)]),
                startPoint:.zero,endPoint:CGPoint(x:0,y:size.height)),lineWidth:1.35)
            if a > 0 {
                g.stroke(path,with:.color(ink(0xe0ff97).opacity(a)),lineWidth:small ? 1 : 2.6)
            }
            if !small {
                var flecks = g
                flecks.clip(to:path)
                for i in 0..<Int(size.width*size.height/24) {
                    let n = CGFloat(i)+seed
                    let x = size.width*abs(sin(n*123.4)*4321).truncatingRemainder(dividingBy:1)
                    let y = size.height*abs(cos(n*71.3)*1234).truncatingRemainder(dividingBy:1)
                    let pale = i%3 == 0
                    let shade = pale ? ink(0xfff4d7) : ink(0x151b19)
                    flecks.fill(oval(x,y,2.1+sin(n),1.4+0.55*cos(n)),with:.color(shade.opacity(pale ? 0.17 : 0.27)))
                }
                for corner in 0..<4 {
                    let x: CGFloat = corner%2 == 0 ? 0 : size.width
                    let y: CGFloat = corner<2 ? 0 : size.height
                    for j in 0..<4 {
                        let u = CGFloat(j)
                        let dx = 2+u*4
                        let dy = 1+(3-u)*2.5
                        let radius = 3.6+1.25*sin(seed+CGFloat(corner)*4+u)+a*2
                        let cx = x+(x==0 ? dx : -dx)
                        let cy = y+(y==0 ? dy : -dy)
                        cushion(&g,cx,cy,radius,false)
                        if a>0 {
                            var tip = g
                            tip.opacity = a
                            cushion(&tip,cx,cy,radius,true)
                        }
                    }
                }
            }
        }
    }
}
