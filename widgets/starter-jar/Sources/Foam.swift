import SwiftUI
import DockMagicKit

func bubble(_ g:inout GraphicsContext,_ x:Double,_ y:Double,_ r:Double) {
    let circle=Path(ellipseIn:CGRect(x:x-r,y:y-r,width:2*r,height:2*r))
    g.fill(circle,with:.linearGradient(Gradient(colors:[pine.opacity(0.36),oat.opacity(0.65),.white.opacity(0.75)]),startPoint:CGPoint(x:x,y:y-r),endPoint:CGPoint(x:x,y:y+r)))
    g.stroke(circle,with:.color(.white.opacity(0.92)),lineWidth:max(0.65,r*0.24))
    g.fill(Path(ellipseIn:CGRect(x:x-r*0.64,y:y-r*0.72,width:r*0.76,height:r*0.6)),with:.color(.white))
}

struct Foam:View {
    let seconds:Double?
    var body:some View {
        Canvas { g,size in
            let s=min(size.width/80,size.height/100)
            g.translateBy(x:(size.width-80*s)/2,y:(size.height-100*s)/2)
            g.scaleBy(x:s,y:s)
            for i in 0..<3 {
                let time=(seconds ?? 0.72)+Double(i)*0.4
                let cycle=floor(time/1.2)
                let t=time-cycle*1.2
                let x=20+Double(i)*20+sin(cycle*2.4+Double(i)*3.5)*3
                let y=30.0+abs(x-40)*0.13
                if t<0.6 {
                    bubble(&g,x,y-4*t,1.5+3.5*t/0.6)
                } else if t<0.9 || seconds==nil {
                    let p=seconds==nil ? 0.64:(t-0.6)/0.3
                    let r=5+3*p
                    var ring=Path()
                    ring.addArc(center:CGPoint(x:x,y:y-2),radius:r,startAngle:.degrees(15),endAngle:.degrees(330-90*p),clockwise:false)
                    g.stroke(ring,with:.color(.white),style:StrokeStyle(lineWidth:2.4-p,lineCap:.round))
                    for k in -1...1 {
                        let dx=Double(k)*(4+6*p)
                        let dy=(k==0 ? 4:3)+(k==0 ? 8:5)*p
                        g.fill(Path(ellipseIn:CGRect(x:x+dx-1.5,y:y-dy-1.5,width:3,height:3)),with:.color(oat))
                    }
                }
            }
        }.allowsHitTesting(false)
    }
}
