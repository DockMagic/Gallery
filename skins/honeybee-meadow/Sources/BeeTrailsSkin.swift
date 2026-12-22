import DockMagicKit
import SwiftUI

func ink(_ n:Int, _ a:Double = 1) -> Color {
    Color(red: Double(n >> 16)/255, green: Double((n >> 8)&255)/255, blue: Double(n&255)/255, opacity:a)
}

struct BeeTrailsSkin: DockSkin {
    let id = "bee-trails"
    let name = "Bee Trails"
    var colors: SkinColors {
        SkinColors(hover:ink(0xffad12,0.16), pressed:ink(0xed9100,0.3),
                   text:ink(0x36200f), secondaryText:ink(0x553516), separator:ink(0x704715,0.65))
    }
    func background(_ c:SkinContext) -> some View { Meadow(c:c) }
}

extension GraphicsContext {
    mutating func oval(_ x:CGFloat,_ y:CGFloat,_ w:CGFloat,_ h:CGFloat,_ color:Color) {
        fill(Path(ellipseIn:CGRect(x:x-w/2,y:y-h/2,width:w,height:h)),with:.color(color))
    }
    mutating func plant(_ p:CGPoint,_ size:CGFloat,_ bloom:Bool) {
        var g = self
        g.translateBy(x:p.x,y:p.y)
        g.scaleBy(x:size/10,y:size/10)
        if bloom {
            g.oval(0,0.6,10,10,ink(0x52772e,0.55))
            for _ in 0..<7 {
                g.oval(0,-2.6,3.9,5,ink(0xfffef4))
                g.rotate(by:.degrees(360/7.0))
            }
            g.oval(0,0,4.4,4.4,ink(0xffdf79))
            g.oval(0,-0.5,2.6,2.6,.white)
        } else {
            for _ in 0..<3 {
                g.oval(-1,-2.5,3.6,5.2,ink(0x468640,0.83))
                g.oval(1,-2.5,3.6,5.2,ink(0x72a63a))
                g.oval(0,-2,0.7,3,ink(0xcde873))
                g.rotate(by:.degrees(120))
            }
        }
    }
    mutating func hive(_ p:CGPoint,_ size:CGFloat) {
        var g = self
        g.translateBy(x:p.x,y:p.y)
        g.scaleBy(x:size/20,y:size/20)
        let wood = ink(0x733914)
        func board(_ x:CGFloat,_ y:CGFloat,_ w:CGFloat,_ h:CGFloat,_ color:Color) {
            g.fill(Path(roundedRect:CGRect(x:x,y:y,width:w,height:h),cornerRadius:0.8),with:.color(color))
        }
        board(-8,-3,16,11,wood)
        for i in 0..<3 {
            board(-7,CGFloat(i)*3.4-3,14,2.9,ink(i == 1 ? 0xf5a335 : 0xffc856))
        }
        board(-9,7,18,2,wood)
        board(-2,2,4,5,ink(0x452218))
        g.oval(0,2,4,4,ink(0x452218))
        var roof = Path()
        roof.move(to:.init(x:-10,y:-3))
        roof.addLine(to:.init(x:0,y:-10))
        roof.addLine(to:.init(x:10,y:-3))
        roof.closeSubpath()
        g.fill(roof,with:.color(ink(0xc26425)))
        g.stroke(roof,with:.color(wood),style:StrokeStyle(lineWidth:1.4,lineJoin:.round))
        g.oval(0,-5.5,2.5,2.5,ink(0xffdf89))
    }
    mutating func bee(_ p:CGPoint,_ phase:Double,_ flip:Bool) {
        var g = self
        g.translateBy(x:p.x,y:p.y)
        g.scaleBy(x:flip ? -1:1,y:1)
        g.rotate(by:.radians(0.13*sin(phase*3)))
        let brown = ink(0x402213)
        let lift = sin(phase*18)
        for sign in [-1.0,1.0] {
            var wing = g
            wing.rotate(by:.degrees(sign*(35+lift*16)))
            wing.oval(0,-4,5.8,7,ink(0x65867c))
            wing.oval(0,-4,4.4,5.8,ink(0xf5ffff))
        }
        g.oval(-1,1.6,12.6,9.6,brown)
        g.oval(-1,1.4,10.6,7.7,ink(0xffba12))
        g.oval(-3,1.4,2.2,8,brown)
        g.oval(1,1.4,2.2,8,brown)
        g.oval(4.7,1,5.7,6.7,brown)
        g.oval(5.4,0,1.5,1.5,.white)
    }
}

struct Route {
    let side:Bool
    let lane:Double
    let low:Double
    let high:Double
    func point(_ along:Double,_ across:Double) -> CGPoint {
        side ? CGPoint(x:across,y:along) : CGPoint(x:along,y:across)
    }
    func flight(_ t:Double,_ index:Int,_ count:Int,_ target:CGRect?) -> CGPoint {
        if index == 0, let r = target {
            let angle = t*2.1
            let radius = min(18,r.width*0.28)
            return CGPoint(x:r.midX+radius*cos(angle),y:max(9,r.minY+4.5)+1.65*sin(angle))
        }
        let phase = t*(0.34+Double(index)*0.045)+Double(index)*2.4
        let span = (high-low)/Double(count)
        let along = low+span*(Double(index)+0.5+0.46*sin(phase))
        return point(along,lane+1.25*sin(t*2.7+Double(index)))
    }
}

struct Trip {
    var start:CGPoint
    var began:Double
    func position(_ end:CGPoint,_ time:Double,_ route:Route) -> CGPoint {
        let u = min(1,max(0,(time-began)/0.65))
        let k = u*u*(3-2*u)
        if route.side {
            // Travel along the margin, turning into the top of the destination.
            let a = min(1,u*5)
            let b = max(0,(u-0.8)*5)
            let v = min(1,max(0,(u-0.2)/0.6))
            let x = route.lane+(start.x-route.lane)*(1-a)+(end.x-route.lane)*b
            return CGPoint(x:x,y:start.y+(end.y-start.y)*v)
        }
        return CGPoint(x:start.x+(end.x-start.x)*k,y:start.y+(end.y-start.y)*k)
    }
}

struct Meadow:View {
    let c:SkinContext
    @State private var trip:Trip?
    @Environment(\.accessibilityReduceMotion) var still
    var side:Bool { c.edge != .bottom }
    var target:CGRect? {
        guard let i = c.pressedIndex ?? c.hoveredIndex, c.tiles.indices.contains(i) else { return nil }
        return c.tiles[i]
    }
    var route:Route {
        let low = side ? (c.tiles.first?.minY ?? 20)+8 : 14
        let end = side ? c.tiles.last?.maxY ?? c.size.height-36 : c.tiles.last?.maxX ?? c.size.width-60
        return Route(side:side,lane:c.edge == .right ? c.size.width-9 : 9,low:low,high:max(low,end-9))
    }
    func field(_ g:inout GraphicsContext,_ size:CGSize) {
        let extent = side ? size.height : size.width
        let depth = side ? size.width : size.height
        let path = route
        let rect = CGRect(origin:.zero,size:size)
        g.fill(Path(rect),with:.linearGradient(Gradient(colors:[ink(0xfff6a7),ink(0xd9ed86),ink(0x98c956)]),startPoint:.zero,endPoint:path.point(0,depth)))
        for i in 0...Int(extent/19)+1 {
            let x = Double(i)*19
            let y = depth+6+6*sin(x*0.076)
            let p = path.point(x,y)
            g.oval(p.x,p.y,side ? 38:62,side ? 62:38,ink(0x78b441,0.34))
            let q = path.point(x,depth*0.16+6*cos(x))
            g.oval(q.x,q.y,22,22,ink(0xfffcca,0.32))
        }
        for i in 0...Int(extent/34) {
            let x = Double(i)*34+13
            let p = path.point(x,depth-13-5*sin(x))
            var leaves = g
            leaves.opacity = 0.32
            leaves.plant(p,19+4*cos(x),false)
            leaves.plant(path.point(x+13,depth-21+5*cos(x)),12,false)
        }
        for (i,r) in c.tiles.enumerated() {
            let active = target == r
            let frame = r.insetBy(dx:-1,dy:-1)
            let plate = Path(roundedRect:frame,cornerRadius:min(11,min(r.width,r.height)*0.24))
            g.fill(plate,with:.color(active ? ink(0xfff7be,0.83):ink(0xffffeb,0.68)))
            g.stroke(plate,with:.color(active ? ink(0xce6c00):ink(0xfffff3,0.8)),lineWidth:active ? 2.5:1)
            if i > 0 {
                let prev = c.tiles[i-1]
                let gap = side ? (prev.maxY+r.minY)/2 : (prev.maxX+r.minX)/2
                g.plant(path.point(gap,depth-9),16,false)
                g.plant(path.point(gap,depth-17),13,true)
                g.plant(path.point(gap,7),10,false)
            }
        }
        for r in [c.pinButton,c.addButton,c.settingsButton].compactMap({$0}) {
            g.fill(Path(roundedRect:r,cornerRadius:5),with:.color(ink(0xfffde0,0.7)))
        }
        if side, let pin = c.pinButton {
            let d = min(17,pin.minX-4,(c.tiles.first?.minY ?? 17)-1)
            if d >= 10 {
                g.hive(.init(x:pin.minX-d/2-2,y:d/2+1),d)
                g.plant(.init(x:pin.maxX+9,y:pin.midY+2),12,false)
            }
        }
        if let add = c.addButton, let gear = c.settingsButton, let sep = c.separator {
            if side {
                let y = (sep.maxY+min(add.minY,gear.minY))/2
                if y-sep.maxY >= 4 {
                    g.plant(.init(x:size.width*0.32,y:y),min(10,2*(y-sep.maxY)),true)
                    g.plant(.init(x:size.width*0.7,y:y),min(10,2*(y-sep.maxY)),false)
                }
            } else {
                let edge = min(add.minX,gear.minX)
                let d = min(21,edge-sep.maxX-2)
                if d >= 10 {
                    let x = (edge+sep.maxX)/2
                    g.hive(.init(x:x,y:size.height*0.52),d)
                    g.plant(.init(x:x,y:size.height*0.52+d/2+5),10,false)
                }
                let space = size.width-max(add.maxX,gear.maxX)
                if space >= 12 {
                    g.plant(.init(x:size.width-space/2,y:size.height/2),11,true)
                }
            }
        }
    }

    var body:some View {
        let path = route
        let count = path.high-path.low > 560 ? 3:2
        ZStack {
            Canvas { g,s in field(&g,s) }
            DMAnimation(c,fps:12) { t in
                Canvas { g,_ in
                    func position(_ time:Double,_ i:Int) -> CGPoint {
                        let end = path.flight(time,i,count,target)
                        guard i == 0, let trip, !still else { return end }
                        return trip.position(end,time,path)
                    }
                    let leader = position(t,0)
                    for i in (0..<count).reversed() {
                        let p = position(t,i)
                        if i > 0 {
                            g.opacity = min(1,max(0,(hypot(Double(p.x-leader.x),Double(p.y-leader.y))-15)/11))
                        } else { g.opacity = 1 }
                        var last = p
                        for j in 1...16 {
                            let q = position(t-Double(j)*0.115,i)
                            if hypot(q.x-last.x,q.y-last.y) > (last == p ? 9:3.3) {
                                g.oval(q.x,q.y,2,2,ink(0x804500,0.5-Double(j)*0.026))
                                last = q
                            }
                        }
                        g.bee(p,t+Double(i),side && (i != 0 || target == nil) ? c.edge == .right : position(t-0.1,i).x>p.x)
                    }
                }.onChange(of:target) { old,_ in
                    let previous = path.flight(t,0,count,old)
                    trip = Trip(start:trip?.position(previous,t,path) ?? previous,began:t)
                }
            }
        }
    }
}
