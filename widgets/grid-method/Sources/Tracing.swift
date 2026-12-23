import SwiftUI

struct Tracing: View {
    let g: Grid
    let tile: Bool

    var body: some View {
        GeometryReader { geo in
            let rim: CGFloat = tile ? min(2,geo.size.height*0.07) : 7
            Rectangle()
                .fill(LinearGradient(stops:[
                    .init(color:.white.opacity(0.56),location:0),
                    .init(color:paper.opacity(0.29),location:0.28),
                    .init(color:ink.opacity(0.13),location:0.345),
                    .init(color:.white.opacity(0.59),location:0.35),
                    .init(color:.white.opacity(0.31),location:0.38),
                    .init(color:paper.opacity(0.25),location:0.8),
                    .init(color:.white.opacity(0.52),location:1)
                ],startPoint:.topLeading,endPoint:UnitPoint(x:1,y:0.36)))
                .overlay(Rectangle().strokeBorder(.white.opacity(0.85),lineWidth:tile ? 0.7:1.5))
                .shadow(color:ink.opacity(0.46),radius:rim*0.55,x:rim*0.4,y:rim*0.6)
                .padding(-rim)
                .offset(x:rim*0.65,y:-rim*0.55)
                .rotationEffect(.degrees(-0.65))
            Canvas { context,size in
                let w=size.width-2*rim,h=size.height-2*rim
                let step=w/CGFloat(g.cols)
                let weight:CGFloat=tile ? min(0.92,step*0.36):1.55
                context.translateBy(x:rim,y:rim)
                var base=Path(),flecks=Path()
                for j in 0...(g.cols+g.rows+1) {
                    let vertical=j<=g.cols
                    let across=vertical ? CGFloat(j)*step:min(h,CGFloat(j-g.cols-1)*step)
                    let length=vertical ? h:w
                    let extra=rim*(0.5+0.45*abs(sin(Double(j)*8.7)))
                    func point(_ t:CGFloat,_ d:CGFloat)->CGPoint {
                        vertical ? CGPoint(x:across+d,y:t):CGPoint(x:t,y:across+d)
                    }
                    base.move(to:point(-extra,0))
                    base.addLine(to:point(length+extra,0))
                    for t in stride(from:-extra,to:length+extra-1,by:tile ? 2:1.3) {
                        let noise=sin(t*7.33+Double(j)*13.9)
                        let d=weight*noise*0.68
                        flecks.move(to:point(t,d))
                        flecks.addLine(to:point(t+1+noise*0.75,d+weight*0.16))
                    }
                }
                context.stroke(base,with:.color(paper.opacity(0.48)),lineWidth:weight*1.65)
                context.stroke(base,with:.color(red.opacity(0.79)),lineWidth:weight)
                context.stroke(flecks,with:.color(red.opacity(0.68)),lineWidth:weight*0.52)
            }.padding(-rim)
        }.allowsHitTesting(false)
    }
}

struct CornerTape:View {
    let tile:Bool
    var body:some View{
        GeometryReader{geo in
            let size=geo.size
            let length=min(size.width*0.35,size.height*0.47,tile ? 33:88)
            let thickness=min(length*0.34,tile ? 8:22)
            ForEach(0..<2,id:\.self){i in
                let x=length*(tile ? 0.43:0.37)
                let y=length*(tile ? 0.34:0.24)
                Tape().frame(width:length,height:thickness)
                    .rotationEffect(.degrees(i==0 ? -33:-29))
                    .position(x:i==0 ? size.width-x:x,y:i==0 ? y:size.height-y)
            }
        }.allowsHitTesting(false)
    }
}
