import DockMagicKit
import SwiftUI

func ink(_ hex: Int) -> Color {
    Color(red: Double(hex >> 16)/255, green: Double(hex >> 8 & 255)/255, blue: Double(hex & 255)/255)
}

struct ReadingRoomSkin: DockSkin {
    static let cream = 0xfff4dc
    static let parchment = 0xf4dfbc
    let id = "reading-room"
    let name = "Reading Room"
    var colors: SkinColors {
        SkinColors(palette: .mocha, hover: ink(0xffbf65).opacity(0.08),
                   pressed: ink(0xffba60).opacity(0.14), selected: ink(0xffdfa1).opacity(0.09),
                   text: ink(Self.cream), secondaryText: ink(Self.parchment), separator: ink(0xb28b53))
    }
    func background(_ c: SkinContext) -> some View { ReadingRoom(c: c) }
}

enum Stacks {
    static func rows(_ size: CGSize, side: Bool) -> [CGRect] {
        guard size.width >= 8, size.height >= 14 else { return [] }
        let n = side ? max(1, Int((size.height / max(40,size.width * 1.26)).rounded())) : 1
        let h = size.height / CGFloat(n)
        return (0..<n).map { CGRect(x: 0, y: CGFloat($0)*h, width: size.width, height: h) }
    }

    static func featured(_ count: Int) -> Int { count > 5 ? count/2 : 0 }

    static func books(_ row: CGRect, seed: Int) -> [CGRect] {
        let h = min(row.height, row.width * 1.85)
        let weights: [CGFloat] = [1.2,0.85,1.08,0.74,1.35,0.96,1.1]
        let heights: [CGFloat] = [0.81,0.71,0.88,0.78,0.84,0.69,0.86]
        let n = max(1,Int((row.width / max(10,min(row.width / 4,h * 0.31))).rounded()))
        let widths = (0..<n).map { weights[($0+seed)%7] }
        let unit = row.width / widths.reduce(0,+)
        var x = row.minX
        return widths.enumerated().map { i,w in
            let candidate = featured(n)
            let height = h * (i == candidate ? 0.72 : heights[(i+seed*3)%7])
            defer { x += unit*w }
            return CGRect(x:x+0.35,y:row.maxY-h*0.075-height,width:w*unit-0.7,height:height)
        }
    }

    static func pulled(_ r: CGRect, row: CGRect, amount: CGFloat) -> CGRect {
        let lift = min(r.height*0.29,r.minY-row.minY-0.5)*amount
        let extra = min(r.width*0.16,row.maxX-r.maxX)*amount
        let left = min(extra,r.minX-row.minX)
        return CGRect(x:r.minX-left,y:r.minY-lift,width:r.width+left+extra,height:r.height+lift*0.58)
    }

    static func mote(_ time: Double, _ i: Int) -> (CGFloat,CGFloat,Double) {
        let k = Double(i)
        let p = (time/(10+k*0.8)+k*0.381).truncatingRemainder(dividingBy:1)
        return (0.07+0.072*k+0.045*sin(6.283185*p+k),0.89-0.81*p,sin(Double.pi*p))
    }
}

struct ReadingRoom: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) var reduced
    var body: some View {
        let side = c.edge != .bottom
        let reach = min(side ? c.size.height : c.size.width, side ? 130 : 190)
        ZStack(alignment: .topLeading) {
            Canvas { g,s in
                let bounds = CGRect(origin:.zero,size:s)
                g.fill(Path(bounds),with:.linearGradient(Gradient(colors:[ink(0x482618),ink(0x1c100e),ink(0x301912)]),startPoint:.zero,endPoint:CGPoint(x:side ? s.width : 0,y:side ? 0 : s.height)))
                for (i,tile) in c.tiles.enumerated() {
                    var local = g
                    local.translateBy(x:tile.minX,y:tile.minY)
                    let rows = Stacks.rows(tile.size,side:side)
                    for (j,row) in rows.enumerated() {
                        let seed = i*5+j
                        let books = Stacks.books(row,seed:seed)
                        for (b,r) in books.enumerated() {
                            spine(&local,r,b+seed,0)
                        }
                        if side { shelf(&local,row) }
                        local.fill(Path(row),with:.color(ink(0x130a0c).opacity(j == rows.count-1 ? 0.23 : 0.38)))
                    }
                }
                let light = CGPoint(x:side ? s.width*0.32 : 18,y:side ? 16 : 0)
                g.fill(Path(bounds),with:.radialGradient(Gradient(colors:[ink(0xffbd54).opacity(0.17),ink(0xf88d27).opacity(0.09),.clear]),center:light,startRadius:0,endRadius:reach))
                if !side { shelf(&g,bounds) }
            }
            ForEach(c.tiles.indices,id:\.self) { i in
                let r = c.tiles[i]
                let active = (c.pressedIndex ?? c.hoveredIndex) == i
                Pull(amount:active ? 1 : 0,side:side,index:i)
                    .frame(width:r.width,height:r.height)
                    .animation(reduced ? nil : .easeInOut(duration:0.28),value:active)
                    .offset(x:r.minX,y:r.minY)
            }
            DMAnimation(c, fps: 8) { t in
                Canvas { g,s in
                    for i in 0..<12 {
                        let (x,y,a) = Stacks.mote(t,i)
                        let d: CGFloat = i%3 == 0 ? 2.4 : 1.7
                        let box = CGRect(x:x*s.width,y:y*s.height,width:d,height:d)
                        guard c.tiles.contains(where: { $0.contains(box) }) else { continue }
                        g.fill(Path(ellipseIn:box),with:.color(ink(0xffdb8c).opacity(a*0.54)))
                    }
                }
            }.frame(width:side ? c.size.width : reach,height:side ? reach : c.size.height)
        }
    }
}

struct Pull: View, Animatable {
    var amount: CGFloat
    let side: Bool
    let index: Int
    var animatableData: CGFloat {
        get { amount }
        set { amount = newValue }
    }
    var body: some View {
        Canvas { g,s in
            guard amount > 0 else { return }
            let rows = Stacks.rows(s,side:side)
            guard !rows.isEmpty else { return }
            let j = rows.count/2
            let row = rows[j]
            let seed = index*5+j
            let books = Stacks.books(row,seed:seed)
            let b = Stacks.featured(books.count)
            let r = books[b]
            g.fill(Path(r),with:.color(ink(0x110909).opacity(amount)))
            spine(&g,Stacks.pulled(r,row:row,amount:amount),b+seed,amount)
            let outline = Path(roundedRect:CGRect(origin:.zero,size:s).insetBy(dx:0.8,dy:0.8),cornerRadius:min(9,s.height*0.18))
            g.stroke(outline,with:.color(ink(0xffce79).opacity(0.88*amount)),lineWidth:1.5)
        }
    }
}

func shelf(_ g: inout GraphicsContext,_ r: CGRect) {
    let h = min(4,r.height*0.085)
    let ledge = CGRect(x:r.minX,y:r.maxY-h,width:r.width,height:h)
    g.fill(Path(ledge),with:.linearGradient(Gradient(colors:[ink(0x855136),ink(0x4c2416),ink(0x1c0c07)]),startPoint:CGPoint(x:0,y:ledge.minY),endPoint:CGPoint(x:0,y:r.maxY)))
    let rail = CGRect(x:r.minX,y:r.maxY-h*0.65,width:r.width,height:h*0.41)
    g.fill(Path(rail),with:.linearGradient(Gradient(colors:[ink(0xeac176),ink(0x875521)]),startPoint:CGPoint(x:0,y:rail.minY),endPoint:CGPoint(x:0,y:rail.maxY)))
}

func spine(_ g: inout GraphicsContext,_ r: CGRect,_ n: Int,_ pull: CGFloat) {
    let leather = [0x883444,0x31604c,0x895525,0x68222f,0x214a40,0x792e32,0x85542b,0x2d584a]
    let shape = Path(roundedRect:r,cornerRadius:min(1.8,r.width*0.18))
    g.fill(shape,with:.color(ink(0x180e10)))
    g.fill(shape,with:.color(ink(leather[n%8]).opacity(0.59+0.19*pull)))
    g.fill(shape,with:.linearGradient(Gradient(colors:[.black.opacity(0.45),.white.opacity(0.055),.clear,.black.opacity(0.38)]),startPoint:CGPoint(x:r.minX,y:0),endPoint:CGPoint(x:r.maxX,y:0)))
    let gold = ink(0xffcf74).opacity(0.34+0.29*pull)
    for f: CGFloat in (n%3 == 0 ? [0.12,0.2,0.84,0.91] : [0.14,0.87]) {
        g.fill(Path(CGRect(x:r.minX+0.7,y:r.minY+r.height*f,width:r.width-1.4,height:min(1.35,r.height*0.038))),with:.color(gold))
    }
    if n%3 != 1 || pull > 0 {
        let d = min(3.7,r.width*0.27)
        var mark = Path()
        mark.move(to:CGPoint(x:r.midX,y:r.midY-d*1.45))
        mark.addLine(to:CGPoint(x:r.midX+d,y:r.midY))
        mark.addLine(to:CGPoint(x:r.midX,y:r.midY+d*1.45))
        mark.addLine(to:CGPoint(x:r.midX-d,y:r.midY))
        mark.closeSubpath()
        g.stroke(mark,with:.color(gold),lineWidth:1)
    }
    if pull > 0 {
        let pages = CGRect(x:r.minX+1.4,y:r.minY+0.6,width:r.width-2.8,height:r.height*0.075*pull)
        g.fill(Path(roundedRect:pages,cornerRadius:1),with:.color(ink(0xffdf99).opacity(pull*0.62)))
    }
}
