import DockMagicKit
import SwiftUI

private func ink(_ rgb: Int) -> Color {
    Color(red: Double(rgb >> 16)/255, green: Double(rgb >> 8 & 255)/255, blue: Double(rgb & 255)/255)
}

struct VelvetDrapesSkin: DockSkin {
    let id = "velvet-drapes"
    let name = "Velvet Drapes"
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 4) }
    var colors: SkinColors {
        SkinColors(palette: .plum, hover: .clear, pressed: ink(0x160719).opacity(0.18),
                   selected: ink(0xffbd6c).opacity(0.12), text: ink(0xfff9e6),
                   secondaryText: ink(0xf9e6cf), separator: ink(0xe4b679))
    }
    func background(_ c: SkinContext) -> some View { Theatre(c: c) }
}

enum Stage {
    static func sway(_ time: Double) -> CGFloat { 0.85 * sin(time * .pi / 9) }
    static func count(_ width: CGFloat, side: Bool) -> Int {
        max(2, Int((width / (side ? 19 : 31)).rounded()))
    }
    static func openingWidth(_ size: CGSize) -> CGFloat {
        min(size.width, size.height * 1.42, 92)
    }

    static func tassel(_ x: CGFloat, width: CGFloat, obstacles: [CGRect], height: CGFloat = 50) -> CGRect? {
        // Keep the knot centred on the braid and let the fringe fan out below it.
        for w in stride(from: 14.0, through: 6, by: -1) {
            let left = min(width-w-1,max(1,x-w/2))
            let space = obstacles.filter { $0.maxX > left && $0.minX < left+w && $0.maxY > 3 }
                .map(\.minY).min() ?? height
            let length = min(26, height-8, space-3.5)
            if length >= 14 {
                return CGRect(x:left,y:3,width:w,height:length)
            }
        }
        return nil
    }
}

private struct Theatre: View {
    let c: SkinContext
    var side: Bool { c.edge != .bottom }
    var body: some View {
        ZStack {
            DMAnimation(c, fps: 6) { time in
                Canvas { g, size in
                    let w = size.width, h = size.height
                    let n = Stage.count(w, side: side)
                    let pitch = w / CGFloat(n)
                    let shades = [0x220922,0x380d33,0x702055,0x943667,0x792257,0x480f40,0x320c30,0x531448,0x220922].map(ink)
                    let tilt = Stage.sway(time)
                    g.concatenate(CGAffineTransform(a: 1,b: 0,c: tilt/h,d: 1,tx: -tilt/2,ty: 0))
                    for i in -1...n {
                        let x = CGFloat(i)*pitch
                        let shift = 0.12*sin(Double(i)*2.47)*pitch
                        let next = 0.12*sin(Double(i+1)*2.47)*pitch
                        let start = x+shift, end = x+pitch+next
                        let r = CGRect(x: start-0.5,y: 0,width: end-start+1,height: h)
                        g.fill(Path(r), with: .linearGradient(Gradient(colors: shades),
                            startPoint: CGPoint(x:start,y:0), endPoint: CGPoint(x:end,y:0)))
                    }
                }
            }
            Canvas { g, s in
                let field = CGRect(origin: .zero,size: s)
                wash(&g, field, [0x140115,0xff84a2,0x290424,0x110318].map(ink), opacity: 0.19)
                for r in c.tiles {
                    g.fill(Path(roundedRect:r,cornerRadius:6), with:.color(ink(0x14051c).opacity(0.36)))
                }
                func button(_ rect: CGRect?, _ active: Bool) {
                    guard let r = rect else { return }
                    let shape = Path(roundedRect:r,cornerRadius:4)
                    g.fill(shape,with:.color(ink(active ? 0x99431d : 0x21071f).opacity(active ? 0.9 : 0.4)))
                    if active { g.stroke(shape,with:.color(ink(0xffda85)),lineWidth:1.4) }
                }
                button(c.addButton,c.hoveredControl == .add)
                button(c.settingsButton,c.hoveredControl == .settings)
                button(c.pinButton,c.hoveredControl == .pin)
            }
            ForEach(c.tiles.indices,id: \.self) { i in
                let r = c.tiles[i]
                let on = (c.pressedIndex ?? c.hoveredIndex) == i
                Opening(amount: on ? 1 : 0)
                    .frame(width:r.width,height:r.height)
                    .position(x:r.midX,y:r.midY)
                    .animation(.easeOut(duration:0.36),value:on)
            }
            Canvas { g, s in
                let w = s.width
                let boards = CGRect(x:0,y:s.height-4,width:w,height:4)
                wash(&g,boards,[0xe4a363,0x884221,0x562412,0x341619].map(ink))
                for x in stride(from: 18.0,to:w,by:53) {
                    g.fill(Path(CGRect(x:x,y:boards.minY,width:1,height:4)),with:.color(.black.opacity(0.45)))
                }
                let obstacles = c.occupied + [c.separator].compactMap { $0 }
                let ends = [side ? 9.0 : 4.5, w-(side ? 9 : 7)]
                let cord = CGRect(x:ends[0],y:0.45,width:ends[1]-ends[0],height:3.45)
                wash(&g,cord,[0xa45919,0xffed98,0xd89133,0x713317].map(ink))
                for x in stride(from:cord.minX+1,to:cord.maxX-2,by:4) {
                    var p = Path()
                    p.move(to:CGPoint(x:x,y:3.7))
                    p.addLine(to:CGPoint(x:x+2.2,y:0.6))
                    g.stroke(p,with:.color(ink(0x77390f)),lineWidth:1.15)
                    g.translateBy(x:1.1,y:0)
                    g.stroke(p,with:.color(ink(0xffe890)),lineWidth:0.9)
                    g.translateBy(x:-1.1,y:0)
                }
                for x in ends {
                    if let r = Stage.tassel(x,width:w,obstacles:obstacles,height:s.height) { fringe(&g,r) }
                }
            }
        }
        .clipped()
    }

    func wash(_ g: inout GraphicsContext,_ r:CGRect,_ colors:[Color],opacity:Double = 1) {
        g.fill(Path(r),with:.linearGradient(Gradient(colors:colors.map{$0.opacity(opacity)}),
            startPoint:CGPoint(x:0,y:r.minY),endPoint:CGPoint(x:0,y:r.maxY)))
    }

    func fringe(_ context: inout GraphicsContext,_ r:CGRect) {
        var g = context
        g.translateBy(x:r.minX,y:r.minY)
        let w = r.width, h = r.height, m = w/2
        let gold = GraphicsContext.Shading.linearGradient(Gradient(colors:[0x995116,0xffdb65,0xfff5ba,0xd99324,0x87390e].map(ink)),startPoint:.zero,endPoint:CGPoint(x:w,y:0))
        let knot = min(8,h*0.37)
        let strands = w >= 11 ? 5 : 3
        let step = w / CGFloat(strands)
        for i in 0..<strands {
            let offset = (CGFloat(i)+0.5)*step-m
            var strand = Path()
            strand.move(to:CGPoint(x:m+offset*0.42,y:knot))
            strand.addQuadCurve(to:CGPoint(x:m+offset,y:h-abs(offset)*0.22),
                                control:CGPoint(x:m+offset,y:knot+2))
            let silk = Gradient(colors:[0xb76515,0xffe986,0xe99b2e,0xffe89b].map(ink))
            g.stroke(strand,with:.linearGradient(silk,startPoint:CGPoint(x:0,y:knot),
                     endPoint:CGPoint(x:0,y:h)),lineWidth:step*0.63)
        }
        g.fill(Path(ellipseIn:CGRect(x:w*0.19,y:0,width:w*0.62,height:knot)),with:gold)
        g.fill(Path(CGRect(x:w*0.16,y:knot-1,width:w*0.68,height:2.5)),with:.color(ink(0x782e0d)))
        g.fill(Path(CGRect(x:w*0.16,y:knot,width:w*0.68,height:1.4)),with:gold)
    }
}

private struct Opening: View, Animatable {
    var amount: CGFloat
    var animatableData: CGFloat {
        get { amount }
        set { amount = newValue }
    }

    var body: some View {
        Canvas { g,s in
            guard amount > 0 else { return }
            g.opacity = amount
            let m = Stage.openingWidth(s)/2, h = s.height
            g.translateBy(x:s.width/2,y:0)

            // Two diffuse pools of light, one overhead and one on the stage.
            func glow(_ y: CGFloat, _ rx: CGFloat, _ ry: CGFloat, _ colors: [Color]) {
                var light = g
                light.translateBy(x:0,y:y)
                light.scaleBy(x:rx,y:ry)
                light.fill(Path(ellipseIn:CGRect(x:-1,y:-1,width:2,height:2)),
                           with:.radialGradient(Gradient(colors:colors),center:.zero,startRadius:0,endRadius:1))
            }
            glow(h*0.48,m*1.22,h,[ink(0x994819),ink(0x722337),.clear])
            glow(0,m*0.58,h*0.68,[ink(0xffde8a),ink(0xde782c).opacity(0.48),.clear])
            glow(h*0.95,m*0.86,h*0.27,[ink(0xf8a332),ink(0xff8924).opacity(0.4),.clear])
            glow(h*0.95,m*0.67,min(4,h*0.09),[ink(0xffedab),ink(0xffbe53),.clear])

            for direction in [-1.0,1.0] {
                var panel = g
                panel.scaleBy(x:direction,y:1)
                // Each pleat sweeps into the tie, then flares back towards centre.
                func pleat(_ t:CGFloat) -> Path {
                    let top = m*(0.16*amount + t*(1-0.16*amount))
                    let waist = m*(0.76*amount + t*(1-0.76*amount))
                    let foot = m*(0.44*amount + t*(1-0.44*amount))
                    var p = Path()
                    p.move(to:CGPoint(x:top,y:0))
                    p.addCurve(to:CGPoint(x:waist,y:h*0.61),
                               control1:CGPoint(x:top,y:h*0.29),
                               control2:CGPoint(x:waist*0.78+top*0.22,y:h*0.56))
                    p.addCurve(to:CGPoint(x:foot,y:h),
                               control1:CGPoint(x:waist-m*0.19*amount,y:h*0.65),
                               control2:CGPoint(x:foot,y:h*0.83))
                    return p
                }
                let tones = [0x450d31,0x9f345b,0x6a194a,0x310925,0x74174c,0x922454,0x41092f,0x250a22]
                for (index,tone) in tones.enumerated() {
                    var fold = pleat(CGFloat(index)/CGFloat(tones.count))
                    fold.addLine(to:CGPoint(x:m,y:h))
                    fold.addLine(to:CGPoint(x:m,y:0))
                    fold.closeSubpath()
                    let velvet = Gradient(colors:[ink(tone),ink(tone),ink(0x340926),ink(tone)])
                    panel.fill(fold,with:.linearGradient(velvet,startPoint:.zero,endPoint:CGPoint(x:0,y:h)))
                }
                let edge = Gradient(colors:[0xffbb67,0xa4453a,0x94333c,0xb6483a,0xffbf65].map(ink))
                panel.stroke(pleat(0),with:.linearGradient(edge,startPoint:.zero,endPoint:CGPoint(x:0,y:h)),lineWidth:1.25)
                var tie = Path()
                tie.move(to:CGPoint(x:m*0.74*amount,y:h*0.6))
                tie.addQuadCurve(to:CGPoint(x:m,y:h*0.56),control:CGPoint(x:m*0.9,y:h*0.65))
                panel.stroke(tie,with:.color(ink(0x400c1a)),lineWidth:3.6)
                panel.stroke(tie,with:.color(ink(0xeaa64c)),lineWidth:1.8)
            }
        }
    }
}
