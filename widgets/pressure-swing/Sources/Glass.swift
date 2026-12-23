import SwiftUI

struct StormGlass:View {
    let level,bounce,tilt:Double
    var body:some View {
        Canvas { ctx,size in
            let h=size.height,w=size.width
            let labels=w>=45 && h>=68
            let r=min(16,h*0.117,(w-(labels ? 29:0))*0.41)
            guard r>0,h>4 else{return}
            let x=r+0.6,y=h-r-0.6,a=r*0.52
            let top=max(labels ? 7:2,a+1),bottom=y-r
            let surface=bottom-level*(bottom-top)-bounce
            let angle=tilt*a
            var shell=Path()
            shell.move(to:.init(x:x-a,y:top))
            shell.addArc(center:.init(x:x,y:top),radius:a,startAngle:.degrees(180),endAngle:.degrees(360),clockwise:false)
            shell.addLine(to:.init(x:x+a,y:y-r*1.16))
            shell.addQuadCurve(to:.init(x:x+0.8*r,y:y-0.6*r),control:.init(x:x+a,y:y-0.88*r))
            shell.addArc(center:.init(x:x,y:y),radius:r,startAngle:.degrees(-36.87),endAngle:.degrees(216.87),clockwise:false)
            shell.addQuadCurve(to:.init(x:x-a,y:y-r*1.16),control:.init(x:x-a,y:y-0.88*r))
            shell.closeSubpath()
            ctx.drawLayer { glass in
                glass.clip(to:shell)
                glass.fill(shell,with:.color(ink))
                if level>0 {
                    var liquid=Path()
                    liquid.move(to:.init(x:x-r,y:surface+2*angle))
                    liquid.addQuadCurve(to:.init(x:x+r,y:surface-2*angle),control:.init(x:x,y:surface+0.32*a))
                    liquid.addLine(to:.init(x:x+r,y:h))
                    liquid.addLine(to:.init(x:x-r,y:h))
                    liquid.closeSubpath()
                    glass.fill(liquid,with:.linearGradient(Gradient(colors:[sea,.teal,.blue]),startPoint:.init(x:x,y:surface),endPoint:.init(x:x,y:h)))
                    var rim=Path()
                    rim.move(to:.init(x:x-a,y:surface+angle))
                    rim.addQuadCurve(to:.init(x:x+a,y:surface-angle),control:.init(x:x,y:surface+0.3*a))
                    glass.stroke(rim,with:.color(.white),lineWidth:min(2,a*0.42))
                }
                glass.fill(shell,with:.linearGradient(Gradient(colors:[.white.opacity(0.35),.clear,.black.opacity(0.4),.white.opacity(0.65),.clear,.clear,.black.opacity(0.5),.white.opacity(0.32),.clear]),startPoint:.init(x:x-r,y:0),endPoint:.init(x:x+r,y:0)))
                glass.fill(Path(ellipseIn:.init(x:x-r*0.68,y:y-r*0.56,width:r*0.42,height:r*0.48)),with:.color(.white.opacity(0.73)))
            }
            ctx.stroke(shell,with:.color(mist),lineWidth:0.8)
            let collar=CGRect(x:x-a*1.25,y:top-a*0.32,width:2.5*a,height:a*0.52)
            ctx.fill(Path(roundedRect:collar,cornerRadius:1),with:.linearGradient(Gradient(colors:[.brown,gold,.white,gold,.brown]),startPoint:.init(x:collar.minX,y:0),endPoint:.init(x:collar.maxX,y:0)))
            let n=h>130 ? 30:h>45 ? 12:6
            for i in 0...n {
                let yy=bottom-(bottom-top)*Double(i)/Double(n)
                let major=i%(n/3)==0
                let start=x+a+max(1,r*0.25)
                let length=min(9,max(2,(labels ? w-26:w)-start))
                let mark=CGRect(x:start,y:yy-0.5,width:length*(major ? 1:0.52),height:major ? 1.2:0.7)
                ctx.fill(Path(mark),with:.color(gold.opacity(major ? 1:0.68)))
                if major && labels {
                    let label=Text(String(980+60*i/n)).font(.system(size:h>130 ? 11:10,weight:.medium,design:.serif)).foregroundColor(gold)
                    ctx.draw(label,at:.init(x:start+length+2,y:yy),anchor:.leading)
                }
            }
        }
    }
}

func direction(_ delta:Int)->String {
    if (-9...9).contains(delta){return "→"}
    if delta>30{return "↑↑"}
    if delta < -30{return "↓↓"}
    return delta>0 ? "↑":"↓"
}
