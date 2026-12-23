import SwiftUI

struct Rig: View {
    let position:Double
    let angle:Double
    let burst:Bool
    let flare:Double
    var body:some View {
        GeometryReader { geo in
            let h=geo.size.height
            let w=geo.size.width
            let u=min(h/100,w/55)
            let x=w*0.43
            let top=21*u
            let foot=h-12*u
            let puck=max(2.3,7*u)
            let run=foot-top-puck
            ZStack(alignment:.topLeading) {
                if burst {
                    Canvas { g,s in
                        g.translateBy(x:34,y:34)
                        for i in 0..<16 {
                            let a=Double(i)*Double.pi/8
                            let reach = cos(a)<0 ? x/u-2 : (w-x)/u-1
                            let radius=min(i%2==0 ? 33.0:29.0,12/max(0.1,-sin(a)),reach/max(0.1,abs(cos(a))))
                            var p=Path()
                            p.move(to:CGPoint(x:cos(a-0.19)*11,y:sin(a-0.19)*11))
                            p.addLine(to:CGPoint(x:cos(a)*radius,y:sin(a)*radius))
                            p.addLine(to:CGPoint(x:cos(a+0.19)*11,y:sin(a+0.19)*11))
                            p.closeSubpath()
                            g.fill(p,with:.color(i%2==0 ? red:gold))
                        }
                    }.frame(width:68,height:68).scaleEffect(u*flare).position(x:x,y:top*0.59)
                }
                Canvas { g,s in
                    let steel:[Color]=[ink,.gray,.white,.gray,ink]
                    let paint:[Color]=[ink,red,.orange,red,ink]
                    func block(_ left:CGFloat,_ y:CGFloat,_ width:CGFloat,_ height:CGFloat,_ colors:[Color],_ horizontal:Bool=true){
                        let r=CGRect(x:x+left*u,y:y,width:width*u,height:height)
                        let p=Path(roundedRect:r,cornerRadius:1.3*u)
                        g.fill(p,with:.linearGradient(Gradient(colors:colors),startPoint:r.origin,endPoint:horizontal ? CGPoint(x:r.maxX,y:y):CGPoint(x:r.minX,y:r.maxY)))
                        g.stroke(p,with:.color(ink),lineWidth:max(0.45,u))
                    }
                    // The rails continue past the scale to form the bell yoke.
                    for side in [-12.0,8.0] {block(side,2*u,4,foot+5*u,paint)}
                    block(-12,0.8*u,24,3.6*u,steel,false)
                    block(-2,2*u,4,6*u,steel)
                    block(-9,top-u,18,foot-top+6*u,[ink,ink])
                    for side in [-10.0,5.0] {
                        block(side,top,5,foot-top,[red,red])
                        let count=max(3,Int((foot-top)/max(2.4,u*4)))
                        for i in 0..<count {
                            let y=top+(foot-top)*CGFloat(i)/CGFloat(count)
                            let length:CGFloat=i%3==0 ? 5:3
                            let left=side<0 ? -10:10-length
                            g.fill(Path(CGRect(x:x+left*u,y:y,width:length*u,height:max(0.8,1.45*u))),with:.color(paper))
                        }
                    }
                    // Cast base, pivot, lever and raised strike pad.
                    block(-18,h-5*u,44,4.4*u,steel,false)
                    block(5,h-10*u,7,7*u,paint)
                    block(-6,foot,31,4*u,[paper,gold,red],false)
                    block(15,foot-4*u,11,5*u,paint,false)
                    let bolt=CGRect(x:x+6*u,y:h-10*u,width:5*u,height:5*u)
                    g.fill(Path(ellipseIn:bolt),with:.color(gold))
                    g.translateBy(x:20*u,y:foot-11*u)
                    g.rotate(by:.degrees(19))
                    block(-1.8,-22*u,3.6,24*u,[red,gold,red])
                    block(-7,-4*u,14,8*u,steel,false)
                    for edge in [-8.0,5.0] {block(edge,-5*u,3,10*u,paint)}
                }
                RoundedRectangle(cornerRadius:2*u)
                    .fill(LinearGradient(colors:[paper,.yellow,gold,.orange,red],startPoint:.top,endPoint:.bottom))
                    .frame(width:10*u,height:puck)
                    .position(x:x,y:foot-puck/2-run*position)
                ZStack(alignment:.bottom) {
                    Circle().fill(gold).overlay(Circle().stroke(ink,lineWidth:u)).frame(width:5*u,height:5*u)
                    Dome().fill(LinearGradient(colors:[red,gold,paper,gold,.orange,red],startPoint:.leading,endPoint:.trailing))
                        .overlay(Dome().stroke(ink,lineWidth:max(0.45,u)))
                        .frame(width:17*u,height:13*u).offset(y:-2*u)
                    Capsule().fill(gold).overlay(Capsule().stroke(ink,lineWidth:u))
                        .frame(width:19*u,height:3*u).offset(y:-2*u)
                }.frame(width:19*u,height:16*u,alignment:.bottom)
                    .rotationEffect(.degrees(angle),anchor:.top)
                    .position(x:x,y:top-8*u)
            }.frame(width:w,height:h,alignment:.topLeading)
        }
    }
}
