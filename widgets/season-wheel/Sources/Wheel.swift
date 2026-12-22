import SwiftUI
import DockMagicKit

extension Color {
    init(paint n:Int) {
        self.init(red:Double(n>>16)/255,green:Double((n>>8)&255)/255,blue:Double(n&255)/255)
    }
}
let bark = Color(paint:0x50291e), ivory = Color(paint:0xffefc6)
let paints = [0x34785d,0xe8a032,0xb84726,0x316987].map(Color.init(paint:))

struct Ring:View {
    let solar:Solar
    var body:some View {
        Canvas { g,s in
            let size = min(s.width,s.height)
            g.translateBy(x:s.width/2,y:s.height/2)
            g.scaleBy(x:size/100,y:size/100)
            func disk(_ r:Double,_ c:Color) {
                g.fill(Path(ellipseIn:CGRect(x:-r,y:-r,width:2*r,height:2*r)),with:.color(c))
            }
            disk(48,bark)
            disk(46.6,Color(paint:0xeab36e))
            disk(45,bark)
            for i in 0..<4 {
                var h = g
                h.rotate(by:.degrees(Double(i)*90+45))
                var p = Path()
                p.move(to:.zero)
                p.addArc(center:.zero,radius:44,startAngle:.degrees(-134),endAngle:.degrees(-46),clockwise:false)
                h.fill(p,with:.color(paints[i]))
                if size >= 32 {
                    let ink = i == 1 ? bark : ivory
                    func oval(_ x:Double,_ y:Double,_ w:Double,_ a:Double,_ c:Color) {
                        h.fill(Path(ellipseIn:CGRect(x:x-w/2,y:y-a/2,width:w,height:a)),with:.color(c))
                    }
                    for sign in [-1.0,1.0] {
                        for j in 0..<3 {
                            var sprig = h
                            sprig.rotate(by:.degrees(sign*(19+Double(j)*8)))
                            sprig.translateBy(x:0,y:-37)
                            sprig.rotate(by:.degrees(40*sign))
                            sprig.fill(Path(ellipseIn:CGRect(x:-1.2,y:-2.7,width:2.4,height:5.4)),with:.color(ink.opacity(0.83)))
                        }
                    }
                    h.translateBy(x:0,y:-36.7)
                    switch i {
                    case 0:
                        for _ in 0..<5 {
                            oval(0,-3.1,4.7,6,Color(paint:0xffc9b9))
                            h.rotate(by:.degrees(72))
                        }
                        oval(0,0,4,4,ivory)
                    case 1:
                        for _ in 0..<8 {
                            oval(0,-5.1,1.2,2.6,ink)
                            h.rotate(by:.degrees(45))
                        }
                        oval(0,0,7,7,ivory)
                    case 2:
                        h.rotate(by:.degrees(-40))
                        oval(0,-1,7.5,11,ivory)
                        h.fill(Path(CGRect(x:-0.55,y:-4,width:1.1,height:10)),with:.color(paints[2]))
                    default:
                        for _ in 0..<6 {
                            var snow = Path()
                            snow.move(to:.zero)
                            snow.addLine(to:CGPoint(x:0,y:-6))
                            snow.move(to:CGPoint(x:-1.8,y:-4.8))
                            snow.addLine(to:CGPoint(x:0,y:-3))
                            snow.addLine(to:CGPoint(x:1.8,y:-4.8))
                            h.stroke(snow,with:.color(ivory),lineWidth:1.2)
                            h.rotate(by:.degrees(60))
                        }
                    }
                }
            }
            disk(29.5,bark)
            disk(28,ivory)
            if size > 80 {
                for i in -9...9 {
                    let y = Double(i)*2.8
                    let x = sqrt(740-y*y)
                    var grain = Path()
                    grain.move(to:CGPoint(x:-x,y:y))
                    grain.addQuadCurve(to:CGPoint(x:x,y:y),control:CGPoint(x:1,y:y+sin(y)*3))
                    g.stroke(grain,with:.color(bark.opacity(0.09)),lineWidth:0.6)
                }
            }
            g.rotate(by:.degrees((Double(solar.season)+solar.fraction)*90))
            g.translateBy(x:0,y:size < 46 ? -41 : -44)
            disk(size < 46 ? 8:6,bark)
            disk(size < 46 ? 6:4.5,.white)
            disk(2.5,Color(paint:0xcc3519))
        }
    }
}

struct Tree:View {
    let solar:Solar
    let time:Double
    var body:some View {
        Canvas { g,s in
            let size = min(s.width,s.height)
            g.translateBy(x:s.width/2,y:s.height/2)
            g.scaleBy(x:size/100,y:size/100)
            let q = solar.season, f = solar.fraction
            func branch(_ x:Double,_ y:Double,_ a:Double,_ b:Double,_ w:Double) {
                var p = Path()
                p.move(to:CGPoint(x:x,y:y))
                p.addLine(to:CGPoint(x:a,y:b))
                g.stroke(p,with:.color(bark),style:StrokeStyle(lineWidth:w,lineCap:.round))
            }
            branch(-10,18,10,18,3)
            branch(0,17,0,-12,4)
            for side in [-1.0,1.0] {
                branch(0,8,side*13,-3,3)
                branch(side*8,1,side*8,-11,2)
                branch(0,-5,side*9,-14,2)
                branch(side*12,-2,side*18,-2,2)
            }
            let leaves:[(Double,Double)] = [(0,-17),(-9,-14),(9,-14),(-16,-8),(16,-8),(-18,1),(18,1),(-10,6),(10,6),(-6,-5),(6,-5),(0,1),(-2,-10),(13,-3),(-13,-3)]
            for (i,xy) in leaves.enumerated() {
                let rank = Double(i*7%15)/15
                let phase = time/10+rank
                let t = phase-floor(phase)
                var x = xy.0, y = xy.1
                var r = 5.5
                var paint = [0x266147,0x639534,0x95af41][i%3]
                if q == 0 {
                    r *= min(1,max(0,(f*1.3-rank)*4+0.46*sin(phase*6.28)))
                    if f < 0.48+rank*0.35 { paint = i%2 == 0 ? 0xdc5962:0xf78a7c }
                } else if q == 2 {
                    paint = [0xb53620,0xe5631f,0xf4ab22][i%3]
                    if rank+0.10 < f { continue }
                    if rank <= f {
                        y += (18-y)*t*t
                        x += 3*sin(t*6.28)
                        r *= min(1,t*10,(1-t)*9)*0.72
                    }
                } else if q == 3 {
                    if i%3 != 0 { continue }
                    paint = 0x92c6d6
                    r = 2.6
                    y += 6*t
                    r *= min(1,t*8,(1-t)*8)
                }
                var h = g
                h.translateBy(x:x,y:y)
                h.rotate(by:.degrees(x*3+9*sin(phase*6.28)))
                h.fill(Path(ellipseIn:CGRect(x:-r*0.79,y:-r,width:r*1.58,height:2*r)),with:.color(Color(paint:paint)))
                if size > 48 {
                    h.fill(Path(ellipseIn:CGRect(x:-0.55,y:-r*0.6,width:1.1,height:r)),with:.color(ivory.opacity(0.7)))
                }
            }
        }
    }
}
