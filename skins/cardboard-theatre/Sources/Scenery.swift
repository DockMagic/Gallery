import SwiftUI
import DockMagicKit

func pt(_ x: CGFloat,_ y: CGFloat) -> CGPoint { CGPoint(x:x,y:y) }
func oval(_ x: CGFloat,_ y: CGFloat,_ rx: CGFloat,_ ry: CGFloat) -> Path {
    Path(ellipseIn:CGRect(x:x-rx,y:y-ry,width:rx*2,height:ry*2))
}
func shape(_ points: [CGPoint]) -> Path {
    Path { p in p.addLines(points); p.closeSubpath() }
}
extension GraphicsContext {
    mutating func paint(_ p: Path, _ color: Color) { fill(p,with:.color(color)) }
    mutating func line(_ a: CGPoint,_ b: CGPoint,_ color: Color,_ lineWidth: CGFloat = 1) {
        var p = Path()
        p.addLines([a,b])
        stroke(p,with:.color(color),lineWidth:lineWidth)
    }
    mutating func wash(_ p: Path, _ colors: [Color], _ start: CGPoint, _ end: CGPoint) {
        fill(p,with:.linearGradient(Gradient(colors:colors),startPoint:start,endPoint:end))
    }
    mutating func glow(_ center: CGPoint, _ color: Color, _ radius: CGFloat) {
        fill(oval(center.x,center.y,radius,radius),with:.radialGradient(Gradient(colors:[color,color.opacity(0)]),
             center:center,startRadius:0,endRadius:radius))
    }
}

extension Stage {
    func sky(_ g: inout GraphicsContext, _ l: Daylight) {
        let top = l.ink(0x151544,0x297bc6,0x584994)
        let middle = l.ink(0x48418b,0x66c9ef,0xdb7895)
        let low = l.ink(0x9c79bd,0xffedbd,0xffc272)
        g.wash(Path(CGRect(origin:.zero,size:c.size)), [top,middle,low], .zero, pt(0,h*(side ? 0.81 : 1)))
        let keep = tower
        let skyBody = celestial
        let r = skyBody.width/2
        let body = pt(skyBody.midX,skyBody.midY)
        if l.day < 0.98 {
            var stars = g
            stars.opacity = 1-l.day
            let n = Int((side ? scene.height : scene.width)/19)
            for i in 0..<n {
                let pos = (CGFloat(i)+0.5)/CGFloat(n)
                let offset = (0.5 + 0.37*sin(Double(i)*37.31+0.3))
                let p = side ? pt(w*offset,scene.minY+scene.height*pos) : pt(scene.width*pos,h*(0.10+offset*0.54))
                if hypot(p.x-body.x,p.y-body.y) < 1.5*r || keep.contains(p) { continue }
                let radius = CGFloat(i%3 == 0 ? 4.4 : 2.9)
                stars.paint(shape((0..<8).map { j in
                    let a = Double(j)*Double.pi/4
                    let d = radius*(j%2 == 0 ? 1.0 : 0.32)
                    return pt(p.x+cos(a)*d*0.79,p.y+sin(a)*d)
                }), Color(0xffedbb))
            }
        }
        if r >= 3 {
            let gold = l.ink(0xffefb8,0xffd650,0xffbb65)
            g.glow(body,gold.opacity(0.52),r*2.1)
            var disc = oval(body.x,body.y,r,r)
            if l.day < 1 {
                let d = r*(0.5+1.6*l.day)
                disc = disc.subtracting(oval(body.x+d,body.y-r*0.37,r*0.90,r*0.90))
            }
            g.wash(disc,[Color(0xfffbd7),gold],pt(body.x,body.y-r),pt(body.x,body.y+r))
        }
    }

    static func drift(_ t: Double, _ index: Int) -> CGFloat {
        sin(t*(0.105+0.012*Double(index%4)) + Double(index)*4.8)
    }
    func clouds(_ g: inout GraphicsContext,_ l: Daylight,_ time: Double) {
        let u = unit
        let keep = tower
        let moon = celestial
        let skyHeight = max(0,keep.minY-scene.minY)
        let count = side ? max(1,Int(skyHeight/(u*1.16))) : max(1,Int(scene.width/(u*2.92)))
        let cloud = Path { p in
            p.move(to:pt(-43,12))
            p.addCurve(to:pt(-28,-7),control1:pt(-56,8),control2:pt(-50,-10))
            p.addCurve(to:pt(11,-12),control1:pt(-22,-32),control2:pt(5,-30))
            p.addCurve(to:pt(33,-3),control1:pt(21,-20),control2:pt(33,-15))
            p.addCurve(to:pt(41,12),control1:pt(53,-5),control2:pt(53,12))
            p.closeSubpath()
        }
        for i in 0..<count {
            let wave = Self.drift(time,i)
            let scale = side ? u*0.43 : min(u*(i%2 == 0 ? 0.78 : 0.67),scene.width*0.27)
            let x, y, start: CGFloat
            if side {
                let level = scene.minY+skyHeight*(CGFloat(i)+0.86)/CGFloat(count)
                let nearMoon = level < moon.maxY + u*0.68
                let left = nearMoon ? moon.midX > w/2 : i%2 == 0
                x = w*((left ? 0.29 : 0.71)+0.068*wave)
                y = max(level,scene.minY+scale*0.38)
                start = max(scene.minY, y-u*0.61)
            } else {
                let span = scene.width/CGFloat(count)
                let base = count == 1 ? scene.width*0.845 : span*(CGFloat(i)+(i == 1 ? 0.34 : 0.52))
                let amplitude = min(u*0.44,span*(count == 1 ? 0.040 : 0.15))
                if count > 1 && abs(base-keep.midX) < amplitude+scale*0.45+keep.width*0.24 { continue }
                x = base+amplitude*wave
                y = h*(i%2 == 0 ? 0.412 : 0.35)
                start = 0
            }
            let paper = l.ink(0xc2bce5,0xfffbea,0xffd9c3)
            g.line(pt(x,start),pt(x,y),paper.opacity(0.92),1.2)
            var layer = g
            layer.translateBy(x:x,y:y)
            layer.scaleBy(x:scale/100,y:scale/100)
            layer.paint(cloud.offsetBy(dx:1,dy:6),Color(0x162244).opacity(0.55))
            layer.wash(cloud,[paper,paper.opacity(0.74)],pt(0,-20),pt(0,12))
        }
    }

    func landscape(_ g: inout GraphicsContext,_ l: Daylight) {
        let tower = self.tower
        let back = l.ink(0x8876bd,0x549bcc,0x936692)
        let mid = l.ink(0x288bb5,0x43c5aa,0x507592)
        let front = l.ink(0x176482,0x158575)
        let rim = l.ink(0xa1c5eb,0xd1f4bc)
        func bank(_ p: Path,_ color: Color) {
            g.stroke(p,with:.color(Color(0x171935).opacity(0.52)),lineWidth:4)
            g.stroke(p,with:.color(rim.opacity(0.77)),lineWidth:1.8)
            g.paint(p,color)
        }
        if side {
            // Each bank is cut from a different sheet, stepping down toward the keep.
            func valley(_ y: CGFloat,_ left: Bool,_ depth: CGFloat) -> Path {
                let x: CGFloat = left ? 0 : w
                var p = Path()
                p.move(to:pt(x,y))
                p.addCurve(to:pt(w-x,y+depth),control1:pt(w-x,y+depth*0.30),control2:pt(x,y+depth*0.82))
                p.addLine(to:pt(w-x,h+4))
                p.addLine(to:pt(x,h+4))
                return p
            }
            let y = tower.maxY
            let span = y-scene.minY
            bank(valley(y-span*0.37,true,span*0.22),back)
            bank(valley(y-span*0.29,false,span*0.24),mid)
            bank(valley(y-span*0.18,true,span*0.23),front)
            bank(valley(y-span*0.11,false,span*0.27),l.ink(0x325685,0x469fa4))
        } else {
            func hill(_ base: CGFloat,_ wave: CGFloat,_ phase: CGFloat) -> Path {
                var p = Path()
                p.move(to:pt(-3,h+3))
                let n = max(4,Int(ceil(w/5)))
                for i in 0...n {
                    let x = (w+6)*CGFloat(i)/CGFloat(n)-3
                    let a = (x-tower.midX)/unit
                    let y = base-wave*(cos(a*1.96+phase)+0.47*sin(a*3.2+phase))
                    p.addLine(to:pt(x,h*y))
                }
                p.addLine(to:pt(w+3,h+3))
                return p
            }
            bank(hill(0.59,0.15,2),back)
            bank(hill(0.71,0.145,-0.7),mid)
            bank(hill(0.83,0.13,1.3),front)
        }
        castle(&g)
        let base = tower.maxY-tower.height*0.105
        var rise = Path()
        rise.move(to:pt(-3,h+3))
        rise.addLine(to:pt(-3,side ? base+unit*0.3 : h*0.95))
        rise.addCurve(to:pt(tower.midX,base),control1:pt(tower.midX-unit*(side ? 0.52 : 1.5),side ? base+unit*0.2 : h*0.99),control2:pt(tower.midX-unit*(side ? 0.22 : 0.7),base))
        rise.addCurve(to:pt(w+3,side ? base+unit*0.48 : h*0.96),control1:pt(tower.midX+unit*(side ? 0.35 : 0.68),base),control2:pt(tower.midX+unit*(side ? 0.41 : 1),side ? base+unit*0.18 : h))
        rise.addLine(to:pt(w+3,h+3))
        bank(rise,l.ink(0x0b355d,0x095666))
        if side {
            var trail = Path()
            trail.move(to:pt(tower.midX-2,base+1))
            trail.addCurve(to:pt(w*0.17,h),control1:pt(w*1.27,base+unit*0.4),control2:pt(-w*0.32,h-unit*0.9))
            trail.addLine(to:pt(w*0.68,h))
            trail.addCurve(to:pt(tower.midX+2,base+1),control1:pt(-w*0.16,h-unit*0.78),control2:pt(w*1.41,base+unit*0.42))
            g.paint(trail,mid.opacity(0.82))
            // Two folds of evergreen woodland on the near slope.
            if scene.maxY-base > unit*1.18 {
                for (x,y,d) in [(0.18,0.42,0.51),(0.86,0.61,0.40),(0.69,0.68,0.31)] {
                    var tree = g
                    tree.translateBy(x:w*x,y:base+(scene.maxY-base)*y)
                    tree.scaleBy(x:unit*d,y:unit*d)
                    let pine = shape([pt(0,-1),pt(0.21,-0.46),pt(0.11,-0.46),pt(0.29,-0.1),
                                      pt(0.06,-0.1),pt(0.06,0),pt(-0.06,0),pt(-0.06,-0.10),
                                      pt(-0.29,-0.10),pt(-0.11,-0.46),pt(-0.21,-0.46)])
                    tree.paint(pine,l.ink(0x357f94,0x4eb99b))
                }
            }
        }
    }
    func castle(_ context: inout GraphicsContext) {
        var g = context
        g.translateBy(x:tower.minX,y:tower.minY)
        g.scaleBy(x:tower.width/80,y:tower.height/100)
        let paper = Color(0xffdea2), shade = Color(0xcc876c), dark = Color(0x281c49)
        let red = Color(0xff4758)
        g.line(pt(40,2),pt(40,28),paper,2.6)
        g.paint(shape([pt(41,2),pt(67,4),pt(59,10),pt(67,16),pt(41,14)]),red)
        func turret(_ x: CGFloat,_ top: CGFloat,_ half: CGFloat,_ roof: CGFloat) {
            let y = top+roof
            let wall = Path(CGRect(x:x-half,y:y,width:half*2,height:100-y))
            g.paint(wall.offsetBy(dx:3,dy:2),dark)
            g.paint(wall,paper)
            g.paint(Path(CGRect(x:x+half*0.30,y:y,width:half*0.70,height:100-y)),shade)
            g.paint(shape([pt(x-half,y),pt(x+half,y),pt(x+half,y+7),pt(x-half,y+3)]),Color(0xad5853))
            let roofShape = shape([pt(x,top),pt(x+half+5,y),pt(x-half-5,y)])
            g.stroke(roofShape,with:.color(dark),lineWidth:2.5)
            g.paint(roofShape,red)
            g.paint(shape([pt(x,top),pt(x+half+5,y),pt(x+2,y)]),Color(0x9e204f))
            g.line(pt(x-half-5,y),pt(x+half+5,y),Color(0xffbb6b),2.8)
            g.paint(Path(roundedRect:CGRect(x:x-4,y:y+9,width:8,height:13),cornerRadius:4),dark)
        }
        turret(14,42,10,20)
        turret(66,36,10,22)
        turret(40,17,15,26)
        g.paint(Path(roundedRect:CGRect(x:33,y:71,width:14,height:25),cornerRadius:7),dark)
    }
}
