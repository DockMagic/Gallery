import SwiftUI
import DockMagicKit

extension Color {
    init(umber n:Int, _ a:Double = 1) {
        self.init(red:Double(n>>16)/255,green:Double((n>>8)&255)/255,blue:Double(n&255)/255,opacity:a)
    }
}
let ivory = Color(umber:0xffeac7)
let gold = Color(umber:0xf6bf77)
let dusk = Color(umber:0x231613)

struct Painting: View {
    var s: Session
    var time: Double
    var small = false
    var body: some View {
        Canvas { g, size in
            let scale = min(size.width/220,size.height/240)
            g.translateBy(x:size.width/2,y:(size.height-240*scale)/2)
            g.scaleBy(x:scale,y:scale)
            let top = 177 - 108*s.fraction
            let w:Double = small ? 41 : 32
            let wave = sin(time*3.8)+0.45*sin(time*7.2)+0.28*sin(time*11.2)
            func oval(_ x:Double,_ y:Double,_ rx:Double,_ ry:Double)->Path {
                Path(ellipseIn:CGRect(x:x-rx,y:y-ry,width:2*rx,height:2*ry))
            }
            func glow(_ y:Double,_ r:Double,_ a:Double) {
                g.fill(oval(0,y,r,r),with:.radialGradient(Gradient(colors:[Color(umber:0xffda64,a),Color(umber:0xff8121,a*0.52),Color(umber:0xff6518,0)]),center:CGPoint(x:0,y:y),startRadius:0,endRadius:r))
            }
            func wash(_ colors:[Int],_ x:Double,_ y:Double,_ u:Double,_ v:Double)->GraphicsContext.Shading {
                .linearGradient(Gradient(colors:colors.map{Color(umber:$0)}),startPoint:CGPoint(x:x,y:y),endPoint:CGPoint(x:u,y:v))
            }
            if small {
                g.fill(oval(0,206,70,13),with:wash([0x84401b,0xffcd75,0x894425],-70,0,70,0))
            }
            if s.running { glow(top-26,small ? min(103,top-26) : 94,0.72+wave*0.045) }
            g.fill(oval(2,203,w+6,7),with:.color(.black.opacity(0.6)))
            var wax = Path(CGRect(x:-w,y:top,width:w*2,height:201-top))
            wax.addEllipse(in:CGRect(x:-w,y:195,width:w*2,height:12))
            g.fill(wax,with:wash([0x885435,0xdbab71,0xffe6af,0xe8c590,0xb68b60,0x805334,0xaf7944],-w,0,w,0))
            g.fill(wax,with:.linearGradient(Gradient(colors:[Color(umber:0xffdf88,s.running ? 0.94 : 0.32),.clear,Color(umber:0x401708,0.46)]),startPoint:CGPoint(x:0,y:top),endPoint:CGPoint(x:0,y:206)))
            for (i,x) in [-w+4,-w+12,-5,7,w-10,w-3].enumerated() {
                let phase = (s.elapsed/54+Double(i)*0.37).truncatingRemainder(dividingBy:1)
                let drop = [19.0,37,12,23,47,15][i]
                let h = min(199-top,drop*(0.78-0.33*cos(phase*6.283185)))
                let r = i == 1 ? 5.5 : 3.5
                let p = Path(roundedRect:CGRect(x:x-r,y:top,width:2*r,height:h),cornerRadius:r)
                g.fill(p.offsetBy(dx:1,dy:1.6),with:.color(.brown.opacity(0.42)))
                g.fill(p,with:wash([0xd09d5a,0xffedbb,0xe4b36e],x-r,0,x+r,0))
                g.fill(oval(x-1,top+h-3,1,1.6),with:.color(ivory))
            }
            g.fill(oval(0,top+2,w,8),with:wash([0xffe6a0,0xfff9d9,0xf6c176],0,top-6,0,top+10))
            g.fill(oval(0,top,w-4,5),with:wash([0xd39551,0xffe395,0xb87942],-w,0,w,0))
            if s.running { glow(top-10,47,0.76) }
            var wick = Path()
            wick.move(to:CGPoint(x:0,y:top))
            wick.addQuadCurve(to:CGPoint(x:-3,y:top-16),control:CGPoint(x:1,y:top-9))
            g.stroke(wick,with:.color(Color(umber:0x39180c)),style:StrokeStyle(lineWidth:small ? 8:3,lineCap:.round))
            if s.running {
                let tip = 4*sin(time*2.4)+wave*1.8
                func flame(_ width:Double,_ h:Double,_ colors:[Int]) {
                    var p = Path()
                    let b = top-9
                    p.move(to:CGPoint(x:tip,y:b-h))
                    p.addCurve(to:CGPoint(x:0,y:b),control1:CGPoint(x:tip-2,y:b-h*0.72),control2:CGPoint(x:-width*1.9,y:b-4))
                    p.addCurve(to:CGPoint(x:tip,y:b-h),control1:CGPoint(x:width*1.45,y:b-3),control2:CGPoint(x:width*0.65,y:b-h*0.58))
                    g.fill(p,with:wash(colors,0,b-h,0,b))
                }
                flame(small ? 25:15,50+wave*2,[0xff9422,0xffcb38,0xfff49a,0xff991f])
                flame(small ? 14:9,38+wave,[0xfff6aa,0xffffee,0xffefca])
                g.fill(oval(-2,top-12,2,3),with:.color(.orange))
            }
        }
    }
}
