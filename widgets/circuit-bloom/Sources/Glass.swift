import SwiftUI

func pigment(_ h:Int)->Color {
    Color(red:Double(h>>16)/255,green:Double(h>>8&255)/255,blue:Double(h&255)/255)
}
let lead = pigment(0x081721), gold = pigment(0xf4cb80), ivory = pigment(0xffefd0), mint = pigment(0x68ffe2)
func p(_ x:Double,_ y:Double)->CGPoint { CGPoint(x:x,y:y) }
func poly(_ points:[CGPoint])->Path {
    Path { a in a.addLines(points); a.closeSubpath() }
}
func pane(_ c:inout GraphicsContext,_ path:Path,_ a:Int,_ b:Int,_ w:Double = 2) {
    let r = path.boundingRect
    c.fill(path,with:.linearGradient(Gradient(colors:[pigment(a),pigment(b)]),startPoint:p(r.minX,r.minY),endPoint:p(r.maxX,r.maxY)))
    c.stroke(path,with:.color(lead),lineWidth:w)
}
func oval(_ x:Double,_ y:Double,_ r:Double)->Path {
    Path(ellipseIn:CGRect(x:x-r,y:y-r,width:r*2,height:r*2))
}
func blossom(_ c:inout GraphicsContext,_ i:Int,_ phase:Double) {
    let colors = [(0xffeed7,0xfa456e),(0xfff5a0,0xf47527),(0xffdfff,0xae54ed)]
    let pair = colors[(i*7+i/4)%3]
    for j in 0..<8 {
        let t = min(1,max(0,phase*2.75-Double(j)*0.25))
        if t == 0 { continue }
        var a = c
        a.rotate(by:.degrees(Double(j)*45+12))
        let s = (0.18+0.82*t*t*(3-2*t))*(j%2==0 ? 1:0.85)
        a.scaleBy(x:s,y:s)
        let petal = Path { q in
            q.move(to:p(0,-3))
            q.addCurve(to:p(0,-43),control1:p(-10,-10),control2:p(-22,-25))
            q.addCurve(to:p(0,-3),control1:p(22,-25),control2:p(10,-10))
        }
        pane(&a,petal,pair.0,pair.1,2.5)
        a.fill(poly([p(0,-35),p(4,-22),p(0,-12)]),with:.color(.white.opacity(0.38)))
    }
    pane(&c,oval(0,0,11),0xfffbc2,0xfa9313,3)
    c.fill(oval(-2,-3,3.5),with:.color(ivory))
}
func square(_ c:inout GraphicsContext,_ i:Int,_ mask:Int,_ pot:Bool,_ entry:Int,_ time:Double,_ tiny:Bool) {
    let lit = time >= 0
    let rect = CGRect(x:-50,y:-50,width:100,height:100)
    let base = [0x204159,0x294260,0x283956,0x20394c][(i+i/3)%4]
    pane(&c,Path(rect),lit ? 0x218585 : base,lit ? 0x103644 : 0x121d33,3)
    for d in 0..<4 {
        var a = c
        a.rotate(by:.degrees(Double(d)*90))
        if !tiny {
            pane(&a,poly([p(-49,-49),p(-13,-49),p(-29,-29),p(-49,-13)]),lit ? 0x409898:0x485378,0x152c40,1.5)
            a.fill(poly([p(-46,-46),p(-32,-46),p(-46,-32)]),with:.color(gold.opacity(0.55)))
        }
        guard mask & (1<<d) != 0 else { continue }
        let stem = Path { q in
            q.move(to:p(0,-50))
            q.addCurve(to:.zero,control1:p(0,-26),control2:p(14,-24))
        }
        let w:Double = tiny ? 28 : 14
        a.stroke(stem,with:.color(lead),lineWidth:w+5)
        a.stroke(stem,with:.color(pigment(0xb6bb72)),lineWidth:w)
        let incoming = entry == d
        let f = min(1,max(0,(time-(incoming || entry == -1 ? 0:0.08))/0.08))
        if f > 0 {
            let water = stem.trimmedPath(from:incoming ? 0:1-f,to:incoming ? f:1)
            a.stroke(water,with:.color(mint),lineWidth:w-2)
            if !tiny { a.stroke(water,with:.color(.white.opacity(0.8)),lineWidth:3) }
        }
        if mask.nonzeroBitCount>1 && !tiny {
            let leaf = Path { q in
                q.move(to:p(1,-17))
                q.addQuadCurve(to:p(-21,-37),control:p(-17,-14))
                q.addQuadCurve(to:p(1,-17),control:p(-2,-36))
            }
            pane(&a,leaf,lit ? 0xdafa81:0xbcc17b,lit ? 0x00b77e:0x537556)
        }
    }
    if pot {
        pane(&c,poly([p(-31,-9),p(31,-9),p(21,35),p(-21,35)]),0xffce79,0xb64032,4)
        pane(&c,Path(roundedRect:CGRect(x:-36,y:-17,width:72,height:14),cornerRadius:4),0xffefaf,0xe98a30,3)
        pane(&c,poly([p(0,1),p(10,16),p(0,26),p(-10,16)]),0xcaffff,0x16cac1)
    } else if mask.nonzeroBitCount == 1 {
        if time <= 0.08 {
            c.rotate(by:.degrees(Double(mask.trailingZeroBitCount)*90))
            pane(&c,poly([p(0,-20),p(16,-4),p(0,24),p(-16,-4)]),0xfa9a94,0x9e3b65,3)
            c.fill(poly([p(0,-19),p(10,-6),p(-12,0)]),with:.color(gold))
        } else { blossom(&c,i,(time-0.08)/0.64) }
    } else {
        pane(&c,oval(0,0,tiny ? 16:10),lit ? 0xeffff2:0xffdf95,lit ? 0x24e8d0:0x909450)
    }
}
struct Mosaic:View {
    let garden:Garden?
    var body:some View {
        Canvas { ctx,size in
            let n = garden?.n ?? 1
            let u = size.width/Double(n)
            for i in 0..<(n*n) {
                var a = ctx
                a.translateBy(x:(Double(i%n)+0.5)*u,y:(Double(i/n)+0.5)*u)
                a.scaleBy(x:u/100,y:u/100)
                square(&a,i,garden?.cells[i] ?? 1,i == garden?.root,-1,2,true)
            }
        }.aspectRatio(1,contentMode:.fit)
    }
}
