import SwiftUI
import DockMagicKit

private func ink(_ n: Int) -> Color {
    Color(red: Double(n >> 16)/255, green: Double(n >> 8 & 255)/255, blue: Double(n & 255)/255)
}

struct BuonFrescoSkin: DockSkin {
    let id = "buon-fresco"
    let name = "Buon Fresco"
    var shell: SkinShell { .bare }
    var colors: SkinColors {
        SkinColors(hover: .clear, pressed: .clear, selected: .clear,
                   text: ink(0x321d14), secondaryText: ink(0x543324), separator: ink(0x79533c))
    }
    func background(_ c: SkinContext) -> some View { Wall(c:c) }
}

private struct Sand {
    var seed: UInt64
    mutating func between(_ a: CGFloat, _ b: CGFloat) -> CGFloat {
        seed = seed &* 6364136223846793005 &+ 1442695040888963407
        return a + (b-a)*CGFloat(seed >> 40)/16777216
    }
}

// Split the bottom returns between the gap and the content inset.
struct Panel {
    let rect: CGRect
    let side: Bool
    let index: Int
    var outer: CGRect {
        rect.insetBy(dx: side ? 0.38 : -2.5, dy: side ? -1.28 : -1.15)
    }
    var face: CGRect {
        let x = side ? min(7.1,rect.width*0.137) : 2.25
        let y = min(side ? 3.8 : 4.7, rect.height*0.12)
        return rect.insetBy(dx:x, dy:y)
    }
    func travel(_ progress: CGFloat) -> CGFloat {
        let run = (side ? outer.height : outer.width) + 2
        return (progress-0.5)*run*1.52
    }
    func rule(_ fraction: CGFloat) -> Path {
        let box = outer.insetBy(dx:(face.minX-outer.minX)*fraction, dy:(face.minY-outer.minY)*fraction)
        return contour(box, index+17, 1-fraction)
    }
}

private func contour(_ r: CGRect, _ key: Int, _ amount: CGFloat) -> Path {
    var rng = Sand(seed:UInt64(key))
    var p = Path()
    let cut: CGFloat = 2+amount*2
    let corners = [CGPoint(x:r.minX,y:r.minY), CGPoint(x:r.maxX,y:r.minY),
                   CGPoint(x:r.maxX,y:r.maxY), CGPoint(x:r.minX,y:r.maxY)]
    for i in 0..<4 {
        let start = corners[i], end = corners[(i+1)%4]
        let length = max(1,hypot(end.x-start.x,end.y-start.y))
        let dx = (end.x-start.x)/length, dy = (end.y-start.y)/length
        func point(_ t: CGFloat,_ h: CGFloat) -> CGPoint {
            CGPoint(x:start.x+dx*t-dy*h,y:start.y+dy*t+dx*h)
        }
        if i == 0 { p.move(to:point(cut,0)) } else { p.addLine(to:point(cut,0)) }
        var d = cut
        while d < length-cut-5 {
            d += rng.between(8,21)
            if d >= length-cut { break }
            let h = rng.between(-0.36,0.36)*amount
            p.addLine(to:point(d,h))
        }
        p.addLine(to:point(length-cut,0))
        p.addLine(to:point(length-cut*0.28,cut*0.28))
    }
    p.closeSubpath()
    return p
}

private func patina(_ g: inout GraphicsContext, _ r: CGRect, _ key: Int) {
    var rng = Sand(seed:UInt64(key+101))
    for _ in 0..<Int(r.width*r.height/150) {
        let pt = CGPoint(x:rng.between(r.minX,r.maxX),y:rng.between(r.minY,r.maxY))
        let color = rng.between(0,1)<0.5 ? ink(0x854526) : ink(0xfff6ce)
        let radius = rng.between(4,16)
        g.fill(Path(ellipseIn:CGRect(x:pt.x-radius,y:pt.y-radius,width:2*radius,height:2*radius)),
               with:.radialGradient(Gradient(colors:[color.opacity(0.27),color.opacity(0)]),center:pt,startRadius:0,endRadius:radius))
    }
    for i in 0..<4 {
        var dust = Path()
        for _ in 0..<Int(r.width*r.height/8) {
            let w = rng.between(0.35,1.6)
            dust.addRect(CGRect(x:rng.between(r.minX,r.maxX),y:rng.between(r.minY,r.maxY),width:w,height:w*0.68))
        }
        g.fill(dust,with:.color((i%2 == 0 ? ink(0xfff6ce) : ink(0x623522)).opacity(0.24)))
    }
}

private func pigment(_ g: inout GraphicsContext, _ panel: Panel, fresh: Bool, down: Bool) {
    let r = panel.outer
    let red = fresh ? (down ? 0x9c260c : 0xf23806) : 0xb96142
    let green = fresh ? (down ? 0x07493b : 0x009660) : 0x738c65
    let layers: [(CGFloat,Int)] = [(0,0x815139),(0.065,red),(0.49,0xf6d99e),(0.55,green),(0.96,0x56573c)]
    for (depth,n) in layers {
        g.fill(panel.rule(depth),with:.color(ink(n)))
    }
    let face = panel.rule(1)
    g.fill(face,with:.linearGradient(Gradient(colors:[ink(0xfff2d5),ink(0xf6e6c6)]), startPoint:r.origin,endPoint:CGPoint(x:r.minX,y:r.maxY)))
    var ring = panel.rule(0)
    ring.addPath(face)
    g.clip(to:ring,style:FillStyle(eoFill:true))
    g.fill(Path(r.insetBy(dx:-1,dy:-1)),with:.linearGradient(Gradient(stops:[
        .init(color:.white.opacity(down ? 0 : 0.26),location:0),
        .init(color:.clear,location:0.1),.init(color:.clear,location:0.86),
        .init(color:ink(0x481c08).opacity(down ? 0.1 : 0.32),location:1)
    ]),startPoint:r.origin,endPoint:CGPoint(x:r.minX,y:r.maxY)))
    if !fresh { patina(&g,r,panel.index) }
    var rng = Sand(seed:UInt64(panel.index+65))
    for i in 0..<4 {
        let horizontal = i%2 == 0
        let length = horizontal ? r.width : r.height
        var d = rng.between(5, min(32,length*0.65))
        while d < length-6 {
            var chip = Path()
            let size = rng.between(3,9)
            let depth = rng.between(1.4,4.6) * (fresh ? 0.60 : 1)
            let x = i == 1 ? r.maxX : r.minX
            let y = i == 2 ? r.maxY : r.minY
            let sign: CGFloat = i == 1 || i == 2 ? -1 : 1
            for (a,b) in [(0.0,-1.0),(0.16,0.61),(0.47,0.5),(0.58,1),(0.87,0.68),(1,-1)] {
                let t = d+size*a, h = depth*b*sign
                let v = CGPoint(x:x+(horizontal ? t : h),y:y+(horizontal ? h : t))
                if a == 0 { chip.move(to:v) } else { chip.addLine(to:v) }
            }
            chip.closeSubpath()
            g.stroke(chip,with:.color(ink(0x643c24).opacity(0.6)),lineWidth:0.85)
            g.fill(chip,with:.color(ink(0xe3c194)))
            d += rng.between(19,52)
        }
    }
}

// Generate the silhouette and the exposed backing from the same broken ledges.
struct Plaster {
    var edge = Path()
    var backing = Path()
    init(_ r: CGRect) {
        var rng = Sand(seed: 774)
        let corners = [CGPoint.zero, CGPoint(x:r.width,y:0), CGPoint(x:r.width,y:r.height), CGPoint(x:0,y:r.height)]
        for i in 0..<4 {
            let a = corners[i], b = corners[(i+1)%4]
            let length = max(1,hypot(b.x-a.x,b.y-a.y))
            let dx = (b.x-a.x)/length, dy = (b.y-a.y)/length
            func pt(_ d: CGFloat,_ h: CGFloat) -> CGPoint {
                CGPoint(x:a.x+dx*d-dy*h,y:a.y+dy*d+dx*h)
            }
            let start = pt(4,0.4)
            if i == 0 { edge.move(to:start) } else { edge.addLine(to:start) }
            var d: CGFloat = 4
            var next = rng.between(9,min(65,length*0.42))
            while d < length-8 {
                if d >= next && d < length-15 {
                    let span = min(length-d-5,rng.between(10,23))
                    let h = rng.between(2.8,4.75)
                    let rim = [pt(d,0.6),pt(d+span*0.18,h*0.43),pt(d+span*0.36,h*0.35),
                               pt(d+span*0.46,h),pt(d+span*0.69,h*0.85),pt(d+span*0.78,h*0.4),pt(d+span,0.4)]
                    for v in rim { edge.addLine(to:v) }
                    backing.move(to:pt(d-2,0))
                    backing.addLine(to:pt(d+span+2,0))
                    backing.addLine(to:pt(d+span*0.84,h*0.9))
                    backing.addLine(to:pt(d+span*0.67,h+1.6))
                    backing.addLine(to:pt(d+span*0.42,h+1.9))
                    backing.addLine(to:pt(d+span*0.29,h*0.78))
                    backing.addLine(to:pt(d+span*0.13,h*0.89))
                    backing.closeSubpath()
                    d += span
                    next = d+rng.between(49,134)
                } else {
                    d += rng.between(1.5,4)
                    edge.addLine(to:pt(d,rng.between(0.05,1.25)))
                }
            }
            edge.addLine(to:pt(length-4,0.5))
            edge.addLine(to:pt(length-2,rng.between(0.6,1.9)))
        }
        edge.closeSubpath()
    }
}

private func weatherEnd(_ g: inout GraphicsContext, _ c: SkinContext) {
    guard let add = c.addButton, let gear = c.settingsButton else { return }
    let b = add.union(gear)
    let side = c.edge != .bottom
    let centre = CGPoint(x:b.midX,y:b.midY)
    let patches: [(CGFloat,CGFloat,CGFloat,Int)] = [
        (-17,-9,19,0x97532c),(-13,11,16,0xffefbd),(14,-4,15,0xfff5c7),(16,12,12,0x9b572f)
    ]
    for (x,y,r,n) in patches {
        let p = CGPoint(x:centre.x+(side ? y : x), y:centre.y+(side ? x : y))
        g.fill(Path(CGRect(x:p.x-r,y:p.y-r,width:r*2,height:r*2)),
               with:.radialGradient(Gradient(colors:[ink(n).opacity(0.72),ink(n).opacity(0)]),center:p,startRadius:1,endRadius:r))
    }
    let x = side ? b.minX-5 : b.minX-8
    let y = side ? b.midY-4 : b.midY+7
    var peel = Path()
    peel.move(to:CGPoint(x:x-4,y:y-5))
    for (u,v) in [(0,-3),(3,-4),(4,0),(2,1),(1,5),(-3,6),(-2,2),(-5,1)] {
        peel.addLine(to:CGPoint(x:x+CGFloat(u),y:y+CGFloat(v)))
    }
    peel.closeSubpath()
    g.fill(peel.offsetBy(dx:0.5,dy:1),with:.color(ink(0xffe6b5)))
    g.fill(peel,with:.linearGradient(Gradient(colors:[ink(0x875037),ink(0xc48b52)]),
                                    startPoint:CGPoint(x:x,y:y-4),endPoint:CGPoint(x:x,y:y+5)))
}

private func fissures(_ g: inout GraphicsContext, _ c: SkinContext) {
    let side = c.edge != .bottom
    let length = side ? c.size.height : c.size.width
    let depth = side ? c.size.width : c.size.height
    var rng = Sand(seed:side ? 105 : 373)
    var safe = Path(CGRect(origin:.zero,size:c.size))
    for (i,t) in c.tiles.enumerated() {
        safe.addRect(Panel(rect:t,side:side,index:i).face.insetBy(dx:-0.6,dy:-0.6))
    }
    for b in [c.addButton,c.settingsButton,c.pinButton,c.separator].compactMap({$0}) {
        safe.addRect(b)
    }
    g.clip(to:safe,style:FillStyle(eoFill:true))
    func point(_ x:CGFloat,_ y:CGFloat) -> CGPoint {
        side ? CGPoint(x:y,y:x) : CGPoint(x:x,y:y)
    }
    func fracture(_ nodes:[CGPoint], _ branches:Int) {
        guard var a = nodes.first else { return }
        var line = Path()
        line.move(to:a)
        var forks = Path()
        for (i,b) in nodes.dropFirst().enumerated() {
            let count = max(2,Int(hypot(b.x-a.x,b.y-a.y)/2.6))
            for j in 1...count {
                let t = CGFloat(j)/CGFloat(count)
                let v = j == count ? b : CGPoint(x:a.x+(b.x-a.x)*t+rng.between(-1.25,1.25),
                                                y:a.y+(b.y-a.y)*t+rng.between(-1.1,1.1))
                line.addLine(to:v)
                if i < branches && j == count/2 {
                    forks.move(to:v)
                    let angle = rng.between(-3,3)
                    var q = v
                    for _ in 0..<Int(rng.between(3,7)) {
                        q.x += 2.6*cos(angle)+rng.between(-1.2,1.2)
                        q.y += 2.6*sin(angle)+rng.between(-1.2,1.2)
                        forks.addLine(to:q)
                    }
                }
            }
            a = b
        }
        g.stroke(line.offsetBy(dx:0.55,dy:0.45),with:.color(ink(0xffedbd).opacity(0.76)),lineWidth:0.9)
        g.stroke(line,with:.color(ink(0x482818).opacity(0.85)),lineWidth:0.75)
        g.stroke(forks,with:.color(ink(0x552c19).opacity(0.76)),lineWidth:0.54)
    }
    var i = 1
    while i+1 < c.tiles.count {
        let a = c.tiles[i], b = c.tiles[i+1]
        let mid = side ? (a.maxY+b.minY)/2 : (a.maxX+b.minX)/2
        let reverse = rng.between(0,1)>0.5
        func p(_ x:CGFloat,_ y:CGFloat) -> CGPoint { point(mid+x,reverse ? depth-y : y) }
        fracture([p(-rng.between(13,28),0),p(-6,4),p(1,depth*0.25),
                  p(-1.6,depth*0.53),p(2,depth*0.82),p(rng.between(6,21),depth-2)],Int(rng.between(1,4)))
        i += Int(rng.between(3,5))
    }
    fracture([point(0,depth*0.67),point(4,depth*0.42),point(3,6),point(18,1)],1)
    fracture([point(length-2,0),point(length-6,depth*0.32),point(length-4,depth*0.55),
              point(length-9,depth-5),point(length-21,depth)],2)
}

private struct Restoration: View {
    let panel: Panel
    let progress: CGFloat
    let down: Bool
    var body: some View {
        let r = panel.outer.insetBy(dx:-1,dy:-1)
        let vertical = panel.side
        let run = vertical ? r.height : r.width
        let delta = panel.travel(progress)
        Canvas { g,_ in
            g.translateBy(x:-r.minX,y:-r.minY)
            var ring = panel.rule(0)
            ring.addPath(panel.rule(1))
            g.clip(to:ring,style:FillStyle(eoFill:true))
            pigment(&g,panel,fresh:true,down:down)
        }
        .frame(width:r.width,height:r.height)
        .overlay {
            LinearGradient(colors:[.clear,ink(0xffbf3f).opacity(0.58),.clear],
                           startPoint:vertical ? .top : .leading,
                           endPoint:vertical ? .bottom : .trailing)
                .frame(width:vertical ? r.width : run*0.32,height:vertical ? run*0.32 : r.height)
                .offset(x:vertical ? 0 : delta,y:vertical ? delta : 0)
                .frame(width:r.width,height:r.height)
                .mask {
                    Canvas { g,_ in
                        g.translateBy(x:-r.minX,y:-r.minY)
                        var ring = panel.rule(0)
                        ring.addPath(panel.rule(1))
                        g.fill(ring,with:.color(.white),style:FillStyle(eoFill:true))
                    }.frame(width:r.width,height:r.height)
                }
        }
        .mask {
            LinearGradient(stops:[.init(color:.white,location:0.43),
                                  .init(color:.clear,location:0.57)],
                           startPoint:vertical ? .top : .leading,
                           endPoint:vertical ? .bottom : .trailing)
                .frame(width:vertical ? r.width : run*3,height:vertical ? run*3 : r.height)
                .offset(x:vertical ? 0 : delta,y:vertical ? delta : 0)
                .frame(width:r.width,height:r.height)
        }
        .offset(x:r.minX,y:r.minY)
    }
}

private struct Wall: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) var reduce
    var side: Bool { c.edge != .bottom }
    var body: some View {
        let plaster = Plaster(CGRect(origin:.zero,size:c.size))
        ZStack(alignment:.topLeading) {
            Canvas { g,size in
                let r = CGRect(origin:.zero,size:size)
                g.fill(Path(r),with:.color(ink(0xd8af7a)))
                patina(&g,r,11)
                weatherEnd(&g,c)
                for (i,t) in c.tiles.enumerated() {
                    var layer = g
                    pigment(&layer,Panel(rect:t,side:side,index:i),fresh:false,down:false)
                }
                for (button,hot,down) in [(c.addButton,c.hoveredControl == .add,c.pressedControl == .add),
                                          (c.settingsButton,c.hoveredControl == .settings,c.pressedControl == .settings),
                                          (c.pinButton,c.hoveredControl == .pin,c.pressedControl == .pin)] {
                    guard let b = button else { continue }
                    let seat = Path(ellipseIn:b.insetBy(dx:0.4,dy:0.4))
                    g.fill(seat,with:.color(ink(down ? 0xeaba80 : 0xffe8bb)))
                    g.stroke(seat,with:.color(ink(hot ? 0xd64113 : 0x975035)),lineWidth:1.6)
                }
            }
            if c.dockVisible || c.isPreview {
                ForEach(c.tiles.indices,id:\.self) { i in
                    let down = c.pressedIndex == i
                    let hot = c.hoveredIndex == i || down
                    Restoration(panel:Panel(rect:c.tiles[i],side:side,index:i),
                                progress:down ? 1 : (hot ? (c.isPreview ? 0.62 : 1) : 0),down:down)
                    .animation(reduce || c.isPreview || down ? nil : .easeInOut(duration:hot ? 1.18 : 3.8),value:hot)
                }
            }
            Canvas { g,_ in
                g.stroke(plaster.backing,with:.color(ink(0xffe1aa)),lineWidth:1.3)
                g.fill(plaster.backing,with:.color(ink(0x8f5535)))
                fissures(&g,c)
            }
        }
        .clipShape(plaster.edge)
    }
}
