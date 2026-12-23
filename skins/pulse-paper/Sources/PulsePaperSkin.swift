import DockMagicKit
import SwiftUI

private let red = Color(red: 0.83, green: 0.025, blue: 0.16)
private let shade = Color(red: 0.48, green: 0.07, blue: 0.14)

struct PulsePaperSkin: DockSkin {
    let id = "pulse-paper"
    let name = "Pulse Paper"
    var shell: SkinShell { .bare }
    var colors: SkinColors {
        SkinColors(hover: .clear, pressed: .clear, selected: red.opacity(0.06),
                   text: Color(red: 0.025, green: 0.16, blue: 0.36),
                   secondaryText: Color(red: 0.15, green: 0.28, blue: 0.45),
                   separator: shade.opacity(0.65))
    }
    func background(_ c: SkinContext) -> some View { Paper(c: c) }
}

enum Strip {
    // Cut both ends in local coordinates, rotating the cut for vertical strips.
    static func cut(_ r: CGRect, vertical: Bool, seed: Int, torn: Bool = false) -> Path {
        let span = vertical ? r.width : r.height
        let n = max(2, Int((span / (torn ? 7 : (vertical ? 11 : 10))).rounded()))
        let pitch = span / CGFloat(n)
        var p = Path()
        for end in 0...1 {
            let sign: CGFloat = end == 0 ? 1 : -1
            func point(_ d: CGFloat, _ y: CGFloat) -> CGPoint {
                let a = (end == 0 ? 0 : (vertical ? r.height : r.width)) + sign*d
                let b = end == 0 ? y : span-y
                return CGPoint(x: r.minX + (vertical ? b : a), y: r.minY + (vertical ? a : b))
            }
            if end == 0 { p.move(to: point(2,0)) } else { p.addLine(to: point(2,0)) }
            p.addLine(to: point(0,1.8))
            for j in 0..<n {
                let v = sin(CGFloat(j*29 + seed*11 + end*5))
                let m = (CGFloat(j)+0.5+0.061*v)*pitch
                let h = pitch*(torn ? 0.38 : 0.285+0.036*v)
                let depth = min(3.2, pitch*0.29)*(1+0.09*v)
                p.addLine(to: point(0,m-h))
                if torn {
                    p.addLine(to: point(1.2,m-h*0.55))
                    p.addLine(to: point(2.7+v,m+h*0.12))
                    p.addLine(to: point(1.1,m+h*0.4))
                    p.addLine(to: point(0,m+h))
                } else {
                    p.addCurve(to: point(0,m+h), control1: point(depth*1.32,m-h*(0.9+0.18*v)),
                               control2: point(depth*1.32,m+h*(0.9-0.18*v)))
                }
            }
            p.addLine(to: point(0,span-1.8))
            p.addLine(to: point(2,span))
        }
        p.closeSubpath()
        return p
    }

    static func trace(_ r: CGRect, side: Bool) -> Path {
        let x = r.minX + (side ? 1.1 : 1.7)
        let y = r.maxY - (side ? 3.4 : 1.2)
        let top = r.minY + (side ? 3 : 1.2)
        let length = 2*(r.midX-x)
        let count = max(side ? 2 : 1,Int((length/47).rounded()))
        let step = length/CGFloat(count)
        let amp = min(side ? 8.5 : 6.6, r.height*0.19)
        var p = Path()
        p.move(to: CGPoint(x:x,y:y))
        for i in 0..<count {
            func q(_ t: CGFloat, _ a: CGFloat) -> CGPoint {
                CGPoint(x:x+(CGFloat(i)+t)*step, y:y-a*amp)
            }
            p.addLine(to:q(0.12,0))
            p.addQuadCurve(to:q(0.31,0),control:q(0.22,0.43))
            p.addLine(to:q(0.38,0))
            p.addLine(to:q(0.43,-0.15))
            p.addLine(to:q(0.49,1))
            p.addLine(to:q(0.55,-0.29))
            p.addLine(to:q(0.61,0))
            p.addQuadCurve(to:q(0.89,0),control:q(0.75,0.62))
            p.addLine(to:q(1,0))
        }
        p.addLine(to: CGPoint(x:x+length,y:top))
        p.addLine(to: CGPoint(x:x,y:top))
        p.addLine(to: CGPoint(x:x,y:y))
        return p
    }
}

private struct Paper: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) var reduce
    var side: Bool { c.edge != .bottom }
    var body: some View {
        let bounds = CGRect(origin:.zero,size:c.size)
        let roll = Strip.cut(bounds, vertical:side, seed:23, torn:true)
        ZStack {
            LinearGradient(colors:[Color(red:1,green:0.79,blue:0.82),Color(red:1,green:0.67,blue:0.73)],
                           startPoint:.topLeading,endPoint:.bottomTrailing)
            DMAnimation(c, fps: 6) { time in
                Canvas { g, size in
                    let unit: CGFloat = side ? 5.8 : 5
                    let phase = (time*1.5).truncatingRemainder(dividingBy: unit*5)
                    var minor = Path(), major = Path()
                    for vertical in [true,false] {
                        let offset = vertical != side ? phase : 0
                        let limit = vertical ? size.width : size.height
                        for i in -5...Int(limit/unit) {
                            let a = CGFloat(i)*unit + offset
                            let ends = vertical ? [CGPoint(x:a,y:0),CGPoint(x:a,y:size.height)]
                                                : [CGPoint(x:0,y:a),CGPoint(x:size.width,y:a)]
                            if i%5 == 0 { major.addLines(ends) } else { minor.addLines(ends) }
                        }
                    }
                    g.stroke(minor,with:.color(red.opacity(0.39)),lineWidth:0.72)
                    g.stroke(major,with:.color(red.opacity(0.62)),lineWidth:1.3)
                }
            }
            Canvas { g,_ in
                g.stroke(roll,with:.color(.white.opacity(0.85)),lineWidth:2)
                for (i,tile) in c.tiles.enumerated() {
                    let down = c.pressedIndex == i
                    let r = face(tile)
                    let p = Strip.cut(r,vertical:side,seed:i)
                    for j in 1...3 {
                        let d = CGFloat(j)*(down ? 0.2 : 1.0)
                        g.fill(p.offsetBy(dx:d*0.38,dy:d),with:.color(shade.opacity(0.21)))
                    }
                    g.fill(p,with:.linearGradient(Gradient(colors:down ? [Color(red:1,green:0.81,blue:0.84),.white] : [.white,Color(red:1,green:0.975,blue:0.94)]),startPoint:r.origin,endPoint:CGPoint(x:r.minX,y:r.maxY)))
                    g.stroke(p,with:.color(down ? red : shade.opacity(0.42)),lineWidth:down ? 1.5 : 0.6)
                    var ink = g
                    ink.clip(to:p)
                    let y = r.maxY - (side ? 3.4 : 1.2)
                    var rule = Path()
                    rule.addLines([CGPoint(x:r.minX,y:y),CGPoint(x:r.maxX,y:y)])
                    ink.stroke(rule,with:.color(red.opacity(0.7)),lineWidth:1.3)
                }
            }
            if let i = c.hoveredIndex, c.tiles.indices.contains(i) {
                Pen(c:c, path:Strip.trace(face(c.tiles[i]),side:side), reduce:reduce)
                    .id(i).transition(.asymmetric(insertion:.identity,removal:.opacity))
            }
        }
        .animation(reduce ? nil : .easeOut(duration:0.38), value:c.hoveredIndex)
        .clipShape(roll)
    }
    func face(_ r: CGRect) -> CGRect {
        r.insetBy(dx:side ? 3.2 : -0.6,dy:side ? 0.5 : 2.8)
    }
}

private struct Pen: View {
    let c: SkinContext
    let path: Path
    let reduce: Bool
    @State private var start = Date()
    @State private var done = false
    var body: some View {
        Group {
            if c.isPreview || reduce || done {
                line(c.isPreview ? 0.61 : 1)
            } else {
                DMAnimation(c, fps: 24) { _ in
                    line(min(1, max(0, Date().timeIntervalSince(start)/2.6)))
                }
                .task {
                    try? await Task.sleep(for: .seconds(2.65))
                    if !Task.isCancelled { done = true }
                }
            }
        }
    }
    func line(_ progress: CGFloat) -> some View {
        path.trimmedPath(from:0,to:progress)
            .stroke(red,style:StrokeStyle(lineWidth:2.4,lineCap:.round,lineJoin:.round))
    }
}
