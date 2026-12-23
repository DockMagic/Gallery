import SwiftUI

struct Disc:View {
    let event:Int
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var turns=0.0
    var body:some View{
        Rotor(turns:turns)
            .onChange(of:event){_,_ in
                withAnimation(reduce ? nil:.timingCurve(0.25,0.36,0.56,1,duration:0.8)){
                    turns+=3
                }
            }
    }
}

// A shallow view of the top and front rim. The painted arc passes
// behind the centre on the far side of each revolution.
struct Rotor:View,Animatable{
    var turns:Double
    var animatableData:Double {get{turns} set{turns=newValue}}
    var body:some View{
        Canvas{ctx,s in
            let h=s.height,w=s.width
            let rim=h*0.52
            let r=w*0.48
            let mid=w/2
            let top=CGRect(x:mid-r,y:h*0.05,width:2*r,height:h*0.4)
            let ax=CGPoint(x:mid-r,y:0),bx=CGPoint(x:mid+r,y:0)
            let metal=Gradient(colors:[.gray,.white,Color(white:0.57),Color(white:0.93),Color(white:0.35)])
            let silver=GraphicsContext.Shading.linearGradient(metal,startPoint:ax,endPoint:bx)
            ctx.fill(Path(ellipseIn:top.offsetBy(dx:0,dy:rim)),with:.color(.gray))
            ctx.fill(Path(CGRect(x:ax.x,y:top.midY,width:2*r,height:rim)),with:silver)
            ctx.fill(Path(ellipseIn:top),with:.color(Color(white:0.84)))
            ctx.stroke(Path(ellipseIn:top.insetBy(dx:r*0.22,dy:h*0.05)),with:.color(.gray),lineWidth:h*0.065)
            for j in 0..<24{
                let a=(turns+Double(j)/24)*2*Double.pi
                let front=cos(a)
                guard front>0 else{continue}
                let x=mid+r*sin(a)
                let y=top.midY+front*h*0.2
                let mark=j==0
                let width=max(0.45,r*(mark ? 0.32:0.016)*front)
                let rect=CGRect(x:x-width/2,y:y-(mark ? h*0.24:0),width:width,height:mark ? h*0.73:h*0.33)
                ctx.fill(Path(rect),with:.color(mark ? Color(red:0.93,green:0.045,blue:0.025):.black.opacity(0.45)))
            }
        }.background(.black,in:Capsule())
    }
}
