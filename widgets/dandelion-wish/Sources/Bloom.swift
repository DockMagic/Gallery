import SwiftUI

func noise(_ i:Int) -> Double {
    let x = sin(Double(i)*47.37+3.8)*13927
    return x-floor(x)
}

struct Flight {
    var x = 0.0, y = 0.0, spin = 0.0, lift = 0.0, opacity = 1.0
    init(_ i:Int,_ age:Double,_ direction:Double) {
        let t = max(0,age-noise(i)*0.86)
        lift = min(1,t*1.8)
        let phase = noise(i+20)*6.28
        x = direction*t*(38+noise(i+40)*74) + 9*(sin(phase+t*2)-sin(phase))
        y = -t*(-12+noise(i+60)*76)+13*(cos(phase+t*1.7)-cos(phase))
        spin = t*(noise(i+80)-0.5)*2+0.26*sin(t*2.3)
        opacity = min(1,max(0,(5-t)*0.8))
    }
}

struct Bloom: View {
    var age: Double
    var tile = false
    var direction = 1.0

    var body: some View {
        Canvas { context,size in
            let unit = min(size.width/320,size.height/270)
            let w = size.width/unit, h = size.height/unit
            context.scaleBy(x:unit,y:unit)
            let gold = Color(red:0.88,green:0.53,blue:0.13)
            let leaf = Color(red:0.22,green:0.47,blue:0.39)
            func point(_ x:Double,_ y:Double)->CGPoint { CGPoint(x:x,y:y) }
            func dot(_ p:CGPoint,_ r:Double,_ color:Color) {
                context.fill(Path(ellipseIn:CGRect(x:p.x-r,y:p.y-r,width:r*2,height:r*2)),with:.color(color))
            }
            func curve(_ a:CGPoint,_ b:CGPoint,_ bend:CGPoint,_ color:Color,_ width:Double) {
                var path = Path()
                path.move(to:a)
                path.addQuadCurve(to:b,control:bend)
                context.stroke(path,with:.color(color),style:StrokeStyle(lineWidth:width,lineCap:.round))
            }
            let small = tile && min(size.width,size.height)<42
            let stroke = tile ? (small ? 8.5 : 4.0) : 1.15
            let flying = age < 6 && !tile
            let growth = flying ? 1 : sqrt(age/3600)
            let cx = w*(tile ? 0.46 : 0.43)
            let height = flying ? min(1,max(0,(4-age)/2)) : growth
            let cy = h - (h*0.56)*(0.53+0.47*height)
            let radius = (tile ? 91.0 : 87.0)*(0.22+0.78*growth)
            let foot = point(w*0.55,h-(tile ? 20 : 6))
            if !tile {
                let sun = point(w*0.84,h*0.2)
                dot(sun,36,.white.opacity(0.23))
                dot(sun,29,Color(red:1,green:0.91,blue:0.69))
                dot(sun,27,Color(red:1,green:0.94,blue:0.77))
                for i in 0..<44 {
                    dot(point(6+noise(i)*(w-12),6+noise(i+43)*(h-12)),0.8+noise(i+6)*1.5,.white.opacity(0.78))
                }
                for i in 0..<74 {
                    let x = 14+noise(i+22)*(w-28)
                    let tip = point(x+20*noise(i)-10,h-10-(14+45*abs(x/w-0.5)*2)*noise(i+11))
                    curve(point(x,h-5),tip,point(x,tip.y+8),leaf.opacity(0.28+noise(i)*0.32),1)
                    if i%3 == 0 {
                        for j in 0..<5 {
                            let a = Double(j)*1.257
                            dot(point(tip.x+cos(a)*3,tip.y+sin(a)*3),2.3,.white)
                        }
                        dot(tip,1.8,gold)
                    }
                }
            }
            let center = point(cx,cy)
            let bend = point(cx-5,cy+(h-cy)*0.6)
            curve(foot,center,bend,ink,stroke*1.5+3)
            curve(foot,center,bend,leaf,stroke*0.7+2)
            for sign in [-1.0,1.0] {
                let base = point(foot.x-6,foot.y-12)
                let tip = point(base.x+sign*65,h-(sign>0 ? (tile ? 56 : 70) : 44))
                var blade = Path()
                blade.move(to:base)
                blade.addQuadCurve(to:tip,control:point(base.x+sign*16,tip.y))
                blade.addQuadCurve(to:base,control:point(tip.x-sign*16,base.y))
                context.fill(blade,with:.color(leaf))
                curve(base,tip,point(base.x+sign*33,(tip.y+base.y)*0.5-4),ink.opacity(0.7),stroke)
            }
            dot(center,tile ? 24 : 13,ink)
            dot(center,tile ? 17 : 11,gold)
            func seed(_ root:CGPoint,_ angle:Double,_ length:Double,_ width:Double,_ alpha:Double) {
                func local(_ x:Double,_ y:Double)->CGPoint {
                    point(root.x+x*cos(angle)-y*sin(angle),root.y+x*sin(angle)+y*cos(angle))
                }
                let head = local(length,0)
                curve(root,head,local(length*0.5,2),ink.opacity(alpha),stroke)
                curve(root,local(length*0.16,0),local(length*0.08,1),ink.opacity(alpha),stroke*2.6)
                let n = small ? 1 : tile ? 2 : 5
                var fan = Path()
                for j in -n...n {
                    let f = Double(j)/Double(n)
                    let end = local(length+width*(0.78-0.53*f*f),width*f)
                    fan.move(to:head)
                    fan.addQuadCurve(to:end,control:local(length+width*0.17,width*f*0.72))
                    if !tile && j%2 == 0 { dot(end,1.45,.white.opacity(alpha)) }
                }
                context.stroke(fan,with:.color(ink.opacity(alpha*0.83)),lineWidth:stroke*0.82)
                dot(head,stroke*1.35,ink.opacity(alpha))
            }
            let count = tile ? (small ? 9 : 15) : 48
            for i in 0..<count {
                let a = Double(i)*(tile ? 6.283185/Double(count) : 2.399963)+noise(i)*0.09
                let inner = !tile && i>=29
                let r = radius*((inner ? 0.48 : 0.83)+noise(i+5)*0.13)
                let offset = min(r*0.6,tile ? 19.0 : 11.0)
                let move = Flight(i,flying ? age : 0,direction)
                let root = point(cx+offset*cos(a)+move.x,(flying ? h*0.44 : cy)+offset*sin(a)+move.y)
                let edge = min(min(root.x,w-root.x),min(root.y,h-root.y))
                let fade = flying ? min(1,max(0,(edge-28)/40)) : 1
                let alpha = fade*move.opacity*(inner ? 0.66 : 1)
                let span = tile ? (small ? 26.0 : 17.0) : inner ? 10.0 : 13.0
                let length = (r-offset)*(1-0.64*move.lift)
                if alpha > 0 { seed(root,a+move.spin,length,span*growth,alpha) }
            }
            if !tile && !flying {
                for (x,y,a,l) in [(0.71,0.39,-0.84,34.0),(0.84,0.57,-1.26,26.0),(0.66,0.19,-1.02,23.0)] {
                    seed(point(w*x,h*y),a,l,l*0.43,0.85)
                }
            }
        }.clipped()
    }
}
