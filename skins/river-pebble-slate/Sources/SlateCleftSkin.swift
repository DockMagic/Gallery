import DockMagicKit
import SwiftUI

struct SlateCleftSkin: DockSkin {
    let id = "slate-cleft"
    let name = "Slate Cleft"
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 0) }
    var colors: SkinColors {
        SkinColors(hover: .clear, pressed: .white.opacity(0.09), selected: .white.opacity(0.07),
                   text: .white, secondaryText: .white.opacity(0.88), separator: .white.opacity(0.46))
    }
    func background(_ c: SkinContext) -> some View { SlateSurface(c: c) }
}

struct StoneRandom {
    var seed: UInt64
    mutating func next() -> CGFloat {
        seed = seed &* 6364136223846793005 &+ 1442695040888963407
        return CGFloat(seed >> 40) / 16777216
    }
}

enum Cleft {
    static let duration = 0.58
    static let chalk = Color(red: 0.94, green: 0.97, blue: 0.96)
    static func outline(_ rect: CGRect, seed: Int, inset: CGFloat) -> Path {
        let r = rect.insetBy(dx: inset, dy: inset)
        let radius = min(9, min(r.width,r.height)*0.21)
        var random = StoneRandom(seed: UInt64(seed))
        var p = Path()
        // Follow four rounded turns, with independent drift on each pass.
        for corner in 0..<4 {
            let x = corner < 2 ? r.maxX-radius : r.minX+radius
            let y = (corner == 0 || corner == 3) ? r.minY+radius : r.maxY-radius
            let a = CGFloat(corner-1) * .pi/2
            let length = (corner % 2 == 0 ? r.width : r.height) - radius*2
            let n = max(2, Int(length/4))
            for j in -n..<7 {
                let angle = a + CGFloat(max(j,0)) * .pi/12
                let d = length * CGFloat(min(j,0))/CGFloat(n)
                let rad = radius + (random.next()-0.5)*1.15 + 0.34*sin(CGFloat(j)*0.86)
                let point = CGPoint(x:x+rad*cos(angle)-d*sin(angle), y:y+rad*sin(angle)+d*cos(angle))
                if p.isEmpty { p.move(to:point) } else { p.addLine(to:point) }
            }
        }
        p.closeSubpath()
        return p
    }

    static func bed(_ g: inout GraphicsContext, _ size: CGSize) {
        let w = size.width, h = size.height
        var rng = StoneRandom(seed: 912)
        var base = Path()
        base.move(to: CGPoint(x:0,y:5))
        base.addLine(to: CGPoint(x:5,y:0.7))
        base.addLine(to: CGPoint(x:w-6,y:0.7))
        base.addLine(to: CGPoint(x:w,y:4))
        base.addLine(to: CGPoint(x:w,y:h-6))
        var split = Path()
        split.move(to:CGPoint(x:w,y:h-6))
        var x = w-4
        while x > 0 {
            let point = CGPoint(x:x,y:h-1.35-0.75*sin(x/16)-rng.next()*1.1)
            split.addLine(to:point)
            base.addLine(to:point)
            x -= 3+rng.next()*12
        }
        base.addLine(to:CGPoint(x:0,y:h-5))
        base.closeSubpath()
        g.clip(to:base)
        g.fill(base,with:.linearGradient(Gradient(colors:[
            Color(red:0.25,green:0.32,blue:0.38),
            Color(red:0.145,green:0.20,blue:0.25),
            Color(red:0.105,green:0.14,blue:0.18)]),startPoint:.zero,endPoint:CGPoint(x:0,y:h)))
        // Fractures stay in world coordinates on side Docks.
        for i in 0..<Int(w*h/46)+60 {
            let ox = rng.next()*(w+100)-85, oy = rng.next()*(h+24)
            let span = 12+pow(rng.next(),2)*146
            let depth = (i%4 == 0 ? 14.0 : 3.0)*rng.next()
            let slope = rng.next()*0.19-0.16
            var shard = Path()
            shard.move(to:CGPoint(x:ox,y:oy))
            for j in 1...6 {
                let t = CGFloat(j)/6
                shard.addLine(to:CGPoint(x:ox+t*span,y:oy+t*span*slope-rng.next()*depth*0.44))
            }
            shard.addLine(to:CGPoint(x:ox+span*0.38,y:oy+span*0.38*slope+depth))
            shard.closeSubpath()
            let ink: Color = i%3 == 0 ? .black : .white
            g.fill(shard,with:.color(ink.opacity(i%3 == 0 ? 0.065 : 0.029)))
        }
        // Expose thin, overlapping leaves of slate at the two ends.
        for side in [CGFloat(0), w] {
            let sign: CGFloat = side == 0 ? 1 : -1
            var y: CGFloat = 2
            while y < h-9 {
                let span = min(h-y-3, 12+rng.next()*36)
                let lip = 1.4+rng.next()*1.9
                var leaf = Path()
                leaf.move(to:CGPoint(x:side,y:y))
                leaf.addLine(to:CGPoint(x:side+sign*lip,y:y+span*0.22))
                leaf.addLine(to:CGPoint(x:side+sign*lip*0.68,y:y+span*0.67))
                leaf.addLine(to:CGPoint(x:side,y:y+span))
                g.fill(leaf,with:.color(.black.opacity(0.35)))
                g.stroke(leaf,with:.color(.white.opacity(0.28)),lineWidth:0.7)
                y += span*0.82
            }
        }
        let rust = Color(red:0.83,green:0.44,blue:0.20)
        for _ in 0..<50 {
            let px = rng.next()*min(52,w*0.22), py = rng.next()*19
            let stain = CGRect(x:px-14,y:py-4-px*0.18,width:9+rng.next()*min(22,w*0.19),height:2+rng.next()*8)
            g.fill(Path(ellipseIn:stain),with:.color(rust.opacity(0.16)))
        }
        for i in 0..<Int(w*h/4) {
            let grain = CGRect(x:rng.next()*w,y:rng.next()*h,width:rng.next()*1.7+0.3,height:0.6)
            g.fill(Path(grain),with:.color((i%2 == 0 ? Color.white : .black).opacity(0.09)))
        }
        for (offset,width,alpha) in [(2.1,0.75,0.25),(1.1,1.2,0.75),(0,1,0.42)] {
            g.stroke(split.offsetBy(dx:0,dy: -offset),with:.color((width>1 ? Color.black : .white).opacity(alpha)),lineWidth:width)
        }
        g.stroke(base,with:.color(.white.opacity(0.36)),lineWidth:1.5)
        g.fill(Path(CGRect(x:0,y:0.7,width:w,height:1.05)),with:.color(.white.opacity(0.48)))
    }
}

struct SlateSurface: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) var reduce
    @State private var progress: CGFloat = 1
    var body: some View {
        ZStack(alignment:.topLeading) {
            Canvas { g,size in
                Cleft.bed(&g,size)
                for (i,r) in c.tiles.enumerated() {
                    let line = Cleft.outline(r,seed:i+1,inset:1.5)
                    g.fill(line,with:.color(Color.black.opacity(0.22)))
                    g.stroke(line,with:.color(Cleft.chalk.opacity(0.46)),lineWidth:1.1)
                    let echo = Cleft.outline(r,seed:i+85,inset:3.2)
                    for (a,b) in [(0.02,0.28),(0.43,0.68),(0.79,0.93)] {
                        g.stroke(echo.trimmedPath(from:a,to:b),with:.color(Cleft.chalk.opacity(0.32)),lineWidth:0.9)
                    }
                }
                func button(_ frame: CGRect?, _ active: Bool) {
                    guard let r = frame else { return }
                    let rim = Cleft.outline(r,seed:32,inset:1)
                    g.fill(rim,with:.color(.black.opacity(0.26)))
                    g.stroke(rim,with:.color(Cleft.chalk.opacity(active ? 1 : 0.36)),lineWidth:active ? 2 : 0.9)
                }
                button(c.addButton,c.hoveredControl == .add)
                button(c.settingsButton,c.hoveredControl == .settings)
                button(c.pinButton,c.hoveredControl == .pin)
            }
            if let i = c.hoveredIndex, c.tiles.indices.contains(i) {
                let r = c.tiles[i]
                let mark = Cleft.outline(r,seed:i+1,inset:1.5)
                mark.fill(Cleft.chalk.opacity(0.085))
                mark.trim(from:0,to:progress)
                    .stroke(Cleft.chalk,style:StrokeStyle(lineWidth:2.55,lineCap:.round,lineJoin:.round))
                Cleft.outline(r,seed:i+85,inset:3.7).trim(from:0,to:progress*0.97)
                    .stroke(Cleft.chalk.opacity(0.71),style:StrokeStyle(lineWidth:0.95,lineCap:.round,dash:[17,3,7,2]))
            }
        }
        .task(id:c.hoveredIndex) {
            guard c.hoveredIndex != nil, !reduce else { progress = 1; return }
            progress = 0
            try? await Task.sleep(for:.milliseconds(18))
            guard !Task.isCancelled else { return }
            withAnimation(.easeOut(duration:Cleft.duration)) { progress = 1 }
        }
    }
}
