import DockMagicKit
import SwiftUI

struct SurfResinSkin: DockSkin {
    let id = "surf-resin"
    let name = "Surf Resin"
    var shell: SkinShell { .bare }
    var colors: SkinColors {
        SkinColors(palette: .lagoon, hover: .clear, pressed: .clear, selected: .clear,
                   text: ink(0x032e4b), secondaryText: ink(0x184b61), separator: ink(0x075360))
    }
    func background(_ c: SkinContext) -> some View {
        SurfDeck(c: c)
    }
}

func ink(_ hex: Int, _ opacity: Double = 1) -> Color {
    Color(red: Double(hex >> 16) / 255, green: Double((hex >> 8) & 255) / 255,
          blue: Double(hex & 255) / 255, opacity: opacity)
}

typealias GC = GraphicsContext
typealias Pt = CGPoint

func ramp(_ colors: [Color], _ start: Pt, _ end: Pt) -> GC.Shading {
    .linearGradient(Gradient(colors: colors), startPoint: start, endPoint: end)
}
func down(_ r: CGRect, _ colors: [Int]) -> GC.Shading {
    ramp(colors.map { ink($0) }, Pt(x:r.midX,y:r.minY), Pt(x:r.midX,y:r.maxY))
}

struct SurfDeck: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) var reduce
    var body: some View {
        let side = c.edge != .bottom
        let board = Blank(size:c.size, side:side)
        ZStack(alignment: .topLeading) {
            Canvas { g,_ in board.base(&g) }
            DMAnimation(c, fps: 7) { t in
                Canvas { g,_ in board.pour(&g, time:c.isPreview ? 0 : t) }
            }
            Canvas { g,_ in
                board.finish(&g)
                for (i, r) in c.tiles.enumerated() {
                    Panel(rect:r, side:side).draw(&g, index:i)
                }
                if let r = c.pinButton {
                    seat(&g,r,c.hoveredControl == .pin,c.pressedControl == .pin)
                }
                if let r = c.addButton {
                    seat(&g,r,c.hoveredControl == .add,c.pressedControl == .add)
                }
                if let r = c.settingsButton {
                    seat(&g,r,c.hoveredControl == .settings,c.pressedControl == .settings)
                }
            }
        }.overlay(alignment: .topLeading) {
            if let i = c.pressedIndex ?? c.hoveredIndex, c.tiles.indices.contains(i), c.dockVisible || c.isPreview {
                let r = c.tiles[i]
                let panel = Panel(rect:r, side:side)
                Breaker(panel:panel, fixed:reduce || c.isPreview, pressed:c.pressedIndex == i)
                    .id(i)
            }
        }
        .frame(width:c.size.width,height:c.size.height)
    }

    func seat(_ g:inout GC,_ r:CGRect,_ hover:Bool,_ pressed:Bool) {
        let d = min(r.width,r.height)
        let housing = CGRect(x:r.midX-d*0.54,y:r.midY-d*0.54,width:d*1.08,height:d*1.08)
        let rim = Path(ellipseIn:housing)
        g.fill(rim,with:down(housing,[0x034851,0x06868a,0xe2fff7]))
        let lens = housing.insetBy(dx:d*0.077,dy:d*0.077)
        let colors = pressed ? [0x3cb8b7,0x94f4dd] : hover ? [0xffffeb,0xffc190] : [0xf5fff1,0xa9f4e2,0x58d5cf]
        g.fill(Path(ellipseIn:lens),with:down(lens,colors))
    }
}

// Model the blank in nose-to-tail coordinates on all three edges.
struct Blank {
    let side: Bool
    let length, breadth: CGFloat
    init(size:CGSize, side:Bool) {
        self.side = side
        length = side ? size.height : size.width
        breadth = side ? size.width : size.height
    }
    func local(_ g:GC) -> GC {
        var ctx = g
        if side {
            ctx.translateBy(x:breadth,y:0)
            ctx.rotate(by:.degrees(90))
        }
        return ctx
    }
    func shape(_ inset:CGFloat) -> Path {
        let b = breadth - 2*inset
        let a = min((length - 2*inset)*0.45,b * (side ? 0.80 : 0.60))
        let end = length-inset
        let hi = breadth-inset
        let mid = breadth/2
        var p = Path()
        p.move(to:Pt(x:inset,y:mid))
        p.addCurve(to:Pt(x:inset+a,y:inset),control1:Pt(x:inset,y:inset+0.11*b),control2:Pt(x:inset+a*0.50,y:inset))
        p.addLine(to:Pt(x:end-a,y:inset))
        p.addCurve(to:Pt(x:end,y:mid),control1:Pt(x:end-0.50*a,y:inset),control2:Pt(x:end,y:inset+0.11*b))
        p.addCurve(to:Pt(x:end-a,y:hi),control1:Pt(x:end,y:hi-0.11*b),control2:Pt(x:end-a*0.5,y:hi))
        p.addLine(to:Pt(x:inset+a,y:hi))
        p.addCurve(to:Pt(x:inset,y:mid),control1:Pt(x:inset+a*0.5,y:hi),control2:Pt(x:inset,y:hi-0.11*b))
        p.closeSubpath()
        return p
    }
    var box: CGRect { CGRect(x:0,y:0,width:length,height:breadth) }
    func base(_ dest:inout GC) {
        let g = local(dest)
        g.fill(shape(0), with:down(box,[0x00798a,0x004551,0x012f40]))
        g.fill(shape(1), with:down(box,[0x35c4c9,0x009896,0x5dedd7,0x22cec3,0x009897,0x016080]))
    }
    func pour(_ dest:inout GC, time: Double) {
        var g = local(dest)
        g.clip(to:shape(1))
        let phase = time * .pi / 20
        for bank in 0...1 {
            var ctx = g
            if bank == 1 {
                ctx.translateBy(x:length,y:breadth)
                ctx.scaleBy(x:-1,y:-1)
            }
            var x:CGFloat = -105
            var i = 0
            while x < length + 50 {
                let k = Double(i)*2.41 + Double(bank)*4.1
                let w = 102 + 42*cos(k)
                let t = phase + k
                let twist = 6 * sin(t)
                var f = ctx
                f.translateBy(x:x+20*sin(t),y:breadth*(0.069+0.035*cos(t)))
                f.scaleBy(x:w/100,y:breadth/76 * (1.05 + 0.26*sin(k*2)))
                var curl = Path()
                curl.move(to:Pt(x:-20,y:-10))
                curl.addCurve(to:Pt(x:61,y:3),control1:Pt(x:13,y:-24),control2:Pt(x:49+twist,y:19+twist*0.6))
                curl.addCurve(to:Pt(x:46,y:0),control1:Pt(x:69+twist,y:-5),control2:Pt(x:51,y:-8))
                curl.addCurve(to:Pt(x:90,y:4),control1:Pt(x:61,y:-5),control2:Pt(x:67,y:7-twist*0.8))
                curl.addCurve(to:Pt(x:142,y:0),control1:Pt(x:116,y:13),control2:Pt(x:110,y:-18))
                curl.addCurve(to:Pt(x:48,y:11),control1:Pt(x:103,y:-3),control2:Pt(x:81-twist,y:18-twist))
                curl.addCurve(to:Pt(x:-20,y:-10),control1:Pt(x:19,y:5),control2:Pt(x:5,y:-14))
                f.fill(curl,with:ramp([ink(0x009298,0),ink(0x014e6d,0.97),ink(0x00aeaf,0.85),ink(0x8affd2,0.85),ink(0x79f9ee,0)],Pt(x:-18,y:5),Pt(x:140,y:-3)))
                f.translateBy(x:8*cos(t),y:-4)
                f.fill(curl,with:ramp([ink(0xcefff0,0),ink(0xcbffeb,0.88),ink(0x008ea2,0.4),ink(0x36fbfc,0)],Pt(x:0,y:0),Pt(x:125,y:0)))
                x += w
                i += 1
            }
        }
    }
    func finish(_ dest:inout GC) {
        var g = local(dest)
        g.clip(to:shape(0.7))
        let d = min(7,breadth*0.095)
        let wood = CGRect(x:0,y:(breadth-d)/2,width:length,height:d)
        g.fill(Path(wood),with:down(wood,[0x61321e,0xffebaf,0xcd8147,0x9a4925,0xf0b364,0xffda93,0x55281d]))
        // Long, broken reflections along the crowned rails.
        let glint = ramp([ink(0xfafff1,0.25),.white,ink(0xcefff8,0.17),.white,ink(0xcdfded,0.04),
                          ink(0xe2fff4,0.9),.clear,ink(0xbcfff6,0.89),.clear],
                         Pt(x:0,y:0), Pt(x:length,y:breadth))
        g.stroke(shape(3.6),with:glint,lineWidth:1.75)
        g.stroke(shape(1.4),with:ramp([ink(0xe4fff6),ink(0x55e8da,0.6),ink(0x023d57)],.zero,Pt(x:1,y:breadth)),lineWidth:1.8)
        g.stroke(shape(3),with:ramp([ink(0xfffdee,0.35),ink(0x00a6a4,0.1),ink(0x75fff3,0.68)],.zero,Pt(x:0,y:breadth)),lineWidth:0.8)
    }
}
