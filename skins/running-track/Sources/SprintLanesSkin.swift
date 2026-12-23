import DockMagicKit
import SwiftUI

private let lime = Color(red: 0.75, green: 1, blue: 0.04)
private func blue(_ r: Double, _ g: Double, _ b: Double) -> Color {
    Color(red: r/255, green: g/255, blue: b/255)
}

struct SprintLanesSkin: DockSkin {
    let id = "sprint-lanes"
    let name = "Sprint Lanes"
    var shell: SkinShell { .bare }
    var colors: SkinColors {
        SkinColors(palette: .midnight, hover: .clear, pressed: .black.opacity(0.15),
                   text: .white, secondaryText: .white, separator: .white.opacity(0.8))
    }
    func background(_ c: SkinContext) -> some View { Track(c: c) }
}

struct LaneBox {
    let rect: CGRect
    let radius: CGFloat
    let unit: CGFloat
    init(_ tile: CGRect, side: Bool) {
        let u = min(2.2, side ? min(tile.width/49,tile.height/32) : min(tile.width,tile.height)/50)
        unit = u
        rect = tile.insetBy(dx: side ? 2.6*u : (tile.width > tile.height*1.3 ? -2.25 : -0.6)*u, dy: side ? (tile.height < tile.width*0.85 ? 0.25 : 1.6)*u : 3.9*u)
        radius = 10*u
    }
    // Clockwise from the beginning of the top straight.
    var path: Path {
        var p = Path()
        let r = radius
        let l = rect.minX, t = rect.minY, b = rect.maxY, h = rect.maxX
        p.move(to: CGPoint(x:l+r,y:t))
        for (i, center) in [CGPoint(x:h-r,y:t+r),CGPoint(x:h-r,y:b-r),
                            CGPoint(x:l+r,y:b-r),CGPoint(x:l+r,y:t+r)].enumerated() {
            p.addArc(center:center, radius:r, startAngle:.degrees(Double(i-1)*90),
                     endAngle:.degrees(Double(i)*90), clockwise:false)
        }
        p.closeSubpath()
        return p
    }
    // A bend takes 23% longer per point than a straight.
    func distance(_ phase: CGFloat) -> CGFloat {
        let x = rect.width - 2*radius, y = rect.height - 2*radius
        let a = radius * .pi / 2
        let length = 2*(x+y+2*a)
        var time = phase*(length + 4*a*0.23)
        var travelled: CGFloat = 0
        for (i,d) in [x,a,y,a,x,a,y,a].enumerated() {
            let cost: CGFloat = i%2 == 0 ? 1 : 1.23
            if time <= d*cost { return (travelled+time/cost)/length }
            time -= d*cost
            travelled += d
        }
        return 1
    }
    func draw(_ g: inout GraphicsContext, pressed: Bool) {
        let u = unit, p = path
        g.stroke(p.offsetBy(dx:0,dy:u),with:.color(blue(1,22,68).opacity(0.68)),lineWidth:2.7*u)
        let top = CGPoint(x:rect.midX,y:rect.minY)
        let bottom = CGPoint(x:rect.midX,y:rect.maxY)
        g.fill(p,with:.linearGradient(Gradient(colors: pressed ? [blue(3,26,61),blue(8,53,101)] :
            [blue(10,64,129),blue(6,43,95)]),startPoint:top,endPoint:bottom))
        g.stroke(p,with:.color(pressed ? lime : .white),lineWidth:1.0*u)
        let inner = Path(roundedRect:rect.insetBy(dx:3.45*u,dy:3.45*u),cornerRadius:radius-3.45*u)
        g.stroke(inner,with:.color(.white.opacity(0.88)),lineWidth:0.66*u)
        var marks = Path()
        for sign: CGFloat in [-1,1] {
            for i in -1...1 {
                let y = rect.midY + CGFloat(i)*5.5*u
                let x = rect.midX + sign*rect.width/2
                marks.move(to:CGPoint(x:x,y:y))
                marks.addLine(to:CGPoint(x:x-sign*(i == 0 ? 2.4 : 1.65)*u,y:y))
            }
        }
        g.stroke(marks,with:.color(.white),lineWidth:1.18*u)
    }
    func light(_ g: inout GraphicsContext, phase: CGFloat) {
        let p = path, head = distance(min(1,phase))
        g.opacity = max(0,min(1,(1.16-phase)/0.16))
        let tail = min(0.32,110*unit/(2*(rect.width+rect.height)))
        for i in 0..<16 {
            let f = CGFloat(i)/16
            let start = max(0,head-tail*(1-f))
            let end = min(head,start+tail/16+0.001)
            if head <= tail*(1-f-1/16) { continue }
            let part = p.trimmedPath(from:start,to:end)
            g.stroke(part,with:.color(lime.opacity(0.32*f)),lineWidth:6*unit)
            g.stroke(part,with:.color(lime.opacity(min(1,1.6*f))),lineWidth:(2+1.7*f)*unit)
        }
        let tip = p.trimmedPath(from:max(0,head-0.026),to:head)
        g.stroke(tip,with:.color(lime),style:StrokeStyle(lineWidth:4.2*unit,lineCap:.round))
        g.stroke(tip,with:.color(.white),lineWidth:1.5*unit)
    }
}

private struct Track: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) var reduced
    var side: Bool { c.edge != .bottom }
    var body: some View {
        let breadth = side ? c.size.width : c.size.height
        let u = max(0.5,breadth/62)
        ZStack {
            Canvas { g,size in
                let bar = CGRect(origin:.zero,size:size)
                let end = side ? CGPoint(x:size.width,y:0) : CGPoint(x:0,y:size.height)
                g.fill(Path(bar),with:.linearGradient(Gradient(colors:[blue(15,128,207),blue(10,102,189),blue(12,121,202)]),startPoint:.zero,endPoint:end))
                rubber(&g,size,margin:breadth*0.16)
                let inner = side ? 4.9*u : 6.6*u
                for inset in [1.1*u,inner] {
                    var bounds = bar.insetBy(dx:inset,dy:inset)
                    if side && inset == inner {
                        bounds.origin.y -= u
                        bounds.size.height += u
                    }
                    let lane = Path(roundedRect:bounds,cornerRadius:breadth/2-inset)
                    if inset == inner {
                        g.fill(lane,with:.color(blue(5,63,130).opacity(0.78)))
                    }
                    g.stroke(lane,with:.color(.white.opacity(0.94)),lineWidth:0.9*u)
                }
                // Continue the parallel markings between plates, up to the infield.
                if let first = c.tiles.first, let last = c.tiles.last {
                    var lines = Path()
                    for fraction: CGFloat in [0.30,0.50,0.70] {
                        let v = breadth*fraction
                        lines.move(to:side ? CGPoint(x:v,y:first.midY) : CGPoint(x:first.midX,y:v))
                        lines.addLine(to:side ? CGPoint(x:v,y:last.midY) : CGPoint(x:last.midX,y:v))
                    }
                    g.stroke(lines,with:.color(.white.opacity(0.82)),lineWidth:0.85*u)
                }
                for (i,tile) in c.tiles.enumerated() {
                    LaneBox(tile,side:side).draw(&g,pressed:c.pressedIndex == i)
                }
            }
            DMAnimation(c, fps: 8) { t in
                Canvas { g,size in
                    if !reduced {
                        let cycle = t.truncatingRemainder(dividingBy:28)/9
                        if cycle < 1 {
                            let length = side ? size.height : size.width
                            g.drawLayer { g in
                            g.clip(to:Path(CGRect(origin:.zero,size:size).insetBy(dx:side ? 0 : breadth/2,dy:side ? breadth/2 : 0)))
                            let pos = breadth/2 + (length-breadth)*cycle
                            let point = side ? CGPoint(x:3*u,y:pos) : CGPoint(x:pos,y:3.85*u)
                            let strip = side ? CGRect(x:1.9*u,y:pos-45*u,width:2.2*u,height:90*u) :
                                CGRect(x:pos-45*u,y:2.4*u,width:90*u,height:2.8*u)
                            g.fill(Path(strip),with:.radialGradient(Gradient(colors:[lime.opacity(0.52*sin(.pi*cycle)),.clear]),center:point,startRadius:0,endRadius:45*u))
                            }
                        }
                    }
                }
            }
            if let i = c.hoveredIndex, c.tiles.indices.contains(i) {
                let box = LaneBox(c.tiles[i],side:side)
                if c.isPreview || reduced {
                    Canvas { g,_ in box.light(&g,phase:0.56) }
                } else {
                    Lap(c:c,box:box).id(i)
                }
            }
        }
        .clipShape(Capsule())

    }

    func rubber(_ g: inout GraphicsContext,_ size: CGSize, margin: CGFloat) {
        var seed: UInt64 = 723
        func random() -> CGFloat {
            seed = seed &* 6364136223846793005 &+ 1
            return CGFloat(seed >> 40)/16777216
        }
        for (ink,density) in [(blue(5,72,157),0.34),(blue(50,155,222),0.31),(blue(172,219,245),0.016)] {
            var chips = Path()
            for _ in 0..<Int(size.width*size.height*density) {
                let x = random()*size.width, y = random()*size.height
                // The plates and infield conceal most of the central strip.
                let across = side ? x : y
                let span = side ? size.width : size.height
                if across > margin && across < span-margin {
                    let along = side ? y : x
                    let length = side ? size.height : size.width
                    if along > span && along < length-span { continue }
                }
                let d = 0.5+random()*0.5
                chips.addRect(CGRect(x:x,y:y,width:d,height:d))
            }
            g.fill(chips,with:.color(ink.opacity(0.62)))
        }
    }
}

private struct Lap: View {
    let c: SkinContext
    let box: LaneBox
    @State private var entered = Date()
    @State private var playing = true

    var body: some View {
        if playing {
            DMAnimation(c, fps: 30) { _ in
                Canvas { g,_ in
                    let phase = max(0,Date().timeIntervalSince(entered)/2.3)
                    if phase <= 1.16 { box.light(&g,phase:phase) }
                }
            }
            .task {
                do {
                    try await Task.sleep(for: .seconds(2.3*1.16))
                    playing = false
                } catch { return }
            }
        }
    }
}
