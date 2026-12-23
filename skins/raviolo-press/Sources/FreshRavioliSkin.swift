import DockMagicKit
import SwiftUI

private func dough(_ rgb: Int) -> Color {
    Color(red: Double(rgb >> 16)/255, green: Double((rgb >> 8) & 255)/255, blue: Double(rgb & 255)/255)
}

struct FreshRavioliSkin: DockSkin {
    let id = "fresh-ravioli"
    let name = "Fresh Ravioli"
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 0) }
    var colors: SkinColors {
        SkinColors(hover: .clear, pressed: .clear, selected: dough(0x98420c).opacity(0.07),
                   text: dough(0x391907), secondaryText: dough(0x603212), separator: dough(0x874813))
    }
    func background(_ c: SkinContext) -> some View {
        ZStack(alignment: .topLeading) {
            Canvas { g, size in sheet(&g, size, c.edge != .bottom) }
            ForEach(c.tiles.indices, id: \.self) { i in
                let r = c.tiles[i]
                Pocket(c: c, index: i)
                    .frame(width: r.width, height: r.height)
                    .position(x: r.midX, y: r.midY)
            }
        }
    }
}

private struct Flour {
    var seed: UInt64
    mutating func next() -> CGFloat {
        seed = seed &* 6364136223846793005 &+ 1
        return CGFloat(seed >> 40)/16777216
    }
}

private func sheet(_ g: inout GraphicsContext, _ size: CGSize, _ side: Bool) {
    let length = side ? size.height : size.width
    let breadth = side ? size.width : size.height
    let scale = min(2, breadth/50)
    func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
        side ? CGPoint(x:y,y:x) : CGPoint(x:x,y:y)
    }
    var rng = Flour(seed: 445)
    var cut = Path()
    for k in 0...1 {
        func edge(_ x: CGFloat, _ d: CGFloat) -> CGPoint {
            k == 0 ? pt(x,d) : pt(length-x,breadth-d)
        }
        let count = max(1,Int((length/max(1,6.3*scale)).rounded()))
        let step = length/CGFloat(count)
        if k == 0 { cut.move(to: edge(0,1.9*scale)) }
        else { cut.addLine(to: edge(0,1.9*scale)) }
        for i in 0..<count {
            let x = CGFloat(i)*step
            cut.addCurve(to:edge(x+step,1.9*scale),
                         control1:edge(x+step*0.29,-0.45*scale),
                         control2:edge(x+step*0.71,-0.45*scale))
        }
    }
    cut.closeSubpath()
    g.clip(to:cut)
    g.fill(cut,with:.linearGradient(Gradient(colors:[0xffdf82,0xf2c359,0xffdf82,0xf6c763].map(dough)),startPoint:.zero,endPoint:pt(length,breadth)))
    g.stroke(cut,with:.color(dough(0xad6017)),lineWidth:1.3*scale)
    var light = Path(), dark = Path()
    for i in 0..<Int(length*breadth/max(1,3*scale*scale)) {
        let x = rng.next()*length, y = rng.next()*breadth
        let d = (0.36 + rng.next()*0.88)*min(1.3,scale)
        let p = Path(ellipseIn:CGRect(origin:pt(x,y),size:CGSize(width:d,height:d*(0.6+rng.next()*0.6))))
        if i%3 == 0 { dark.addPath(p) } else { light.addPath(p) }
    }
    g.fill(dark,with:.color(dough(0xb0620e).opacity(0.38)))
    g.fill(light,with:.color(dough(0xfff3af).opacity(0.85)))
}

struct PressCycle {
    static func depth(_ phase: CGFloat, _ fraction: CGFloat) -> CGFloat {
        min(1,max(0,(phase*1.09-fraction)/0.09))
    }
}

struct ForkRun {
    let groups: Int
    let pitch: CGFloat
    let count: Int
    let spacing: CGFloat

    init(span: CGFloat, scale: CGFloat) {
        groups = max(1, Int((span/(13*scale)).rounded()))
        pitch = span/CGFloat(groups)
        count = pitch >= 12.8*scale ? 4 : 3
        spacing = min(2.65*scale,pitch*0.62/CGFloat(count-1))
    }
}

private struct Pocket: View {
    let c: SkinContext
    let index: Int
    @Environment(\.accessibilityReduceMotion) var reduce
    @State private var start: Date?
    @State private var done = false
    var active: Bool { c.hoveredIndex == index }
    var pressed: Bool { c.pressedIndex == index }
    var body: some View {
        Group {
            if let start, active && !c.isPreview && !reduce && !done && !pressed {
                DMAnimation(c, fps: 15) { _ in
                    art(min(1,max(0,Date().timeIntervalSince(start)/2.4)))
                }
            } else {
                art(pressed ? 1 : active ? (c.isPreview ? 0.54 : (reduce || done ? 1 : 0)) : 0)
            }
        }.task(id: active) {
            start = nil
            done = false
            guard active && !c.isPreview && !reduce else { return }
            start = Date()
            do { try await Task.sleep(for:.seconds(2.45)) } catch { return }
            done = true
        }.onChange(of: pressed) { _, down in
            if down { done = true }
        }
    }
    func art(_ phase: CGFloat) -> some View {
        Canvas { g, size in
            let w = size.width, h = size.height
            let side = c.edge != .bottom
            let s = min(2.3,(side ? w : h)/40)
            let wide = !side && w > h*1.5
            let lift: CGFloat = reduce && !c.isPreview ? 0 : pressed ? -0.65 : min(1,phase*3)*(side || !wide ? 0.85 : 1.55)
            let squat = side && h < w*0.9
            let rect = CGRect(origin:.zero,size:size).insetBy(dx:side ? 2.2 : (wide ? -0.9 : 0),dy:side ? (squat ? -0.55 : 1) : (wide ? 2.1 : -0.45))
            var rng = Flour(seed:UInt64(index+123))
            guard s > 0, min(w,h) > 10*s else { return }
            let radius = 5*s
            let rim = Path(roundedRect:rect,cornerRadius:radius)
            func wash(_ colors:[Int]) -> GraphicsContext.Shading {
                .linearGradient(Gradient(colors:colors.map(dough)),startPoint:rect.origin,
                                endPoint:CGPoint(x:rect.minX,y:rect.maxY))
            }
            for i in 1...4 {
                let spread = CGFloat(i)*0.45
                g.fill(rim.offsetBy(dx:spread*0.24,dy:spread),with:.color(dough(0x994209).opacity(0.16)))
            }
            g.fill(rim,with:wash([0xffedab,0xffe99f,0xffe193]))
            g.stroke(rim,with:wash([0xeeb859,0xeab558,0xd49031]),lineWidth:0.65*s)
            let dx = (wide ? 3.1 : 4.6)*s
            let dy = (squat ? 3.55 : 4.75)*s
            var grooves: [Path] = []
            for j in 0..<4 {
                let corner = [rect.origin,CGPoint(x:rect.maxX,y:rect.minY),
                              CGPoint(x:rect.maxX,y:rect.maxY),CGPoint(x:rect.minX,y:rect.maxY)][j]
                let horizontal = j%2 == 0
                let span = (horizontal ? rect.width : rect.height)-2*radius
                guard span > 0 else { continue }
                let run = ForkRun(span:span,scale:s)
                var edge = CGAffineTransform(translationX:corner.x,y:corner.y)
                edge = edge.rotated(by:CGFloat(j) * .pi/2)
                for k in 0..<run.groups {
                    let centre = radius + run.pitch*(CGFloat(k)+0.45+0.10*rng.next())
                    let tilt = (rng.next()-0.5)*0.17
                    let length = (horizontal ? dy : dx)*(0.80+0.09*rng.next())
                    let fork = edge.translatedBy(x:centre,y:0.52*s).rotated(by:tilt)
                    for tine in 0..<run.count {
                        let x = (CGFloat(tine)-CGFloat(run.count-1)/2)*run.spacing
                        let slot = CGRect(x:x-0.58*s,y:0,width:1.16*s,height:length)
                        grooves.append(Path(roundedRect:slot,cornerRadius:0.55*s).applying(fork))
                    }
                }
            }
            // Each tine keeps the same profile as its recessed side deepens.
            var highlights = Path(), shadows = Path(), deep = Path()
            for (i, groove) in grooves.enumerated() {
                let p = PressCycle.depth(phase,CGFloat(i)/CGFloat(grooves.count))
                highlights.addPath(groove.offsetBy(dx:0.78*s,dy:0.62*s))
                shadows.addPath(groove)
                if p >= 1 {
                    deep.addPath(groove)
                } else if p > 0 {
                    g.fill(groove,with:.color(dough(0xcb6813).opacity(0.74*p)))
                }
            }
            g.fill(deep,with:.color(dough(0xcb6813).opacity(0.74)))
            g.fill(highlights,with:.color(dough(0xfffacd).opacity(0.88)))
            g.fill(shadows,with:.color(dough(0xc57d22).opacity(0.53)))

            // A fixed skirt surrounds the rising dome. Feather the cast shadow
            // separately so there is no dark stroke around the filling.
            let face = rect.insetBy(dx:dx,dy:dy)
            let rise = pressed ? 0 : min(1,phase*3)
            func contour(_ box: CGRect) -> Path {
                Path(roundedRect:box,cornerRadius:min(box.width,box.height)*0.43,style:.continuous)
            }
            var inside = g
            inside.clip(to:rim)
            for i in 0..<12 {
                let t = CGFloat(i)/11
                let spread = (t-0.42)*(3.7+rise)*s
                let box = face.insetBy(dx:-spread*0.6,dy:-spread)
                let drop = (pressed ? 0.55 : 1.45+rise*0.85)*s
                inside.fill(contour(box.offsetBy(dx:0.45*s,dy:drop)),
                            with:.color(dough(0xb35d0e).opacity(0.046+0.027*rise)))
            }
            let pillow = face.offsetBy(dx:0,dy:-lift)
            for i in 0..<6 {
                let feather = CGFloat(i)*0.34*s
                let base = pillow.insetBy(dx:-feather*0.5,dy:-feather)
                var edge = inside
                edge.opacity = 0.056
                edge.fill(contour(base),with:wash([0xd28926,0xffd978,0xfbc864]))
            }
            for i in 0...14 {
                let t = CGFloat(i)/14
                let box = pillow.insetBy(dx:t*(wide ? 2 : 3.6)*s,dy:t*4.8*s)
                guard min(box.width,box.height) > 0 else { break }
                var layer = inside
                layer.opacity = 0.15+0.28*t
                let top = active && !pressed ? 0xfffcd9 : 0xfffbce
                let middle = pressed ? 0xffe395 : active ? 0xfff4b9 : 0xffefad
                let low = i < 6 ? 0xf3ac3c : 0xffdf85
                layer.fill(contour(box),with:wash([top,top,middle,middle,low]))
            }
        }
    }
}
