import SwiftUI

extension Color {
    init(ink n: Int) {
        self.init(red: Double(n >> 16 & 255)/255, green: Double(n >> 8 & 255)/255, blue: Double(n & 255)/255)
    }
    static let pine = Color(ink: 0x173e34)
    static let mulberry = Color(ink: 0x55223d)
    static let paper = Color(ink: 0xffefca)
    static let brass = Color(ink: 0xb17a32)
}

// All artwork uses local coordinates. Each transform copies the graphics state.
struct Ink {
    var c: GraphicsContext
    let fine: Bool
    func at(_ x: Double, _ y: Double, _ scale: Double = 1, _ angle: Double = 0, mirror: Bool = false) -> Ink {
        var p = self
        p.c.translateBy(x: x,y: y)
        p.c.rotate(by: .degrees(angle))
        p.c.scaleBy(x: mirror ? -scale : scale,y: scale)
        return p
    }
    func line(_ path: Path, _ color: Color, _ w: Double = 1) {
        c.stroke(path, with: .color(color), style: StrokeStyle(lineWidth: w,lineCap: .round,lineJoin: .round))
    }
    func paint(_ path: Path, _ color: Color, _ outline: Color? = nil, _ width: Double = 1) {
        c.fill(path,with: .color(color))
        if let outline { line(path,outline,width) }
    }
    func oval(_ x: Double,_ y: Double,_ rx: Double,_ ry: Double,_ color: Color,_ stroke: Color? = nil,_ w: Double = 1) {
        paint(Path(ellipseIn: CGRect(x:x-rx,y:y-ry,width:rx*2,height:ry*2)),color,stroke,w)
    }
    func box(_ x: Double,_ y: Double,_ w: Double,_ h: Double,_ r: Double) -> Path {
        Path(roundedRect: CGRect(x:x,y:y,width:w,height:h),cornerRadius:r)
    }
    func path(_ pts: [Double]) -> Path {
        var p = Path()
        for i in stride(from: 0, to: pts.count-1, by: 2) {
            let v = CGPoint(x:pts[i],y:pts[i+1])
            if i == 0 { p.move(to:v) } else { p.addLine(to:v) }
        }
        return p
    }
    func stroke(_ pts: [Double],_ color: Color,_ w: Double = 1) { line(path(pts),color,w) }
    func curve(_ x: Double,_ y: Double,_ a: Double,_ b: Double,_ u: Double,_ v: Double,_ xx: Double,_ yy: Double) -> Path {
        Path { p in
            p.move(to:CGPoint(x:x,y:y))
            p.addCurve(to:CGPoint(x:xx,y:yy),control1:CGPoint(x:a,y:b),control2:CGPoint(x:u,y:v))
        }
    }
    func label(_ s: String,_ x: Double,_ y: Double,_ size: Double,_ color: Color) {
        c.draw(Text(s).font(.custom("Georgia-Bold",size:size)).foregroundColor(color), at:CGPoint(x:x,y:y))
    }

    // A blackberry is built up drupelet by drupelet, with a calyx and reflected light.
    func berry(_ x: Double,_ y: Double,_ size: Double,_ angle: Double = 0,_ red: Bool = false) {
        let p = at(x,y,size/20,angle)
        let dark = Color(ink:red ? 0x792838 : 0x201931)
        let mid = Color(ink:red ? 0xc34e43 : 0x493558)
        let high = Color(ink:red ? 0xff9570 : 0xa591b5)
        p.oval(0,0,8.6,10,dark)
        if size < 8 && !fine {
            p.oval(-3,-3,3.6,3.6,high)
            p.oval(3,1,3,3,mid)
            return
        }
        for (row,n) in [2,3,3,2].enumerated() {
            for j in 0..<n {
                let u = (Double(j)-Double(n-1)*0.5)*5.9 + (row == 2 ? 0.7 : 0)
                let v = Double(row)*5.1-7.6+sin(u)*0.65
                p.oval(u,v,3.8,3.8,dark)
                p.oval(u-0.5,v-0.6,2.85,2.8,mid.opacity(j == n-1 ? 0.65 : 1))
                p.oval(u-1.25,v-1.65,1.45,0.96,high.opacity(row < 2 ? 1 : 0.52))
            }
        }
        p.paint(p.path([-9,-7,-4,-11,-6,-14,0,-11,5,-14,4,-11,8,-8,2,-9,-1,-6,-3,-9]),Color(ink:0x6c813d),.pine,0.8)
    }
    func leaf(_ x: Double,_ y: Double,_ s: Double,_ angle: Double,_ light: Bool) {
        let p = at(x,y,s,angle)
        let shape = p.path([0,0,3,-8,6,-8,5,-11,12,-12,11,-14,18,-13,18,-15,25,-12,26,-14,31,-10,31,-12,38,-6,46,-3,37,2,37,4,32,5,34,7,26,8,27,10,20,10,20,12,12,10,12,12,5,8,6,7,0,0])
        p.paint(shape,Color(ink:light ? 0x799646 : 0x326548),.pine,1.3)
        p.paint(p.path([0,0,15,-2,44,-3,30,5,15,9,7,6]),Color.pine.opacity(0.4))
        p.stroke([0,0,17,-2,41,-3],Color(ink:0xe3ce76),1.1)
        for i in 0..<4 {
            let xx = Double(i)*6
            p.stroke([6+xx,-1-xx*0.08,13+xx,-10+xx*0.18],.paper.opacity(0.62),0.85)
            p.stroke([6+xx,-1-xx*0.08,15+xx,7-xx*0.16],.paper.opacity(0.48),0.8)
        }
    }
    func flower(_ x:Double,_ y:Double,_ s: Double) {
        for j in 0..<5 {
            at(x,y,s,Double(j)*72).oval(0,-5,4.3,5.2,Color(ink:0xfff5dd),Color(ink:0x79543b),0.8)
        }
        oval(x,y,3.5*s,3.5*s,Color(ink:0xedac38),.mulberry,0.7*s)
    }
    func sprig() {
        line(curve(-6,85,20,45,7,12,93,6),.pine,4)
        line(curve(-6,85,20,45,7,12,93,6),.brass,1.3)
        leaf(18,40,1.1,-109,false)
        leaf(24,31,1.18,16,true)
        leaf(42,17,0.95,-46,false)
        leaf(69,9,1.1,17,true)
        leaf(13,53,0.95,63,false)
        stroke([37,23,43,48,33,62],.pine,2)
        stroke([71,11,68,26],.pine,2)
        berry(70,33,22,-10,true)
        berry(34,64,28,18)
        berry(52,55,25,-23)
        flower(16,44,1)
        flower(56,15,0.74)
    }
    func cloud(_ x:Double,_ y:Double,_ scale:Double) {
        let p = at(x,y,scale)
        let slate = Color(ink:0x344257)
        for (u,v,r) in [(-25.0,4.0,13.0),(-9,-4,20),(11,-2,16),(26,6,11)] {
            p.oval(u,v,r,r,slate)
            p.oval(u-1,v-3,r-1,r-2,Color(ink:0x657489))
            p.oval(u-2,v-5,r-3,r-5,Color(ink:0x8796a3))
        }
        p.paint(p.box(-34,1,68,16,8),slate)
        p.paint(p.box(-31,-2,62,14,7),Color(ink:0x657489))
        p.line(p.curve(-24,-7,-15,-27,4,-23,9,-10),.paper.opacity(0.7),1.6)
        p.stroke([-18,6,12,6],slate.opacity(0.5),1.2)
    }
    func flecks(_ w:Double,_ h:Double,_ count:Int) {
        var z: UInt64 = 839
        func next() -> Double {
            z = z &* 1664525 &+ 1013904223
            return Double(z % 65536)/65536
        }
        var marks = Path()
        for _ in 0..<count {
            let x = next()*w, y = next()*h
            marks.move(to: CGPoint(x:x,y:y))
            marks.addLine(to: CGPoint(x:x+next()*1.3,y:y+0.32))
        }
        line(marks,Color(ink:0x6a350c).opacity(0.14),0.65)
    }
    func fields() {
        c.fill(Path(CGRect(x:0,y:0,width:400,height:210)),with:.linearGradient(Gradient(colors:[Color(ink:0x83b7b1),Color(ink:0xffe7ad)]),startPoint:.zero,endPoint:CGPoint(x:0,y:135)))
        let sun = at(148,52)
        for j in 0..<40 {
            let d = sun.at(0,0,1,Double(j)*9)
            d.stroke([0,23,0,j%2 == 0 ? 47 : 36],.paper.opacity(0.54),1)
        }
        sun.oval(0,0,20,20,Color(ink:0xfacf76),.paper,2)
        for i in 0..<19 {
            let xx = Double((i*47)%400)
            let yy = Double(12+(i*13)%80)
            stroke([xx,yy,xx+Double(14+i),yy],.paper.opacity(0.45),1)
        }
        for i in 0..<4 {
            var hill = Path()
            hill.move(to:CGPoint(x:0,y:210))
            for j in 0...80 {
                let x = Double(j*5)
                let y = 105+Double(i*21)+sin(x/56+Double(i)*2)*16
                hill.addLine(to:CGPoint(x:x,y:y))
                if i == 1 && j%4 == 0 {
                    let r = 4+cos(x)*2
                    oval(x,y-6,r,r*2.7,Color(ink:0x426852))
                    stroke([x,y-13,x,y+1],.pine,1)
                }
            }
            hill.addLine(to:CGPoint(x:400,y:210))
            paint(hill,Color(ink:[0x799683,0xb3b66c,0x81994f,0x416b44][i]),.pine.opacity(0.8),1.25)
        }
        for j in 0..<24 {
            let x = Double(j)*18
            stroke([202+(x-200)*0.18,138,x,178],.paper.opacity(0.48),1.25)
        }
        for j in 0..<36 {
            let x = Double(j)*12
            let y = 201+cos(x)*7
            stroke([x,y,x+4,y-7,x+5,y-3,x+9,y-9],.paper.opacity(0.55),1)
        }
        for flip in [false,true] {
            let p = at(flip ? 400 : 0,0,1,0,mirror:flip)
            for j in 0..<6 {
                let y = 87+Double(j*23)
                p.leaf(-7,y,1.25,j%2 == 0 ? 24 : -31,j%3 == 1)
                p.leaf(8,y+5,0.88,78,false)
                if j%2 == 0 { p.berry(19,y+13,24,12,j==2) }
                else { p.flower(30,y+4,0.85) }
            }
        }
    }
}
