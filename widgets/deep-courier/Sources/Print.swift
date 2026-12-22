import SwiftUI

// The same small set of printing inks is used throughout the book.
extension Color {
    init(ink n:Int) {
        self.init(red:Double(n>>16)/255,green:Double((n>>8)&255)/255,blue:Double(n&255)/255)
    }
}
let night = Color(ink:0x051e29), navy = Color(ink:0x082f38), sea = Color(ink:0x11515a)
let teal = Color(ink:0x168080), mint = Color(ink:0x82dfc0), foam = Color(ink:0xd5f2d3)
let paper = Color(ink:0xffefc9), gold = Color(ink:0xffc459), rust = Color(ink:0xc45137)
let redInk = Color(ink:0xff765b), pink = Color(ink:0xffb78c)
let tau = Double.pi*2
func point(_ x:Double,_ y:Double) -> CGPoint { CGPoint(x:x,y:y) }
func polar(_ a:Double,_ r:Double) -> V { V(cos(a)*r,sin(a)*r) }

struct Press {
    var g: GraphicsContext
    func at(_ v:V,_ scale:Double = 1,_ angle:Double = 0,_ flip:Double = 1) -> Press {
        var k = g
        k.translateBy(x:v.x,y:v.y)
        k.rotate(by:.radians(angle))
        k.scaleBy(x:scale*flip,y:scale)
        return Press(g:k)
    }
    func paint(_ p:Path,_ ink:Color,_ w:Double = 0,_ line:Color = night) {
        g.fill(p,with:.color(ink))
        if w>0 { stroke(p,line,w) }
    }
    func stroke(_ p:Path,_ color:Color,_ width:Double) {
        g.stroke(p,with:.color(color),style:StrokeStyle(lineWidth:width,lineCap:.round,lineJoin:.round))
    }
    func oval(_ x:Double,_ y:Double,_ a:Double,_ b:Double,_ color:Color,_ w:Double = 0,_ line:Color = night) {
        paint(Path(ellipseIn:CGRect(x:x-a,y:y-b,width:a*2,height:b*2)),color,w,line)
    }
    func dot(_ x:Double,_ y:Double,_ r:Double,_ color:Color,_ w:Double = 0,_ line:Color = night) {
        oval(x,y,r,r,color,w,line)
    }
    func box(_ x:Double,_ y:Double,_ a:Double,_ b:Double,_ r:Double,_ color:Color,_ w:Double = 0,_ line:Color = night) {
        paint(Path(roundedRect:CGRect(x:x,y:y,width:a,height:b),cornerRadius:r),color,w,line)
    }
    func chain(_ a:[V]) -> Path {
        var p = Path()
        p.addLines(a.map(pt))
        return p
    }
    func line(_ a:[V],_ ink:Color,_ w:Double) { stroke(chain(a),ink,w) }
    func cut(_ a:[V],_ ink:Color,_ w:Double = 0,_ edge:Color = night) {
        var p = chain(a)
        p.closeSubpath()
        paint(p,ink,w,edge)
    }
    func bow(_ a:V,_ b:V,_ c:V,_ ink:Color,_ w:Double) {
        var p = Path()
        p.move(to:pt(a))
        p.addQuadCurve(to:pt(c),control:pt(b))
        stroke(p,ink,w)
    }
    func shine(_ v:V,_ r:Double,_ ink:Color) {
        cut((0..<8).map { v+polar(Double($0)*tau/8,$0%2==0 ? r:r*0.25) },ink)
    }
    func wash(_ p:V,_ r:Double,_ ink:Color) {
        let shade = GraphicsContext.Shading.radialGradient(Gradient(colors:[ink,ink.opacity(0)]),center:pt(p),startRadius:0,endRadius:r)
        g.fill(Path(ellipseIn:CGRect(x:p.x-r,y:p.y-r,width:r*2,height:r*2)),with:shade)
    }
    func envelope() {
        box(-12,-8,24,16,2,paper,1.8)
        line([V(-11,7),V(0,-1),V(11,7)],rust,1)
        line([V(-11,-6),V(0,2),V(11,-6)],night,1.55)
        dot(0,2,2.7,redInk)
    }
    func pearl(_ t:Double,glow:Double = 18) {
        wash(.zero,glow,paper.opacity(0.52))
        dot(0,0,7,Color(ink:0xf6a693),1.5)
        dot(-0.6,-1,5.7,paper)
        dot(-2,-2.5,2.4,.white)
        shine(V(7,-7),3.6+sin(t*2),paper)
    }
    func sub(_ t:Double,_ cargo:Bool) {
        // Brass riveted bathysphere, propeller cage, snorkel and a tied parcel.
        line([V(-8,-13),V(-8,-26),V(-3,-26)],night,7)
        line([V(-8,-13),V(-8,-26),V(-3,-26)],gold,3.3)
        box(-24,-4,10,8,1,rust,2)
        oval(-25,0,3,4+5*abs(cos(t*12)),gold,2)
        box(-13,15,24,5,2,rust,2)
        dot(0,0,19.8,rust,2.6)
        oval(0,-3,18.35,15.8,gold)
        bow(V(-14,-9),V(-6,-20),V(7,-15),paper,2)
        for i in 0..<5 {
            let y = Double(i)*2
            line([V(-16,1+y),V(-12,3+y)],rust,1.1)
        }
        box(16,-5,6,10,2,gold,2)
        oval(22,0,2.2,4.3,paper,1.3)
        dot(4,-1,11.5,night)
        dot(4,-1,9.5,paper)
        dot(4,-1,7.9,navy)
        dot(5,0,6,teal)
        bow(V(0,-3),V(1,-6),V(5,-6),.white,1.9)
        dot(7,2,1.3,mint)
        if cargo {
            box(-3,-26,14,10,1.4,pink,1.6)
            line([V(-2,-22),V(10,-22)],rust,1.7)
            line([V(4,-25),V(4,-17)],rust,2.1)
        }
    }
    func jelly(_ t:Double,glow:Double = 38) {
        let q = sin(t*2.4)
        wash(.zero,glow,redInk.opacity(0.34))
        for i in -2...2 {
            let x = Double(i)*6
            let y = 17 + 7*cos(Double(i)*2+t*2)
            let a = sin(t*2+Double(i))*4
            var p = Path()
            p.move(to:point(x,0))
            p.addCurve(to:point(x+a,y),control1:point(x+9,7),control2:point(x-9,10))
            stroke(p,night,4)
            stroke(p,i%2==0 ? redInk:pink,2.2)
        }
        let w = 17+q*1.4
        var p = Path()
        p.move(to:point(-w,2))
        p.addCurve(to:point(w,2),control1:point(-w,-26),control2:point(w,-26))
        for i in (0..<4).reversed() {
            let x = w*Double(i)/2-w
            p.addQuadCurve(to:point(x,2),control:point(x+w/4,9))
        }
        paint(p,redInk,2)
        bow(V(-13,-4),V(-11,-15),V(0,-15),paper,2)
        for i in -1...1 {
            let x = Double(i)*8
            bow(V(x,-2),V(x,-9),V(x*0.62,-12),rust,1.6)
            dot(x,0,1.6,pink)
        }
    }
    func friend(_ index:Int,_ t:Double) {
        let wave = sin(t*1.7)
        let body = [redInk,gold,pink,mint,pink,redInk][index%6]
        switch index%6 {
        case 0: // Otto
            for i in [-1.0,1.0] {
                for k in 0..<3 {
                    let n = Double(k)
                    let a = V(i*7,5)
                    let b = V(i*(6+n*7),29-n*6)
                    let c = V(i*(10+n*9),19-n*9+i*wave*4)
                    bow(a,b,c,night,9)
                    bow(a,b,c,body,5.6)
                }
            }
            oval(0,-6,19,18,body,2.2)
            bow(V(-13,-14),V(-8,-22),V(-1,-20),pink,2.5)
        case 1,3: // kitefish and turtle
            if index%6 == 1 {
                cut([V(9,0),V(29,-15+wave*4),V(24,0),V(28,14+wave*4)],redInk,2)
                oval(0,0,22,16,body,2)
                bow(V(4,-13),V(15,1),V(3,14),rust,5)
            } else {
                oval(7,0,20,16,teal,2)
                for a in [-1.0,1.0] {
                    at(V(10,a*13),1,a*(0.75+wave*0.4)).oval(0,0,11,5,mint,2)
                }
                dot(9,0,9,sea,2,mint)
                dot(-14,0,12,mint,2)
            }
            dot(-15,-3,3.7,night)
            dot(-16,-4,1.4,paper)
            bow(V(-20,4),V(-15,8),V(-11,3),night,1.5)
            return
        case 2:
            for i in [1.0,-1.0] {
                bow(V(i*5,0),V(i*29,-22),V(i*13,-27+wave*i*4),night,12)
                bow(V(i*5,0),V(i*29,-22),V(i*13,-27+wave*i*4),body,8)
            }
            oval(0,3,19,16,body,2)
        case 4:
            for i in 0..<14 {
                let a = Double(i)*tau/14
                line([polar(a,10),polar(a,24+wave*2)],night,4)
                line([polar(a,10),polar(a,23+wave*2)],gold,2)
            }
            dot(0,0,18,body,2)
        default:
            for i in [1.0,-1.0] {
                for k in 0...2 {
                    let x = Double(k)*3
                    line([V(10*i,x),V(i*(21+x),x+5),V(i*(24+x),x+12)],body,3)
                }
                line([V(15*i,1),V(24*i,-10+i*wave*5)],body,5)
                dot(24*i,-10+i*wave*5,8,body,2)
            }
            oval(0,0,19,14,body,2)
        }
        for x in [-8.0,6.0] {
            dot(x,-3,4.6,paper)
            dot(x-1,-3,3.2,night)
            dot(x-2,-4,1,.white)
            oval(x*1.55,2,2.6,1.4,rust)
        }
        bow(V(-4,2),V(-1,6),V(2,2),night,1.6)
    }
}
