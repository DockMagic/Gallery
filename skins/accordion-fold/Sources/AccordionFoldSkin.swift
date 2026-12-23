import DockMagicKit
import SwiftUI

func ink(_ value: Int) -> Color {
    Color(red: Double(value >> 16)/255, green: Double(value >> 8 & 255)/255, blue: Double(value & 255)/255)
}

struct AccordionFoldSkin: DockSkin {
    let id = "accordion-fold"
    let name = "Accordion Fold"
    var shell: SkinShell { .bare }
    var colors: SkinColors {
        SkinColors(palette: .evergreen, hover: .clear, pressed: .clear,
                   selected: ink(0x087352).opacity(0.08), text: ink(0x073929),
                   secondaryText: ink(0x235441), separator: ink(0x245e49))
    }
    func background(_ c: SkinContext) -> some View { Paper(c: c) }
}

// Independent travel lets the previous fold settle as the next one opens.
struct Travel: VectorArithmetic {
    var values: [Double] = []
    static var zero: Travel { Travel() }
    subscript(i: Int) -> Double { values.indices.contains(i) ? values[i] : 0 }
    static func + (a: Travel, b: Travel) -> Travel {
        Travel(values: (0..<max(a.values.count,b.values.count)).map { a[$0]+b[$0] })
    }
    static func - (a: Travel, b: Travel) -> Travel {
        Travel(values: (0..<max(a.values.count,b.values.count)).map { a[$0]-b[$0] })
    }
    mutating func scale(by rhs: Double) { values = values.map { $0*rhs } }
    var magnitudeSquared: Double { values.reduce(0) { $0+$1*$1 } }
}

struct Paper: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) var reduce
    var body: some View {
        let target = Travel(values: c.tiles.indices.map { i in
            if c.pressedIndex == i { return -0.45 }
            return c.hoveredIndex == i ? (c.isPreview ? 0.72 : 1) : 0
        })
        let animate = c.dockVisible && !reduce && !c.isPreview
        Sheet(c: c, animatableData: target)
            .animation(animate ? .easeInOut(duration: c.pressedIndex == nil ? 0.58 : 0.16) : nil, value: target)
            .id(animate)
    }
}

struct Sheet: View, Animatable {
    let c: SkinContext
    var animatableData: Travel
    var side: Bool { c.edge != .bottom }
    func aligned(_ r: CGRect) -> CGRect {
        side ? CGRect(x:r.minY,y:r.minX,width:r.height,height:r.width) : r
    }

    // Expand the two hinge zones, borrowing width from the neighbouring folds.
    static func shift(_ distance: CGFloat, _ unit: CGFloat) -> CGFloat {
        let u = abs(distance)/unit
        let amount = min(1.05*u, max(0, 1.05 - 0.32*(u-1)))
        return (distance < 0 ? -amount : amount)*unit
    }

    var body: some View {
        Canvas { g, size in
            let bounds = aligned(CGRect(origin:.zero,size:size))
            if c.edge == .left { g.translateBy(x:size.width,y:0); g.scaleBy(x:-1,y:1) }
            if side { g.concatenate(CGAffineTransform(a:0,b:1,c:1,d:0,tx:0,ty:0)) }
            let h = bounds.height
            let w = bounds.width
            let unit = max(6,min(15,h*0.19))
            let tiles = c.tiles.map(aligned)
            var x: CGFloat = -unit*6
            var n = 0
            var previous: (CGPoint, CGPoint)?
            while x < w+unit*6 {
                let peak = n.isMultiple(of: 2)
                let phase = CGFloat(n)
                var position = x
                var open: CGFloat = 0
                for i in tiles.indices where animatableData[i] != 0 {
                    let r = tiles[i]
                    let t = CGFloat(animatableData[i])
                    for edge in [r.minX,r.maxX] {
                        position += Self.shift(x-edge,unit)*t
                        open = max(open,t*max(0,1-abs(x-edge)/(unit*3)))
                    }
                }
                let depth = unit*(0.56+0.08*sin(phase*1.7))*(1-0.68*open)
                let lean = unit*0.18*sin(phase*0.81)
                let top = CGPoint(x:position+lean,y:peak ? 0 : depth)
                let base = CGPoint(x:position-lean,y:peak ? h-depth : h)
                if let (a,b) = previous {
                    let colors = peak ? [0x4d9b82,0x8ed2b5,0xb3e8ce] : [0xf4fff5,0xd9fae6,0xa1d9bf]
                    var p = Path()
                    p.addLines([a,top,base,b])
                    p.closeSubpath()
                    let shade = GraphicsContext.Shading.linearGradient(Gradient(colors:colors.map(ink)),
                        startPoint:CGPoint(x:(a.x+b.x)/2,y:h/2),endPoint:CGPoint(x:position,y:h/2))
                    g.fill(p,with:shade)
                    var seam = Path()
                    seam.addLines([a,b])
                    g.stroke(seam,with:.color(peak ? ink(0x488e79) : .white),lineWidth:0.65)
                }
                previous = (top,base)
                x += unit*(1+0.14*sin(phase*1.21)+0.085*cos(phase*0.55))
                n += 1
            }
            for (i,r) in tiles.enumerated() {
                card(&g,r,animatableData[i],h)
            }
            for (rect,control) in [(c.pinButton,SkinControl.pin),(c.addButton,.add),(c.settingsButton,.settings)] {
                guard let rect else { continue }
                var r = aligned(rect)
                if c.edge == .left { r.origin.y = h-r.maxY }
                let d = min(r.width,r.height)*0.9
                let seat = CGRect(x:r.midX-d/2,y:r.midY-d/2,width:d,height:d)
                let p = Path(ellipseIn:seat)
                g.fill(p,with:.linearGradient(Gradient(colors:[ink(0x6ab89b),ink(0xe8fff0)]),startPoint:seat.origin,endPoint:CGPoint(x:seat.maxX,y:seat.maxY)))
                let face = Path(ellipseIn:seat.insetBy(dx:1.4,dy:1.4))
                g.fill(face,with:.color(c.pressedControl == control ? ink(0x8ed7b7) : c.hoveredControl == control ? .white : ink(0xd8f9e6)))
            }
        }
    }

    func card(_ g: inout GraphicsContext,_ r: CGRect,_ t: CGFloat,_ h: CGFloat) {
        let pad = min(h*0.205,side ? 11 : 9.5)
        let margin = pad-max(t,0)*min(1.3,pad*0.14)
        let inset: CGFloat = side ? 2 : (r.width > h*1.5 ? -0.8 : 0.8)
        let lift = t*min(4.8,pad*0.49)
        let box = CGRect(x:r.minX+inset-t,y:margin-lift,width:r.width-2*inset+t*2,height:h-2*margin)
        let face = Path(box)
        g.drawLayer { layer in
            layer.addFilter(.shadow(color:ink(0x073727).opacity(0.46),radius:1+max(t,0)*2.1,x:0.4,y:1.4+t*3))
            layer.fill(face,with:.color(.white))
        }
        for sx: CGFloat in [-1,1] {
            for sy: CGFloat in [-1,1] {
                var f = g
                f.translateBy(x:sx == 1 ? box.minX : box.maxX,y:sy == 1 ? box.minY : box.maxY)
                f.scaleBy(x:sx,y:sy)
                let d = min(h*0.22,side ? 13 : 10.5)
                let fold = min(3.5,pad*0.34)
                let reach = d*(side ? 1.08 : 0.94)+t*2
                let a = CGPoint(x:-1.5,y:d*0.83-t*2)
                let b = CGPoint(x:reach,y:-fold)
                let tip = CGPoint(x:-1.5,y:-fold)
                var flap = Path()
                flap.addLines([a,tip,b])
                flap.closeSubpath()
                var shade = f
                shade.translateBy(x:0.65,y:1.15)
                shade.fill(flap,with:.color(ink(0x124d36).opacity(0.26)))
                f.fill(flap,with:.linearGradient(Gradient(colors:[ink(0x22664f),ink(0x60bc96),ink(0xc5ffe0)]),startPoint:tip,endPoint:CGPoint(x:d*0.43,y:d*0.43)))
                var turn = Path()
                let crease = CGPoint(x:reach*0.5-0.75,y:(a.y-fold)*0.5)
                turn.addLines([tip,a,crease])
                f.fill(turn,with:.color(ink(0x246f56).opacity(0.77)))
                var lip = Path()
                lip.addLines([a,crease,b,CGPoint(x:reach*0.36,y:crease.y-1.9)])
                f.fill(lip,with:.color(ink(0xeaffef).opacity(0.73)))
            }
        }
    }
}
