import SwiftUI

let ink = Color(red:0.045,green:0.075,blue:0.13)
let honey = Color(red:1,green:0.74,blue:0.39)
let pearl = Color(red:1,green:0.94,blue:0.8)
let jade = Color(red:0.55,green:1,blue:0.81)

extension GraphicsContext {
    func oval(_ x:Double,_ y:Double,_ w:Double,_ h:Double,_ color:Color) {
        fill(Path(ellipseIn:CGRect(x:x-w/2,y:y-h/2,width:w,height:h)),with:.color(color))
    }
    func glow(_ x:Double,_ y:Double,_ r:Double,_ color:Color) {
        fill(Path(ellipseIn:CGRect(x:x-r,y:y-r,width:2*r,height:2*r)),
             with:.radialGradient(Gradient(colors:[color,color.opacity(0)]),center:CGPoint(x:x,y:y),startRadius:0,endRadius:r))
    }
    func brush(_ points:[Double],_ color:Color,_ width:Double = 0) {
        var p = Path()
        p.move(to:CGPoint(x:points[0],y:points[1]))
        for i in stride(from:2,to:points.count,by:2) { p.addLine(to:CGPoint(x:points[i],y:points[i+1])) }
        if width == 0 { fill(p,with:.color(color)) }
        else { stroke(p,with:.color(color),style:StrokeStyle(lineWidth:width,lineCap:.round,lineJoin:.round)) }
    }
    func lantern(_ x:Double,_ y:Double,_ scale:Double,_ tilt:Double,_ time:Double) {
        var g = self
        g.translateBy(x:x,y:y)
        g.scaleBy(x:scale,y:scale)
        g.rotate(by:.radians(tilt))
        g.glow(0,0,48+2*sin(time*3),.orange.opacity(0.53))
        g.glow(0,0,29,.red.opacity(0.66))
        g.brush([-7,-17,0,-23,7,-17],honey,1)
        for k in [-17.0,17] {
            g.brush([-7,k,7,k],ink,4)
            g.brush([-6,k,6,k],honey,1.3)
        }
        let body = Path(roundedRect:CGRect(x:-15,y:-16,width:30,height:32),cornerRadius:11)
        g.fill(body,with:.radialGradient(Gradient(colors:[.white,Color.yellow,.orange,Color(red:0.94,green:0.18,blue:0.04)]),center:CGPoint(x:0,y:3),startRadius:1,endRadius:20))
        g.stroke(body,with:.color(honey),lineWidth:0.8)
        for a in [-10.0,-5,5,10] {
            var rib = Path()
            rib.move(to:CGPoint(x:a*0.52,y:-16))
            rib.addQuadCurve(to:CGPoint(x:a*0.52,y:16),control:CGPoint(x:a*1.7,y:0))
            g.stroke(rib,with:.color(.red.opacity(0.43)),lineWidth:0.75)
        }
        g.translateBy(x:0,y:18)
        g.rotate(by:.radians(tilt*0.6+0.14*sin(time*3)))
        g.brush([0,0,0,9],honey,1)
        g.brush([0,5,-2,13,2,13],.orange)
        g.oval(0,4,3,3,pearl)
    }
    func roof(_ length:Double,_ color:Color) {
        brush([0,-18,length-46,-6,length-19,-5,length,-15,length-8,-2,length-26,7,0,12],color)
        brush([0,-18,length-46,-6,length-19,-5,length,-15],honey.opacity(0.72),1.6)
        brush([0,7,length-32,3,length-39,18,0,21],color)
        for x in stride(from:6.0,to:length-44,by:16) { brush([x,10,x,15],honey.opacity(0.68),5) }
    }
    func night(_ f:Flight,_ time:Double,_ hero:Bool) {
        let travel = hero ? 0 : f.height*10
        fill(Path(CGRect(x:0,y:0,width:390,height:410)),with:.linearGradient(
            Gradient(colors:[ink,Color(red:0.15,green:0.29,blue:0.4),Color(red:0.57,green:0.65,blue:0.68),Color(red:0.97,green:0.67,blue:0.44)]),
            startPoint:.zero,endPoint:CGPoint(x:0,y:410)))
        glow(296,80,100,pearl.opacity(0.26))
        oval(296,80,53,53,pearl.opacity(0.89))
        for i in 0..<58 {
            let a = Double(i)
            oval(Double(i*113%390),Double(i*i*31%205),1.6,1.6,pearl.opacity(0.45+0.25*sin(a+time)))
        }
        for i in 0..<12 {
            let x = Double(i*97%390)+10*sin(time*0.18+Double(i))
            oval(x,Double(77+i*47%230),Double(56+i*8),Double(2+i%5),pearl.opacity(0.15))
        }
        // Overlapping ink washes recede at three different speeds.
        for layer in 0..<3 {
            let l = Double(layer)
            let offset = (travel * [0.028,0.064,0.13][layer]).truncatingRemainder(dividingBy:410)
            for repeatIndex in -2...0 {
                let base = 204+l*72+offset+410*Double(repeatIndex)
                if base < -278 { continue }
                var ridge = [0.0,base+278]
                for i in 0...130 {
                    let x = Double(i*3)
                    let wave = 42*sin(x/53+l*3)+14*sin(x/19+l)+6*sin(x/7)+3*sin(x*7)
                    let y = base + wave - abs(x-195)*0.19
                    ridge += [x,y]
                    if layer == 2 && i%3 == 0 {
                        let h = 13+9*sin(x)
                        brush([x-6,y+6,x,y-h,x+6,y+6],ink.opacity(0.75))
                    }
                }
                ridge += [390,base+278]
                fill(Path { p in
                    p.move(to:CGPoint(x:0,y:base+278))
                    for i in stride(from:2,to:ridge.count,by:2) { p.addLine(to:CGPoint(x:ridge[i],y:ridge[i+1])) }
                },with:.linearGradient(Gradient(colors:[ink.opacity(0.42+l*0.26),ink.opacity(0)]),startPoint:CGPoint(x:0,y:base-35),endPoint:CGPoint(x:0,y:base+278)))
            }
        }
        if hero {
            for i in 0..<3 {
                var g = self
                g.translateBy(x:0,y:Double(272+i*42))
                g.roof(Double(75+i*24),ink)
            }
            var g = self
            g.translateBy(x:390,y:368)
            g.scaleBy(x:-1,y:1)
            g.roof(160,ink)
            for i in 0..<21 {
                let a = Double(i)
                let x = 195+sin(a*9.7+time*0.21)*109
                let y = 218+117*cos(a*13+time*0.26)
                glow(x,y,8,jade.opacity(0.45))
                oval(x,y,2.6,2.6,jade)
            }
            lantern(195,190+5*sin(time*1.7),3.2,0.085*sin(time*1.8),time)
            return
        }
        for i in f.visible {
            let y = f.row(i), x = f.pocket(i)
            glow(x,y,60,.orange.opacity(0.52))
            for j in 0..<3 {
                let v = y+42-(time*35+Double(j)*28).truncatingRemainder(dividingBy:84)
                brush([x-12,v,x,v-9,x+12,v],honey,3)
            }
            var g = self
            g.translateBy(x:f.left(i) ? 0 : 390,y:y)
            if !f.left(i) { g.scaleBy(x:-1,y:1) }
            let w = f.left(i) ? f.edge(i) : 390-f.edge(i)
            if i == f.cleared { g.opacity = 0.2 }
            switch i%3 {
            case 0: g.roof(w,ink)
            case 1:
                g.brush([0,-11,w*0.45,0,w*0.7,-7,w,-3,w*0.71,-3,w*0.44,9,0,14],ink)
                for j in 1...5 {
                    let b = w*Double(j)/6, d = j%2 == 0 ? 1.0 : -1.0
                    g.brush([b,1,b+12,13*d,b+31,16*d],ink,2)
                    g.oval(b+19,13*d,16,8,ink)
                    g.oval(b+11,10*d,5,5,honey)
                }
            default:
                for j in -1...1 {
                    let v = Double(j*12), end = w-abs(v)*2
                    g.brush([0,v,end,v],.white.opacity(0.8),2)
                    let u = (time*88+v+80).truncatingRemainder(dividingBy:end)
                    g.brush([u-11,v-4,u,v,u-11,v+4],.white,2.4)
                }
            }
            if i%3 == 0 && i != f.collected {
                let a = f.fly(i), b = y-105
                glow(a,b,29,jade)
                oval(a-5,b-4,8,6,.white)
                oval(a+5,b-4,8,6,.white)
                oval(a,b,10,13,jade)
                oval(a,b,5,7,.white)
            }
        }
        if f.shield > 0 {
            stroke(Path(ellipseIn:CGRect(x:f.x-31,y:254,width:62,height:62)),with:.color(jade),lineWidth:2.5)
        }
        lantern(f.x,285,1.1,f.angle,time)
    }
}
