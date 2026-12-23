import SwiftUI
import DockMagicKit

private func ink(_ rgb: Int) -> Color {
    Color(red: Double(rgb >> 16)/255, green: Double((rgb >> 8)&255)/255, blue: Double(rgb&255)/255)
}

struct CellarLabelsSkin: DockSkin {
    let id = "cellar-labels"
    let name = "Cellar Labels"
    var shell: SkinShell { .bare }
    var colors: SkinColors {
        SkinColors(palette: .evergreen, hover: .clear, pressed: .clear, selected: .clear,
                   text: ink(0x211c13), secondaryText: ink(0x504432), separator: ink(0xe5da98))
    }
    func background(_ c: SkinContext) -> some View { Bottle(c: c) }
}

private struct Bottle: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) var reduced
    var body: some View {
        ZStack(alignment: .topLeading) {
            Canvas { g, size in
                let bar = CGRect(origin: .zero, size: size)
                let side = c.edge != .bottom
                let shell = Path(roundedRect: bar, cornerRadius: min(size.width,size.height)/2)
                g.clip(to: shell)
                let end = side ? CGPoint(x:size.width,y:0) : CGPoint(x:0,y:size.height)
                let bands: [(CGFloat,Int)] = [
                    (0,0x101607),(0.03,0x53601e),(0.065,0xe4f599),(0.12,0x556921),
                    (0.22,0x293b0e),(0.45,0x172609),(0.66,0x354512),(0.78,0x65761c),
                    (0.87,0x364709),(0.93,0x101c05),(0.97,0x526424),(1,0x080e03)]
                g.fill(shell, with:.linearGradient(Gradient(stops:bands.map{.init(color:ink($0.1),location:$0.0)}),startPoint:.zero,endPoint:end))
                let axis = side ? CGPoint(x:0,y:size.height) : CGPoint(x:size.width,y:0)
                g.fill(shell,with:.linearGradient(Gradient(colors:[.black.opacity(0.35),.clear,.yellow.opacity(0.08),.clear,.black.opacity(0.28)]),startPoint:.zero,endPoint:axis))
                for (inset, width, color) in [(1.5,3.0,0x101804),(4,2,0xcadf78),(7,4,0x273708)] {
                    let p = Path(roundedRect:bar.insetBy(dx:inset,dy:inset),cornerRadius:min(size.width,size.height)/2-inset)
                    g.stroke(p,with:.color(ink(color).opacity(0.66)),lineWidth:width)
                }
                let gleam = Path(roundedRect:bar.insetBy(dx:5.8,dy:5.8),cornerRadius:min(size.width,size.height)/2-5.8)
                g.stroke(gleam,with:.linearGradient(Gradient(colors:[ink(0xf5ffcb).opacity(0.7),.clear,ink(0xb9d849).opacity(0.38)]),startPoint:.zero,endPoint:end),lineWidth:3.4)
                func button(_ frame: CGRect?, _ hover:Bool, _ down:Bool) {
                    guard let r = frame else {return}
                    let d = min(r.width,r.height)
                    let b = CGRect(x:r.midX-d*0.48,y:r.midY-d*0.48,width:d*0.96,height:d*0.96)
                    let p = Path(ellipseIn:b)
                    g.stroke(p,with:.color(ink(0x101904)),lineWidth:4)
                    let colors = hover || down ? [0xfff8be,0xf5be45,0xb47a13] : [0xf7f9d0,0xd4de8d,0x92a643]
                    g.fill(p,with:.linearGradient(Gradient(colors:colors.map(ink)),startPoint:CGPoint(x:b.midX,y:down ? b.maxY:b.minY),endPoint:CGPoint(x:b.midX,y:down ? b.minY:b.maxY)))
                    g.stroke(p,with:.color(.white.opacity(0.5)),lineWidth:1)
                }
                button(c.addButton,c.hoveredControl == .add,c.pressedControl == .add)
                button(c.pinButton,c.hoveredControl == .pin,c.pressedControl == .pin)
                button(c.settingsButton,c.hoveredControl == .settings,c.pressedControl == .settings)
            }
            ForEach(c.tiles.indices,id: \.self) { i in
                let r = c.tiles[i]
                let hot = c.hoveredIndex == i || c.pressedIndex == i
                let side = c.edge != .bottom
                let amount: CGFloat = hot ? (c.isPreview ? 0.56 : 1) : 0
                LabelWrap(size:r.size,side:side,index:i,foil:amount,pressure:c.pressedIndex == i ? 1:0)
                    .frame(width:r.width+12,height:r.height+10)
                    .offset(x:r.minX-6,y:r.minY-5)
                    .animation(reduced || c.isPreview ? nil : .linear(duration:hot ? 2.4:0.48),value:amount)
                    .animation(reduced || c.isPreview ? nil : .easeOut(duration:0.2),value:c.pressedIndex == i)
            }
        }.clipShape(Capsule())
    }
}

struct LabelWrap: View, Animatable {
    let size: CGSize
    let side: Bool
    let index: Int
    var foil: CGFloat
    var pressure: CGFloat
    var animatableData: AnimatablePair<CGFloat,CGFloat> {
        get { .init(foil,pressure) }
        set { foil = newValue.first; pressure = newValue.second }
    }

    var shortSide: Bool { side && size.height < size.width*0.9 }
    var wide: Bool { !side && size.width > size.height*1.25 }
    var paper: CGRect {
        CGRect(origin:CGPoint(x:6,y:5),size:size).insetBy(dx:side ? 3.9 : (wide ? -2.6 : 0),dy:side ? (shortSide ? -0.6 : 1.8) : (wide ? 4.5 : 0.65))
    }

    // Each edge has a different run of torn fibres. Rules follow the smooth parent contour.
    func contour(_ r:CGRect, torn:Bool = false, fibres:Bool = false) -> Path {
        let radius = min(7, r.width*0.22, r.height*0.22)
        var p = Path()
        var seed = UInt64(index + (fibres ? 173 : 17)) &* 7919
        func noise() -> CGFloat {
            seed = seed &* 6364136223846793005 &+ 1442695040888963407
            return CGFloat(seed >> 40) / 16777216
        }
        func edge(_ a: CGPoint, _ b: CGPoint) {
            let length = hypot(b.x-a.x, b.y-a.y)
            guard torn, length > 1 else { p.addLine(to:b); return }
            let ux = (b.x-a.x)/length
            let uy = (b.y-a.y)/length
            func point(_ distance: CGFloat, _ depth: CGFloat) -> CGPoint {
                CGPoint(x:a.x+distance*ux+depth*uy, y:a.y+distance*uy-depth*ux)
            }
            var distance: CGFloat = 0
            var depth: CGFloat = 0
            while distance < length {
                let step = min(length-distance, fibres ? 0.32+noise()*1.25 : 1.1+noise()*5.8)
                let next = distance+step
                let level = next >= length ? 0 : (fibres ? noise()*1.52 : noise()*1.25-0.45)
                p.addCurve(to:point(next,level),
                           control1:point(distance+step*0.36,depth),
                           control2:point(next-step*0.25,level))
                distance = next
                depth = level
            }
        }
        let corners = [CGPoint(x:r.maxX,y:r.minY),CGPoint(x:r.maxX,y:r.maxY),CGPoint(x:r.minX,y:r.maxY),CGPoint(x:r.minX,y:r.minY)]
        let start = CGPoint(x:r.minX+radius,y:r.minY)
        p.move(to:start)
        var a = start
        for (i,c) in corners.enumerated() {
            let dx: CGFloat = i < 2 ? 1:-1
            let dy: CGFloat = i==0 || i==3 ? -1:1
            edge(a,CGPoint(x:c.x-(i%2==0 ? radius*dx:0),y:c.y-(i%2==1 ? radius*dy:0)))
            a = CGPoint(x:c.x-(i%2==1 ? radius*dx:0),y:c.y-(i%2==0 ? radius*dy:0))
            p.addQuadCurve(to:a,control:c)
        }
        p.closeSubpath()
        return p
    }

    var glowReach: CGFloat { min(6, paper.minX-0.8, paper.minY-0.8) }

    func ruleRect(inner: Bool) -> CGRect {
        let dx: CGFloat = wide ? (inner ? 3.85 : 1.8) : (inner ? (side ? 6.1 : 5.1) : 2.35)
        let dy: CGFloat = shortSide ? (inner ? 3.65 : 1.6) : (inner ? (wide ? 5.6 : 4.95) : 2.2)
        return paper.insetBy(dx:dx, dy:dy)
    }

    var body: some View {
        Canvas { g, _ in
            let r = paper
            let deckle = contour(r,torn:true)
            if foil > 0 {
                // A diffuse reflection follows the paper, with a 7 pt shift along the glass.
                let shift = 7 * (foil - 0.5)
                let center = CGPoint(x:r.midX + (side ? 0 : shift), y:r.midY + (side ? shift : 0))
                let span = (side ? r.height : r.width)*0.48
                let start = CGPoint(x:center.x-(side ? 0:span), y:center.y-(side ? span:0))
                let end = CGPoint(x:2*center.x-start.x, y:2*center.y-start.y)
                let glow = Gradient(colors:[.clear,ink(0xdcec77),ink(0xffef98),ink(0xdcec77),.clear])
                var glass = g
                glass.opacity = min(1,foil*3)
                let outline = contour(r)
                let reach = glowReach
                for layer in 1...8 {
                    var halo = glass
                    halo.opacity *= Double(9-layer)*0.028
                    halo.stroke(outline,with:.linearGradient(glow,startPoint:start,endPoint:end),
                                lineWidth:reach*CGFloat(layer)/4)
                }
            }
            var shadow = g
            shadow.translateBy(x:0,y:2.1)
            shadow.fill(deckle,with:.color(.black.opacity(0.36)))
            g.translateBy(x:0,y:2*pressure)
            // Translucent pulp tapers into the same warm stock on every edge.
            let pulp = contour(r,torn:true,fibres:true)
            g.fill(pulp,with:.color(ink(0xf1e2bf).opacity(0.44)))
            for (width,alpha) in [(2.35,0.12),(1.45,0.24),(0.85,0.36)] {
                g.stroke(deckle,with:.color(ink(0xf4e4bf).opacity(alpha)),
                         style:StrokeStyle(lineWidth:width,lineJoin:.round))
            }
            let stock = Gradient(colors:[ink(0xf3e3bf),ink(0xfff6df),ink(0xfff9e9),ink(0xfff6e1),ink(0xf1dfb9)])
            let light = side ? CGPoint(x:r.maxX,y:0) : CGPoint(x:0,y:r.maxY)
            g.fill(deckle,with:.linearGradient(stock,startPoint:.zero,endPoint:light))
            let gold: GraphicsContext.Shading = .linearGradient(
                Gradient(colors:[0x854306,0xffb300,0xffde52,0xc47704,0xffc51b,0x995107,0xffdc59,0xb76c00].map(ink)),
                startPoint:CGPoint(x:r.minX,y:r.minY),endPoint:CGPoint(x:r.maxX,y:r.maxY))
            for inner in [false,true] {
                let rule = contour(ruleRect(inner:inner))
                let width: CGFloat = wide || shortSide ? 1.12 : 1.4
                var bevel = g
                bevel.translateBy(x:0.42,y:0.72)
                bevel.stroke(rule,with:.color(ink(0xfffdf0)),lineWidth:width+0.42)
                g.stroke(rule,with:.color(ink(inner ? 0xb59a70:0xa68a5c)),lineWidth:width)
                if foil > 0 {
                    let run = rule.trimmedPath(from:0,to:foil)
                    g.stroke(run,with:.color(ink(0x934904)),lineWidth:width+0.92)
                    bevel.stroke(run,with:gold,lineWidth:width+0.36)
                    g.stroke(run,with:gold,lineWidth:width)
                    if foil < 1 {
                        let tip = rule.trimmedPath(from:max(0,foil-0.028),to:foil)
                        g.stroke(tip,with:.color(ink(0xffda47)),lineWidth:width+0.5)
                    }
                }
            }
        }
    }
}
