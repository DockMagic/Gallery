import DockMagicKit
import SwiftUI

func roast(_ v: Int) -> Color {
    Color(red: Double(v >> 16)/255, green: Double((v >> 8)&255)/255, blue: Double(v&255)/255)
}

struct CremaRippleSkin: DockSkin {
    let id = "crema-ripple"
    let name = "Crema Ripple"
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 16) }
    var colors: SkinColors {
        SkinColors(palette: .mocha, hover: .clear, pressed: .black.opacity(0.16),
                   selected: roast(0xffca83).opacity(0.035), text: roast(0xfff5da),
                   secondaryText: roast(0xffedcf), separator: roast(0xffdead))
    }
    func background(_ c: SkinContext) -> some View { Coffee(c: c) }
}

enum Pour {
    static func phase(_ t: Double) -> Double { t * .pi / 88 }
    static func strength(_ age: Double) -> Double {
        let x = min(1, max(0, age/3.6))
        return 1-x*x*(3-2*x)
    }
    static let shade = 0.57
    static func lip(_ size: CGSize) -> CGFloat { min(10,min(size.width,size.height)*0.11) }
    static func spiral(_ tile: CGRect, _ size: CGSize) -> CGRect {
        let d = min(tile.width,tile.height,min(size.width,size.height)-2*lip(size)-4)
        return CGRect(x:tile.midX-d/2,y:tile.midY-d/2,width:d,height:d)
    }
    static func spoonSlot(_ size: CGSize, side: Bool, divider: CGRect?, buttons: [CGRect]) -> CGRect {
        if side {
            let start = (divider?.maxY ?? size.height-42)+1
            let width = min(15,(buttons.map(\.minX).min() ?? 17)-3)
            return CGRect(x:2,y:start,width:max(0,width),height:max(0,size.height-start-5))
        }
        let end = buttons.map(\.minX).min() ?? size.width-5
        let start = divider.map { $0.maxX+2 } ?? end-17
        return CGRect(x:start,y:size.height*0.14,width:max(0,end-start-2),height:size.height*0.72)
    }
}

struct Coffee: View {
    let c: SkinContext
    @State private var last: CGRect?
    @State private var released: Date?
    @State private var began: Date?
    @Environment(\.accessibilityReduceMotion) var still
    var side: Bool { c.edge != .bottom }
    var focus: CGRect? {
        guard let i = c.pressedIndex ?? c.hoveredIndex, c.tiles.indices.contains(i) else { return nil }
        return c.tiles[i]
    }
    var buttons: [CGRect] { [c.addButton,c.settingsButton].compactMap { $0 } }
    var body: some View {
        ZStack {
            Canvas { g,s in
                let bounds = CGRect(origin:.zero,size:s)
                let lip = Pour.lip(s)
                // Nested contours carry the glazed cross-section around the ends.
                let glaze = [0xbfb8b0,0xe4ded8,0xfffdf9,0xffffff,0xffffff,0xfffaf1,0xf5ede4,0xded4ca,0xb4a79a,0x796052]
                for (index,tone) in glaze.enumerated() {
                    let inset = lip*CGFloat(index)/10
                    let contour = Path(roundedRect:bounds.insetBy(dx:inset,dy:inset),cornerRadius:16-inset)
                    g.fill(contour,with:.color(roast(tone)))
                }
                let cup = Path(roundedRect:bounds.insetBy(dx:lip,dy:lip),cornerRadius:16-lip)
                let colors = [0xac4c10,0xffb65a,0xe88b31,0xc46218,0x90370a,0xbe550d,0xeb8827,0xffb65a,0xb04c15]
                g.fill(cup,with:.linearGradient(Gradient(colors:colors.map(roast)),startPoint:side ? CGPoint(x:lip,y:0) : CGPoint(x:0,y:lip),endPoint:side ? CGPoint(x:s.width-lip,y:0) : CGPoint(x:0,y:s.height-lip)))
            }
            DMAnimation(c, fps: 6) { t in
                Canvas { g,s in
                    let lip = Pour.lip(s)
                    g.clip(to:Path(roundedRect:CGRect(origin:.zero,size:s).insetBy(dx:lip,dy:lip),cornerRadius:16-lip))
                    let depth = side ? s.width : s.height
                    let length = side ? s.height : s.width
                    let count = max(1,Int((length/(depth*2.7)).rounded()))
                    let step = length/CGFloat(count)
                    for i in 0..<count {
                        let x = (CGFloat(i)+0.5)*step
                        let y = depth*(0.48+0.08*sin(Double(i)*7.6))
                        let center = side ? CGPoint(x:y,y:x) : CGPoint(x:x,y:y)
                        let w = step*1.47
                        let h = depth*1.17
                        let area = CGRect(x:center.x-(side ? h:w)/2,y:center.y-(side ? w:h)/2,width:side ? h:w,height:side ? w:h)
                        let angle = Pour.phase(t)+Double(i)*2.37
                        marbling(&g,area,angle,1,false)
                    }
                    if let r = focus ?? last {
                        let age = released.map { -$0.timeIntervalSinceNow } ?? 0
                        let power = focus != nil ? 1 : (still ? 0 : Pour.strength(age))
                        if power > 0 {
                            let elapsed = still ? 0 : -(began?.timeIntervalSinceNow ?? 0)
                            let turn = 0.20*elapsed - (1-power)*2.8
                            g.opacity = power
                            marbling(&g,Pour.spiral(r,s),turn,power,true)
                        }
                    }
                }
            }
            Canvas { g,s in
                let lip = Pour.lip(s)
                let cup = CGRect(origin:.zero,size:s).insetBy(dx:lip,dy:lip)
                let inside = Path(roundedRect:cup,cornerRadius:16-lip)
                var shadow = g
                shadow.clip(to:inside)
                for width: CGFloat in [9,5,2] {
                    shadow.stroke(inside,with:.color(roast(0x371000).opacity(0.22)),lineWidth:width)
                }
                for tile in c.tiles {
                    let r = tile.intersection(cup)
                    let plate = Path(roundedRect:r,cornerRadius: min(7,min(r.width,r.height)*0.12))
                    g.fill(plate,with:.color(roast(0x200901).opacity(Pour.shade)))
                    if tile == focus {
                        g.stroke(plate,with:.color(roast(0xffcf67)),lineWidth:2.3)
                    }
                }
                for (frame,control) in [(c.pinButton,SkinControl.pin),(c.addButton,.add),(c.settingsButton,.settings)] {
                    if let r = frame {
                        let p = Path(roundedRect:r,cornerRadius:5)
                        g.fill(p,with:.color(roast(0x270b03).opacity(0.68)))
                        if c.hoveredControl == control { g.stroke(p,with:.color(roast(0xffdf94)),lineWidth:2) }
                    }
                }
                let slot = Pour.spoonSlot(s,side:side,divider:c.separator,buttons:buttons)
                let obstacles = c.occupied + [c.separator].compactMap { $0 }
                if !obstacles.contains(where: { $0.intersects(slot) }) {
                    spoon(&g,slot)
                }
            }
        }.onChange(of:focus) { old,new in
            if let new { last = new; began = Date(); released = nil }
            else { last = old; released = Date() }
        }
    }
}

func spoon(_ ctx: inout GraphicsContext,_ slot: CGRect) {
    let scale = min(slot.height/40,slot.width/13)
    guard scale >= 0.69 else { return }
    var g = ctx
    g.translateBy(x:slot.midX,y:slot.midY)
    g.rotate(by:.degrees(90))
    g.scaleBy(x:scale,y:scale)
    var handle = Path()
    handle.move(to:CGPoint(x:-9,y:-1.4))
    handle.addQuadCurve(to:CGPoint(x:16,y:-2.5),control:CGPoint(x:6,y:-1))
    handle.addCurve(to:CGPoint(x:16,y:2.5),control1:CGPoint(x:20,y:-3),control2:CGPoint(x:20,y:3))
    handle.addQuadCurve(to:CGPoint(x:-9,y:1.4),control:CGPoint(x:6,y:1))
    let bowl = Path(ellipseIn:CGRect(x:-19,y:-5.4,width:14,height:10.8))
    for p in [handle,bowl] {
        g.stroke(p,with:.color(roast(0x381c0e)),lineWidth:1.4)
        let h: CGFloat = p.boundingRect.height/2
        g.fill(p,with:.linearGradient(Gradient(colors:[.white,roast(0x89909a),.white,roast(0xced6e0)]),startPoint:CGPoint(x:0,y:-h),endPoint:CGPoint(x:0,y:h)))
    }
    g.stroke(bowl,with:.color(.white),lineWidth:0.9)
}

func marbling(_ g: inout GraphicsContext,_ r: CGRect,_ angle: Double,_ power: Double,_ stir: Bool) {
    func point(_ a: Double,_ radius: Double) -> CGPoint {
        let x = cos(a), y = sin(a)
        return CGPoint(x:r.midX+x*radius*r.width/2,y:r.midY+y*radius*r.height/2)
    }
    if stir { g.fill(Path(ellipseIn:r),with:.color(roast(0x511801).opacity(0.91))) }
    let tones = stir ? [0xffbb65,0xd97925] : [0x511402,0xfba743,0x731f03,0xffb75b,0x481300,0xe68b32]
    for (i,tone) in tones.enumerated() {
        let phase = angle + Double(i)*6.283185/Double(tones.count)
        var p = Path()
        for j in 0...120 {
            let u = Double(min(j,120-j))/60
            let a = phase+u*(stir ? 3.8+power*6.5 : 4.4)
            let width = sin(u * .pi)*(stir ? 0.092 : 0.115)*(0.75+0.25*sin(11*u+phase-angle))
            let radius = 0.06+0.94*u+(j>60 ? width : -width)
            let q = point(a,radius)
            if j == 0 { p.move(to:q) } else { p.addLine(to:q) }
        }
        p.closeSubpath()
        g.fill(p,with:.color(roast(tone).opacity(stir ? 1 : 0.89)))
    }
    for j in 0..<(stir ? 0 : 15) {
        let a = angle+Double(j/3)*2.43+Double(j%3)*0.16
        let q = point(a,0.60+0.11*sin(Double(j)*3.7))
        let b: CGFloat = [3.25,1.95,1.45][j%3]
        let disk = Path(ellipseIn:CGRect(x:q.x-b,y:q.y-b,width:b*2,height:b*2))
        g.fill(disk,with:.color(roast(0x632405)))
        g.stroke(disk,with:.color(roast(0xffbb65)),lineWidth:1.15)
        if j%3 == 0 { g.fill(Path(ellipseIn:CGRect(x:q.x-1.7,y:q.y-1.9,width:2,height:1.6)),with:.color(roast(0xffbb65))) }
    }
}
