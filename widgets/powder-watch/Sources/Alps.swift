import DockMagicKit
import SwiftUI
let ink=Color(red:0.045,green:0.16,blue:0.27)
let paper=Color(red:1,green:0.952,blue:0.813)
let paint=Color(red:0.8,green:0.195,blue:0.103)
let gold=Color(red:1,green:0.75,blue:0.32)
let ice=Color(red:0.85,green:0.944,blue:1)

struct Alps:View {
    enum Host {
        case tile(TileContext)
        case popup(PopupContext)
    }
    let host:Host
    let depth:Double?
    let pulse:Date?
    var poster=false
    var side=false
    @Environment(\.accessibilityReduceMotion) var reduce
    var body:some View {
        if let pulse, !reduce, Self.progress(from:pulse, at:.now)<1 {
            switch host {
            case .tile(let c):
                DMAnimation(c, fps:24) { _ in
                    scene(Self.progress(from:pulse, at:.now))
                }
            case .popup(let c):
                DMAnimation(c, fps:24) { _ in
                    scene(Self.progress(from:pulse, at:.now))
                }
            }
        } else {
            scene(1)
        }
    }

    nonisolated static func progress(from start:Date, at date:Date)->Double {
        min(1,max(0,date.timeIntervalSince(start)/2))
    }

    private func scene(_ t:Double)->some View {
        Canvas { g,size in
            let w=size.width,h=size.height
            let x=w*(poster ? 0.81 : side ? (w<40 ? 0.117 : 0.155) : 0.132)
            let b=min(h*0.245,w*(side ? 0.21 : 0.16))
            func rect(_ x:Double,_ y:Double,_ a:Double,_ d:Double,_ c:Color){
                g.fill(Path(CGRect(x:x,y:y,width:a,height:d)),with:.color(c))
            }
            func poly(_ pts:[(Double,Double)],_ c:Color) {
                var p=Path()
                for (i,v) in pts.enumerated(){
                    let a=CGPoint(x:v.0,y:v.1)
                    if i==0{p.move(to:a)}else{p.addLine(to:a)}
                }
                p.closeSubpath()
                g.fill(p,with:.color(c))
            }
            g.fill(Path(CGRect(origin:.zero,size:size)),with:.linearGradient(Gradient(colors:[Color(red:0.055,green:0.31,blue:0.54),Color(red:0.49,green:0.82,blue:0.9),paper]),startPoint:.zero,endPoint:CGPoint(x:0,y:h*0.86)))
            let sun=w*(poster ? 0.65 : side ? 0.46 : 0.29)
            g.fill(Path(ellipseIn:CGRect(x:sun-h*0.143,y:h*0.12,width:h*0.286,height:h*0.286)),with:.color(gold))
            for (u,v,r) in [(0.09,0.32,0.36),(0.94,0.19,0.32),(0.49,0.35,0.38),(poster ? 0.72 : 0.32,0.215,0.28)] {
                let a=u*w,y=v*h,d=r*w
                poly([(a-d,h*0.89),(a-d*0.35,y+h*0.22),(a,y),(a+d*0.43,y+h*0.29),(a+d,h*0.89)],Color(red:0.12,green:0.38,blue:0.63))
                poly([(a,y),(a-d*0.35,y+h*0.22),(a-d,h*0.89),(a-d*0.14,y+0.32*h)],Color(red:0.41,green:0.69,blue:0.81))
                poly([(a,y),(a-d*0.45,y+h*0.29),(a-d*0.18,y+h*0.17),(a-d*0.21,y+h*0.225),(a,y+0.099*h),(a+d*0.15,y+h*0.17),(a+d*0.11,y+h*0.12),(a+d*0.33,y+h*0.224)],ice)
            }
            rect(0,h*0.76,w,h,ink)
            for i in 0...55 {
                let a=w*Double(i)/55
                let y=h*(0.49+0.19*sin(Double(i)*0.061)+0.08*cos(Double(i)*4))
                for j in 0...2 {
                    let k=Double(j),l=(k+2)*0.016*h,z=y+h*k*0.069
                    poly([(a,z),(a-l,z+h*0.21),(a+l,z+h*0.21)],ink)
                }
            }
            if poster || !side {
                let l=poster ? 0 : w*0.225, r=poster ? w*0.64 : w
                g.fill(Path(CGRect(x:l,y:0,width:r-l,height:h)),with:.linearGradient(Gradient(colors:poster ? [ink,ink.opacity(0.98),ink.opacity(0)] : [.clear,ink.opacity(0.96),ink,ink,ink]),startPoint:CGPoint(x:l,y:0),endPoint:CGPoint(x:r,y:0)))
            } else { rect(w*0.285,0,w,h,ink.opacity(0.86)) }
            if t<1 {Self.flurry(&g,size,t,poster,side)}
            let unit=h*0.16, base=h*0.96
            let step=max(10,ceil((depth ?? 90)/40)*10)
            let progress=min(1,max(0,(t-0.27)/0.67))
            let level=(depth ?? 0)*progress*progress*(3-2*progress)
            let top=base-level/step*unit
            let spread=poster ? w*0.37 : w*(side ? (w<40 ? 0.235 : 0.285) : 0.36)
            let left=poster ? w-spread : 0.0
            let right=poster ? w : spread
            let crest=min(b*0.85,min(x-left,right-x)*0.86)
            var snow=Path()
            snow.move(to:CGPoint(x:left,y:h))
            snow.addQuadCurve(to:CGPoint(x:x-crest,y:top),control:CGPoint(x:left+(x-crest-left)*0.5,y:top))
            snow.addLine(to:CGPoint(x:x+crest,y:top))
            snow.addQuadCurve(to:CGPoint(x:right,y:h),control:CGPoint(x:(right+x+crest)/2,y:top))
            g.fill(snow,with:.linearGradient(Gradient(colors:[.white,ice,Color(red:0.28,green:0.58,blue:0.8)]),startPoint:CGPoint(x:0,y:top),endPoint:CGPoint(x:0,y:h*1.2)))

            // Expose the front of the scale through one lower graduation.
            let detailed=h>=50 && b>=12
            let bottom=min(base,top+(detailed ? unit*2.22 : 0))
            rect(x-b*0.56,h*0.046,b*1.12,bottom-h*0.046,ink)
            rect(x-b/2,h*0.05,b,bottom-h*0.05,paper)
            for i in 0...4 {
                let y=base-Double(i+1)*unit
                if y>=bottom {continue}
                if i%2==0 {rect(x-b/2,y,b,min(unit,bottom-y),paint)}
                let c:Color=i%2==0 ? paper : ink
                for j in 0...3 {
                    let z=y+Double(j)*unit/4
                    if z<bottom {rect(x-b/2,z,b*(j==0 ? 0.32 : 0.15),max(0.65,h*0.009),c)}
                }
                let middle=y+unit*0.49
                if detailed && middle+unit*0.42<bottom && (depth==nil || abs(middle-top)>unit*(side ? 1.14 : 0.45)) {
                    let s=whole(Double(i+1)*step)
                    g.draw(Text(s).font(.system(size:min(unit*0.83,b*1.16/Double(s.count)),weight:.black,design:.rounded)).foregroundColor(c),at:CGPoint(x:x+b*0.07,y:middle))
                }
            }
            rect(x-b*0.56,h*0.05,1.12*b,h*0.08,paint)
            rect(x-b*0.59,h*0.036,b*1.18,h*0.035,.white)
            if depth != nil {
                let tick=max(1.5,h*0.023)
                rect(x-crest,top-tick/2,crest*2,tick,paint)
                if detailed {
                    let label=cm(level)
                    let fontSize=max(10,h*0.134)
                    let fw=min(side ? right-2 : spread*0.47,fontSize*(0.66*Double(label.count)+0.55))
                    let fh=fontSize*1.23
                    let center=side ? right/2 : poster ? x-b*0.65-fw/2 : x+b*0.65+fw/2
                    let cy=min(h-fh/2-2,top)
                    let box=CGRect(x:center-fw/2,y:cy-fh/2,width:fw,height:fh)
                    let shape=Path(roundedRect:box,cornerRadius:fh*0.14)
                    g.fill(shape,with:.color(paint))
                    g.stroke(shape,with:.color(paper),lineWidth:0.8)
                    g.draw(Text(label).font(.system(size:min(fontSize,(fw-2)/(0.67*Double(label.count))),weight:.black,design:.rounded)).foregroundColor(.white),at:CGPoint(x:center,y:cy))
                }
            }
        }
    }

    nonisolated static func flake(_ i:Int,_ t:Double)->(x:Double,y:Double,diameter:Double) {
        let n=Double(i)
        let x=n*0.618034+0.04+0.028*sin(n+6*t)
        let y=n*0.3721+0.31*sin(n*13.13)+t*(1.08+0.34*abs(sin(n)))
        return (x-floor(x),y-floor(y),2+2*abs(cos(n*3.7)))
    }

    private static func flurry(_ g:inout GraphicsContext,_ size:CGSize,_ t:Double,_ poster:Bool,_ side:Bool) {
        let count=poster ? 124 : side ? 22 : 48
        for i in 0..<count {
            let flake=flake(i,t)
            let a=flake.x*size.width,y=flake.y*size.height,r=flake.diameter/2
            let clearSky=poster ? flake.x>0.5 : flake.x<(side ? 0.29 : 0.36)
            let opacity=min(1,(1-t)*12)*(clearSky ? 0.98 : 0.13)
            let shade=GraphicsContext.Shading.color(.white.opacity(opacity))
            if i%5==0 {
                var arms=Path()
                for j in 0..<3 {
                    let angle=Double(j)*Double.pi/3+t
                    let dx=cos(angle)*(r+1.7),dy=sin(angle)*(r+1.7)
                    arms.move(to:CGPoint(x:a-dx,y:y-dy))
                    arms.addLine(to:CGPoint(x:a+dx,y:y+dy))
                }
                g.stroke(arms,with:shade,style:StrokeStyle(lineWidth:1.2,lineCap:.round))
            } else {
                g.fill(Path(ellipseIn:CGRect(x:a-r,y:y-r,width:2*r,height:2*r)),with:shade)
            }
        }
    }
}
