import DockMagicKit
import SwiftUI

private func ink(_ rgb: Int) -> Color {
    Color(red: Double(rgb >> 16)/255, green: Double((rgb >> 8)&255)/255, blue: Double(rgb&255)/255)
}

struct ShojiEveningSkin: DockSkin {
    let id = "shoji-evening"
    let name = "Shoji Evening"
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 4) }
    var colors: SkinColors {
        SkinColors(hover: .clear, pressed: ink(0x664422).opacity(0.05),
                   selected: ink(0x527041).opacity(0.06), text: ink(Room.primary),
                   secondaryText: ink(Room.secondary), separator: ink(0x72523e))
    }
    func background(_ c: SkinContext) -> some View { Screens(c: c) }
}

enum Room {
    static let primary = 0x292722
    static let secondary = 0x49443b
    static func gap(_ width: CGFloat) -> CGFloat { min(15, width * 0.24) }
    static func breeze(_ t: Double, _ i: Int) -> Double {
        let phase = t * 0.17 + Double(i) * 1.3
        return 0.8 * sin(phase) + 0.2 * sin(phase * 2.4)
    }
    static func leaf(_ a: CGPoint, _ b: CGPoint) -> Path {
        let x = b.x-a.x, y = b.y-a.y
        var p = Path()
        p.move(to: a)
        p.addQuadCurve(to: b, control: CGPoint(x:a.x+x*0.42-y*0.46,y:a.y+y*0.42+x*0.46))
        p.addQuadCurve(to: a, control: CGPoint(x:a.x+x*0.56+y*0.22,y:a.y+y*0.56-x*0.22))
        return p
    }
    static let twig: Path = {
        var stem = Path()
        stem.move(to: CGPoint(x:1,y:2))
        stem.addQuadCurve(to: CGPoint(x:32,y:15), control:CGPoint(x:18,y:5))
        var p = stem.strokedPath(.init(lineWidth:1.2))
        func blade(_ x:CGFloat,_ y:CGFloat,_ u:CGFloat,_ v:CGFloat) {
            p.addPath(leaf(CGPoint(x:x,y:y),CGPoint(x:u,y:v)))
        }
        blade(8,4,6,24)
        blade(14,6,32,2)
        blade(17,7,21,29)
        blade(24,11,43,10)
        blade(29,13,39,31)
        return p
    }()
}

private struct Screens: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) var reduce
    func shadows(_ t: Double) -> some View {
                Canvas { g,_ in
                    for (i,r) in c.tiles.enumerated() {
                        let drift = CGFloat(Room.breeze(t,i))
                        let count = max(1,Int(r.width/87))
                        let cell = r.width/CGFloat(count)
                        let s = min(1.35,(cell-5)/49,(r.height-4)/36)
                        guard s >= 0.52 else { continue }
                        for j in 0..<count {
                            var layer = g
                            let flip = (i+j)%2 == 0
                            let x = r.minX + cell*(CGFloat(j)+0.5)
                            let travel = (cell-44*s)/2-2
                            let center = x + travel*(0.65*drift + (flip ? 0.3 : -0.3))
                            let wave = CGFloat(sin(t*0.13+Double(i+j)))
                            let y: CGFloat = r.minY + 2 + (r.height-32*s-4)*(0.5+0.42*wave)
                            layer.translateBy(x:center,y:y)
                            layer.scaleBy(x:flip ? -s : s,y:s)
                            layer.translateBy(x:-22,y:0)
                            layer.fill(Room.twig,with:.color(ink(0x544e32).opacity(0.105)))
                        }
                    }
                }
                .blur(radius:0.85)
    }
    var body: some View {
        let bottom = c.edge == .bottom
        let w = c.size.width, h = c.size.height
        ZStack(alignment:.topLeading) {
            LinearGradient(colors:[ink(0xead6b5),ink(0xfff7e5),ink(0xe7ceab)],startPoint:.top,endPoint:.bottom)
            ForEach(c.tiles.indices, id: \.self) { i in
                let r = c.tiles[i]
                let open = c.hoveredIndex == i || c.pressedIndex == i
                let gap = Room.gap(r.width)
                ZStack(alignment:.leading) {
                    Garden().frame(width:gap)
                    Paper(open:open)
                        .frame(width:r.width,height:r.height)
                        .offset(x:open ? gap : 0)
                }
                .frame(width:r.width,height:r.height)
                .clipped()
                .overlay(Rectangle().strokeBorder(open ? ink(0x704229) : ink(0x63452f), lineWidth:open ? 2 : 1))
                .animation(reduce ? nil : .easeInOut(duration:1.25), value:open)
                .position(x:r.midX,y:r.midY)
            }
            DMAnimation(c, fps: 6) { t in
                shadows(t)
            }
            Canvas { g,_ in
                func strip(_ d:CGFloat,_ size:CGFloat,_ color:Int) {
                    let r = bottom ? CGRect(x:0,y:d,width:w,height:size) : CGRect(x:d,y:0,width:size,height:h)
                    g.fill(Path(r),with:.color(ink(color)))
                }
                let end = bottom ? h : w
                for r in c.tiles {
                    for edge in bottom ? [r.minX,r.maxX-1] : [r.minY,r.maxY-1] {
                        let post = bottom ? CGRect(x:edge,y:0,width:1,height:h) : CGRect(x:0,y:edge,width:w,height:1)
                        g.fill(Path(post),with:.color(ink(0x63452f)))
                    }
                }
                strip(0,1.5,0x543524)
                strip(1.5,0.5,0xb37c50)
                strip(end-3,3,0x482d20)
                strip(end-2.5,1,0xad7041)
                if !bottom {
                    g.fill(Path(CGRect(x:0,y:h-3,width:w,height:3)),with:.color(ink(0x543524)))
                }
                for (button,active) in [(c.addButton,c.hoveredControl == .add),(c.settingsButton,c.hoveredControl == .settings),(c.pinButton,c.hoveredControl == .pin)] {
                    if let r = button, active {
                        g.fill(Path(roundedRect:r,cornerRadius:3),with:.color(ink(0xc1cf9c)))
                    }
                }
            }
        }.frame(width:w,height:h)
    }
}

private struct Paper: View {
    let open: Bool
    var body: some View {
        Canvas { g,size in
            let w = size.width, h = size.height
            let rect = CGRect(origin:.zero,size:size)
            let shades = open ? [0xefd198,0xffedc0,0xffe3ac] : [0xead9bc,0xfff9eb,0xf6e8cd]
            g.fill(Path(rect),with:.linearGradient(Gradient(colors:shades.map(ink)),startPoint:.zero,endPoint:CGPoint(x:w*0.25,y:h)))
            var lattice = Path()
            let columns = max(2,Int((w/31).rounded()))
            let rows = max(2,Int((h/22).rounded()))
            for j in 1..<columns {
                lattice.addRect(CGRect(x:w*CGFloat(j)/CGFloat(columns)-0.6,y:0,width:1.2,height:h))
            }
            for j in 1..<rows {
                lattice.addRect(CGRect(x:0,y:h*CGFloat(j)/CGFloat(rows)-0.6,width:w,height:1.2))
            }
            g.fill(lattice,with:.color(ink(0x714520).opacity(0.19)))
            g.stroke(Path(rect.insetBy(dx:2.5,dy:2.5)),with:.color(ink(0x955e30).opacity(0.32)),lineWidth:0.8)
            g.fill(Path(CGRect(x:0,y:0,width:1.2,height:h)),with:.color(open ? ink(0xe0bf8b) : ink(0x694027)))
        }
    }
}

private struct Garden: View {
    var body: some View {
        Canvas { g,size in
            let w = size.width, h = size.height
            g.fill(Path(CGRect(origin:.zero,size:size)),with:.linearGradient(Gradient(colors:[ink(0xe5f3cb),ink(0xb5da93),ink(0x94bf78)]),startPoint:.zero,endPoint:CGPoint(x:0,y:h)))
            let n = max(2,Int(h/14))
            g.opacity = 0.85
            let step = (h-5)/CGFloat(n)
            var stem = Path()
            stem.move(to:CGPoint(x:w*0.48,y:h))
            stem.addLine(to:CGPoint(x:w*0.48,y:step))
            g.stroke(stem,with:.color(ink(0x73944b)),lineWidth:1)
            for j in 0..<n {
                let y = CGFloat(j)*step+3
                let tip = CGPoint(x:w*(j%2 == 0 ? 0.85 : 0.14),y:y)
                g.fill(Room.leaf(CGPoint(x:w*0.48,y:y+step*0.9),tip),with:.color(ink(j%2 == 0 ? 0x659446 : 0x789e4d)))
            }
            g.opacity = 1
            g.fill(Path(CGRect(origin:.zero,size:size)),with:.linearGradient(Gradient(colors:[.clear,ink(0xf4ffd7).opacity(0.75)]),startPoint:CGPoint(x:w*0.25,y:0),endPoint:CGPoint(x:w,y:0)))
        }
    }
}
