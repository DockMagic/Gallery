import DockMagicKit
import SwiftUI

func paint(_ n: Int) -> Color {
    Color(red: Double(n >> 16)/255, green: Double(n >> 8 & 255)/255, blue: Double(n & 255)/255)
}

struct BackyardHensSkin: DockSkin {
    let id = "backyard-hens"
    let name = "Backyard Hens"
    var colors: SkinColors {
        SkinColors(hover: .clear, pressed: .clear, selected: paint(0xffae30).opacity(0.22),
                   text: paint(0x311b17), secondaryText: paint(0x583323), separator: paint(0x893626))
    }
    var shell: SkinShell { SkinShell(cornerRadius: 9) }
    func background(_ c: SkinContext) -> some View { Yard(c: c) }
}

extension GraphicsContext {
    mutating func oval(_ x: CGFloat,_ y: CGFloat,_ w: CGFloat,_ h: CGFloat,_ color: Int) {
        fill(Path(ellipseIn: CGRect(x:x-w/2,y:y-h/2,width:w,height:h)),with:.color(paint(color)))
    }
    mutating func line(_ x: CGFloat,_ y: CGFloat,_ a: CGFloat,_ b: CGFloat,_ color: Int,_ w: CGFloat) {
        var p = Path()
        p.move(to: CGPoint(x:x,y:y))
        p.addLine(to: CGPoint(x:a,y:b))
        stroke(p,with:.color(paint(color)),style:StrokeStyle(lineWidth:w,lineCap:.round))
    }
    mutating func board(_ r: CGRect,_ color: Int,_ radius: CGFloat = 0) {
        fill(Path(roundedRect:r,cornerRadius:radius),with:.color(paint(color)))
    }
}

enum Resident { case hen, chick, dish }
struct Spot {
    let center: CGPoint
    let size: CGFloat
    let kind: Resident
    let mirror: Bool
}

enum Coop {
    static func arrange(_ tiles: [CGRect], size: CGSize, side: Bool, blocked: [CGRect]) -> [Spot] {
        let span = side ? size.width : size.height
        let unit = min(26, span * (side ? 0.31 : 0.39))
        let count = max(1,tiles.count-1)
        var result = [Spot]()
        let roles: [Resident] = [.hen,.chick,.hen,.dish,.hen]
        for i in 0..<count {
            let index = count > 5 ? Int((Double(i)*4/Double(count-1)).rounded()) : i
            if count > 5 && i != Int((Double(index)*Double(count-1)/4).rounded()) { continue }
            let kind = roles[index]
            let d = unit * (kind == .chick ? 0.81 : 1)
            let along: CGFloat
            if tiles.count < 2 {
                if let tile = tiles.first {
                    along = side ? tile.minY + d*0.5 : tile.maxX - d*0.46
                } else {
                    along = side ? size.height/2 : size.width/2
                }
            } else {
                let a = tiles[i], b = tiles[i+1]
                along = side ? (a.maxY+b.minY)/2 : (a.maxX+b.minX)/2
            }
            let center = side ? CGPoint(x:span*(index % 2 == 0 ? 0.25 : 0.75),y:along)
                              : CGPoint(x:along,y:span-d*0.51-1)
            let box = CGRect(x:center.x-d*0.61,y:center.y-d*0.77,width:d*1.22,height:d*1.27)
            if CGRect(origin:.zero,size:size).contains(box) && !blocked.contains(where: { box.intersects($0) }) {
                result.append(Spot(center:center,size:d,kind:kind,mirror:index == 2 || index == 1))
            }
        }
        return result
    }

    static func nearest(_ spots:[Spot], to point:CGPoint) -> Int? {
        func distance(_ i:Int) -> CGFloat {
            let p = spots[i].center
            return hypot(p.x-point.x,p.y-point.y)
        }
        return spots.indices.filter { spots[$0].kind == .hen }.min { distance($0)<distance($1) }
    }

    static func pose(_ t: Double, age: Double, birds: [Int], nearest: Int?) -> (actor:Int?,lift:Double,dip:Double) {
        if age < 1.65, let nearest {
            let u = min(1,max(0,age/0.54))
            return (nearest,4*u*(1-u),0)
        }
        let phase = t.truncatingRemainder(dividingBy:5.7)
        guard !birds.isEmpty, phase < 0.8 else { return (nil,0,0) }
        return (birds[Int(t/5.7)%birds.count],0,pow(sin(phase * .pi/0.8),4))
    }
}

struct Yard: View {
    let c: SkinContext
    @State private var entered = Date.distantPast
    var side: Bool { c.edge != .bottom }
    var controls: [CGRect] { [c.addButton,c.settingsButton,c.pinButton].compactMap{$0} }
    var active: CGRect? {
        if let i = c.pressedIndex ?? c.hoveredIndex, c.tiles.indices.contains(i) { return c.tiles[i] }
        switch c.pressedControl ?? c.hoveredControl {
        case .add: return c.addButton
        case .settings: return c.settingsButton
        case .pin: return c.pinButton
        default: return nil
        }
    }
    var body: some View {
        let blocked = controls + [c.separator].compactMap{$0}
        let spots = Coop.arrange(c.tiles,size:c.size,side:side,blocked:blocked)
        let target = active.flatMap { Coop.nearest(spots,to:CGPoint(x:$0.midX,y:$0.midY)) }
        let birds = spots.indices.filter { spots[$0].kind != .dish }
        ZStack {
            Canvas { g,s in
                landscape(&g,s,blocked)
                for r in c.tiles + controls {
                    let selected = r == active
                    let radius = min(9,min(r.width,r.height)*0.24)
                    let p = Path(roundedRect:r,cornerRadius:radius)
                    g.fill(p,with:.color(paint(selected ? 0xffed86 : 0xffefbf).opacity(selected ? 0.88 : 0.78)))
                    g.stroke(p,with:.color(paint(selected ? 0x08646a : 0xfff7cf)),lineWidth:selected ? 3 : 1)
                    if selected {
                        g.stroke(Path(roundedRect:r.insetBy(dx:2,dy:2),cornerRadius:max(1,radius-2)),with:.color(.white),lineWidth:1)
                    }
                }
                for spot in spots {
                    let p = spot.center
                    g.oval(p.x,p.y+spot.size*0.39,spot.size,2.6,0xb76b30)
                    if spot.kind == .dish {
                        var bowl = g
                        bowl.translateBy(x:p.x,y:p.y+spot.size*0.13)
                        bowl.scaleBy(x:spot.size/20,y:spot.size/20)
                        bowl.oval(0,1,19,10,0x254454)
                        bowl.oval(0,1,16,8,0x1598a8)
                        bowl.oval(0,-1,20,7,0x254454)
                        bowl.oval(0,-1,17,5,0xc7ffff)
                        bowl.oval(1,-1,12,3,0x46c9dc)
                    }
                }
            }
            DMAnimation(c,fps:10) { t in
                Canvas { g,_ in
                    let age = Date().timeIntervalSince(entered)
                    let pose = Coop.pose(t,age:age,birds:birds,nearest:target)
                    for i in birds {
                        let moving = pose.actor == i
                        bird(g,spots[i],moving ? pose.lift : 0,moving ? pose.dip : 0)
                    }
                    if let i = target {
                        plume(g,spots[i],age,blocked)
                    }
                }
            }
        }.onChange(of:active) { _,r in if r != nil { entered = Date() } }
    }

    func landscape(_ g: inout GraphicsContext,_ s:CGSize,_ blocked:[CGRect]) {
        let w = s.width, h = s.height
        g.board(CGRect(origin:.zero,size:s),0xffce69)
        let pitch = side ? w/4 : h*0.37
        let step = side ? w*1.45 : h
        for row in 0...Int(h/step) {
            let y = CGFloat(row)*step
            if y >= h { break }
            let depth = step*(side ? 0.45 : 0.56)
            g.board(CGRect(x:0,y:y,width:w,height:depth),0x812c25)
            for i in 0...Int(w/pitch) {
                let x = CGFloat(i)*pitch
                let tone = [0xcf4131,0xe75337,0xbf362a][(i+row)%3]
                g.board(CGRect(x:x+0.7,y:y,width:pitch-1.4,height:depth-1),tone,1.8)
                g.line(x+2,y+2,x+2,y+depth-3,0xff8960,1)
                g.line(x+pitch*0.7,y+4,x+pitch*0.63,y+depth*0.58,0xb93929,1.2)
            }
            g.board(CGRect(x:0,y:y+depth-8,width:w,height:8),0x942b22)
            g.board(CGRect(x:0,y:y+depth-8,width:w,height:6),0xe45938)
            g.line(0,y+depth-8,w,y+depth-8,0xffa164,1.3)
            for i in 0...Int(w/(2*pitch)) {
                g.oval((CGFloat(i)*2+0.5)*pitch,y+depth-5,2.6,2.6,0x813124)
            }
            for i in 0..<Int(w/2) {
                let x = CGFloat((i*41+row*7)%max(1,Int(w)))
                let a = y+depth+CGFloat((i*17+row*3)%max(1,Int(step-depth)))
                g.line(x,a,x+CGFloat(4+i%9),a+CGFloat(i%7-3),[0xef9e38,0xffed94,0xf5b247][i%3],1.6)
            }
            for i in 0..<Int(w/41) {
                let x = CGFloat(i)*41+9
                let a = y+step-3
                if !blocked.contains(where: { $0.intersects(CGRect(x:x-4,y:a-3,width:14,height:6)) }) {
                    g.line(x,a,x+2,a-1,0x995323,2.3)
                    g.line(x+6,a-1,x+7,a,0xc27022,2)
                }
            }
        }
    }

    func bird(_ context: GraphicsContext,_ spot:Spot,_ lift:Double,_ dip:Double) {
        var g = context
        let chick = spot.kind == .chick
        let ink = 0x60271c
        let coat = chick ? 0xffdf38 : (spot.mirror ? 0xffab50 : 0xfffdf1)
        g.translateBy(x:spot.center.x,y:spot.center.y-lift*spot.size*0.25)
        let scale = spot.size/20
        g.scaleBy(x:spot.mirror ? -scale : scale,y:scale)
        for x:CGFloat in [-3,2] { g.line(x,5,x+0.5,8,ink,1.8) }
        g.line(-5,2,-9,-2,ink,4)
        g.line(-5,2,-9,-2,coat,1.7)
        g.oval(-1,1,17,13.5,ink)
        g.oval(-1,1,14.7,11.3,coat)
        g.oval(-3,1,7.5,6,chick ? 0xffaa13 : (spot.mirror ? 0xba4e24 : 0xe6bc92))
        g.line(-5,0,-3,1,coat,1.3)
        g.translateBy(x:4+dip*1.6,y:-3.5+dip*6.7)
        g.rotate(by:.degrees(60*dip))
        if !chick {
            g.oval(-2,-4,4.2,5,0xa5241b)
            g.oval(1,-4.6,4.4,5,0xea2f22)
            g.oval(3,3,3.6,5,0xd32a1d)
        }
        g.oval(0,0,10,10,ink)
        g.oval(0,0.6,8,9,coat)
        g.oval(-2,2,5,5,coat)
        g.line(4,1,6,1.5,ink,2.9)
        g.line(4,1,6,1.5,0xff8b11,1.8)
        g.oval(1,0,2.6,2.9,0x2f1715)
    }

    func plume(_ context: GraphicsContext,_ spot:Spot,_ age:Double,_ blocked:[CGRect]) {
        var g = context
        let u = max(0,min(1,(age-0.12)/1.45))
        let d = min(16,spot.size*0.8)
        let sway = sin(7*u)
        let x: CGFloat
        let y: CGFloat
        if side {
            x = c.size.width - d*0.75 + 1.5*sway
            y = spot.center.y - (1-u)*spot.size
        } else {
            x = spot.center.x + 2.5*sway
            let landing = spot.center.y - spot.size*0.91
            y = d*0.62+(landing-d*0.62)*u
        }
        let box = CGRect(x:x-d*0.6,y:y-d*0.6,width:1.2*d,height:1.2*d)
        guard CGRect(origin:.zero,size:c.size).contains(box), !blocked.contains(where: {box.intersects($0)}) else {return}
        g.translateBy(x:x,y:y)
        g.scaleBy(x:d/16,y:d/16)
        g.rotate(by:.degrees(35+22*sin(7*u)))
        g.oval(0,-1,9,14,0x07565b)
        g.oval(0,-1,6.4,11.5,0xfffdf3)
        g.line(0,8,0,-4,0x07646a,1.4)
        g.line(0,2,3,-1,0x07646a,1)
        g.line(0,0,-3,-3,0x07646a,1)
    }
}
