import SwiftUI

let ink = Color(rgb:0x163e56)
let paper = Color(rgb:0xfffaeb)
let red = Color(rgb:0xcb4435)
extension Color {
    init(rgb:Int) {
        self.init(red:Double(rgb>>16)/255,green:Double((rgb>>8)&255)/255,blue:Double(rgb&255)/255)
    }
}
extension GraphicsContext {
    func patch(_ color:Color,_ points: [Double]) {
        var p = Path()
        p.move(to:.init(x:points[0],y:points[1]))
        for i in stride(from:2,to:points.count,by:2) {
            p.addLine(to:.init(x:points[i],y:points[i+1]))
        }
        p.closeSubpath()
        fill(p,with:.color(color))
    }
    func oval(_ color:Color,_ x:Double,_ y:Double,_ w:Double,_ h:Double) {
        fill(Path(ellipseIn:CGRect(x:x-w/2,y:y-h/2,width:w,height:h)),with:.color(color))
    }
    func boat(_ x:Double,_ y:Double,_ width:Double,_ index:Int,_ t:Double,_ tilt:Double,_ tile:Bool = false) {
        var g = self
        g.translateBy(x:x,y:y)
        g.scaleBy(x:width/100,y:width/100)
        for i in 0..<3 {
            let u = (t*0.66+Double(i)/3).truncatingRemainder(dividingBy:1)
            let w = (tile ? 68 : 62)+u*(tile ? 50 : 116)
            let h = 10+u*(tile ? 20 : 52)
            let center = 22-u*(tile ? 0 : 42)
            let rect = CGRect(x:-w/2,y:center-h/2,width:w,height:h)
            if tile { g.fill(Path(ellipseIn:rect),with:.color(Color(rgb:0x309bea).opacity(0.42))) }
            g.stroke(Path(ellipseIn:rect),with:.color(Color.white.opacity(0.92*(1-u))),lineWidth:tile ? 4 : 2)
        }
        g.oval(ink.opacity(0.27),2,22,82,11)
        g.translateBy(x:0,y:sin(t*3)*2)
        g.rotate(by:.degrees(sin(t*2)*3+tilt))
        let base = Color(rgb:[0xf8533c,0xffbb26,0x8053bc][index])
        let shade = Color(rgb:[0xb62b2c,0xd37418,0x483687][index])
        g.patch(shade,[-50,-9,0,-16,50,-9,0,20])
        g.patch(paper,[-32,8,2,-38,32,8])
        g.patch(Color(rgb:0xc4deeb),[2,-38,5,10,32,8])
        for i in 0..<4 {
            let r = Double(i)*5
            g.patch(Color.blue.opacity(0.34),[-6-r,-28+r,8+r,-28+r,9+r,-27+r,-7-r,-27+r])
        }
        g.patch(base,[-50,-9,0,6,50,-9,30,22,-29,22])
        g.patch(shade,[-50,-9,0,6,-29,22])
        g.patch(.white.opacity(0.32),[0,6,50,-9,30,22])
        g.patch(.white.opacity(0.65),[-50,-9,0,5,50,-9,0,8])
    }
    func pad(_ x:Double,_ y:Double,_ scale:Double,_ bloom:Bool) {
        var g = self
        g.translateBy(x:x,y:y)
        g.scaleBy(x:scale,y:scale)
        g.oval(ink.opacity(0.18),0,4,39,28)
        g.oval(Color(rgb:0x317f67),0,0,36,26)
        g.patch(Color(rgb:0x8bb64c),[-18,0,-11,-10,5,-13,15,-7,1,0,18,-1,13,7,0,11,-13,8])
        g.patch(Color(rgb:0xc1d969),[-18,0,-11,-10,5,-13,0,0])
        if bloom {
            g.patch(Color(rgb:0xff9f9e),[-9,-5,-3,-6,1,-15,6,-7,11,-6,2,1])
            g.patch(paper,[-8,-10,0,-6,7,-11,3,-2,-3,-3])
            g.oval(.orange,0,-5,4,3)
        }
    }
}

struct Stream: View {
    let race: Race
    let t: Double
    var body: some View {
        Canvas { g,s in render(&g,s) }.clipShape(RoundedRectangle(cornerRadius:16))
    }
    func render(_ g:inout GraphicsContext,_ s:CGSize) {
            let w = Double(s.width), h = Double(s.height)
            let origin = h*0.32
            func center(_ d:Double)->Double { w*(0.5+race.bend(d)) }
            func y(_ d:Double)->Double { origin+d-race.distance }
            let water = [0x4aadd2,0x459ab7,0x457fc0][race.course]
            g.fill(Path(CGRect(origin:.zero,size:s)),with:.linearGradient(Gradient(colors:[Color(rgb:water),Color(rgb:0x98deda),Color(rgb:water)]),startPoint:.zero,endPoint:.init(x:w,y:h)))
            for i in 0..<145 {
                let a = Double(i)
                let x = w*(0.5+0.5*sin(74.3*a))
                let v = (a*73.1+3000-race.distance).truncatingRemainder(dividingBy:h+100)-50
                if i<65 {
                    g.oval(i%3 == 0 ? ink.opacity(0.035) : .white.opacity(0.053),x,v,98+60*cos(a),68)
                } else {
                    g.oval(.white.opacity(0.37),x+3*sin(t+a),v,10+8*sin(a),1.6)
                }
            }
            for side in [-1.0,1.0] {
                for layer in 0...3 {
                    var points = [w*(1+side)/2,-10.0]
                    for j in stride(from:-10.0,through:h+20,by:6) {
                        let d = j-origin+race.distance
                        let edge = w*0.34+sin(d*0.09)*3+sin(d*0.41)*1.6
                        points += [center(d)+side*(edge+Double(layer)*5),j]
                    }
                    points += [w*(1+side)/2,h+20]
                    g.patch([ink.opacity(0.12),.white.opacity(0.63),Color(rgb:0xe9dcb4),Color(rgb:0xc6d79a)][layer],points)
                }
                // Faint notebook ruling on the grassy cutouts.
                for row in 0..<145 {
                    let d = Double(row)*19-200
                    let v = y(d)
                    guard v >= 0 && v <= h else { continue }
                    let end = center(d)+side*(w*0.34+22)
                    let start = w*(1+side)/2
                    g.patch(ink.opacity(0.11),[start,v,end,v,end,v+0.8,start,v+0.8])
                }
                for i in 0..<66 {
                    let d = Double(i)*43-200+side*13
                    if y(d) < -40 || y(d)>h+40 { continue }
                    let x = center(d)+side*(w*0.34+20)
                    var b = g
                    b.translateBy(x:x,y:y(d))
                    b.scaleBy(x:side,y:1)
                    for k in 0..<6 {
                        let a = Double(k)*0.87 + sin(d)*0.37
                        let r = 19+10*cos(d+a)
                        b.rotate(by:.radians(0.96))
                        b.patch(Color(rgb:[0x4a946c,0x94bb56,0x6ca767][k%3]),[0,0,-5,-r*0.52,1,-r,5,-r*0.48])
                        b.patch(.white.opacity(0.28),[0,0,1,-r,5,-r*0.48])
                    }
                    if i%3 == 0 { b.pad(-24,9,0.61,true) }
                    if i%2 == 0 {
                        for _ in 0..<5 {
                            b.rotate(by:.degrees(72))
                            b.oval(paper,0,5,5,9)
                        }
                        b.oval(.orange,0,0,6,6)
                    }
                }
            }
            for (d,l) in race.pads where y(d) > -22 && y(d)<h+22 {
                g.pad(center(d)+l*w*0.49,y(d),1,true)
            }
            if y(race.length)<h+14 {
                for k in 0..<28 {
                    for row in 0...1 {
                        let unit = w*0.60/28
                        let x = center(race.length)+Double(k-14)*unit
                        let top = y(race.length)+Double(row-1)*7
                        g.fill(Path(CGRect(x:x,y:top,width:unit+0.3,height:7)),with:.color((k+row)%2==0 ? ink : paper))
                    }
                }
            }
            for i in [1,2,0] {
                let d = i == 0 ? race.distance : min(race.length,race.rival(i))
                let lane = i == 0 ? race.lane : (i == 1 ? -0.51 : 0.51)+0.012*sin(t)
                let tilt = i == 0 ? (race.target-lane)*28-race.boost*0.13 : 6*sin(t*3+Double(i))
                g.boat(center(d)+lane*w*0.49,y(d),i == 0 ? 60 : 46,i,t+Double(i),tilt)
            }
    }
}
