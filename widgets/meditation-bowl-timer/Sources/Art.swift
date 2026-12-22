import SwiftUI
import DockMagicKit

func pigment(_ n: Int) -> Color {
    Color(red:Double(n>>16)/255,green:Double((n>>8)&255)/255,blue:Double(n&255)/255)
}
let honey = pigment(0xffcc82), cream = pigment(0xfff1da), sand = pigment(0xcebaab)

struct Altar: View {
    let fraction: Double
    let small: Bool
    var body: some View {
        Canvas { g,s in
            let k = min(s.width/220,s.height/144)
            g.translateBy(x:(s.width-220*k)/2,y:(s.height-144*k)/2)
            g.scaleBy(x:k,y:k)
            func oval(_ x:Double,_ y:Double,_ w:Double,_ h:Double)->Path {
                Path(ellipseIn:CGRect(x:x-w/2,y:y-h/2,width:w,height:h))
            }
            func grad(_ colors:[Int],_ x:Double,_ y:Double,_ a:Double,_ b:Double)->GraphicsContext.Shading {
                .linearGradient(Gradient(colors:colors.map(pigment)),startPoint:CGPoint(x:x,y:y),endPoint:CGPoint(x:a,y:b))
            }
            func line(_ x:Double,_ y:Double,_ a:Double,_ b:Double,_ w:Double,_ color:Color) {
                var path = Path()
                path.move(to:.init(x:x,y:y)); path.addLine(to:.init(x:a,y:b))
                g.stroke(path,with:.color(color),style:.init(lineWidth:w,lineCap:.round))
            }
            let mat = oval(110,111,212,56)
            g.fill(mat,with:grad([0x754635,0xca8952,0x75432c],4,110,216,110))
            g.drawLayer { m in
                m.clip(to:mat)
                for i in 0..<11 {
                    let ring = oval(110,110,210-Double(i)*19,53-Double(i)*4.8)
                    m.stroke(ring,with:.color(pigment(0x49211b)),lineWidth:1.6)
                    m.stroke(ring,with:.color(honey.opacity(0.8)),style:.init(lineWidth:2,dash:[2,1.6]))
                }
            }
            g.fill(oval(93,110,137,28),with:.color(.black.opacity(0.57)))
            // Lacquer handle and wrapped head
            line(94,77,151,12,14,pigment(0x71311c))
            line(93,74,149,11,7,pigment(0xe38f48))
            line(92,72,146,11,2,cream.opacity(0.7))
            line(115,53,130,36,21,pigment(0x933b29))
            for i in 0...4 {
                let a = Double(i)*3.5
                line(108+a,47-a*1.14,122+a,59-a*1.14,2,honey)
            }
            var shell = Path()
            shell.move(to:.init(x:17,y:53))
            shell.addCurve(to:.init(x:89,y:116),control1:.init(x:14,y:96),control2:.init(x:49,y:116))
            shell.addCurve(to:.init(x:161,y:53),control1:.init(x:129,y:116),control2:.init(x:164,y:96))
            shell.closeSubpath()
            g.fill(shell,with:grad([0x793910,0xfbb44e,0xffe79d,0xd18a30,0x9d4c1a,0x592714,0xbd7430],16,66,162,76))
            g.drawLayer { b in
                b.clip(to:shell)
                for i in 0..<(small ? 60 : 310) {
                    let x = Double((i*73+i*i*11)%149)+15, y = Double((i*97+i/3+i*i*3)%65)+54
                    b.fill(oval(x,y,small ? 10 : 6,small ? 6 : 4),with:.color((i%2==0 ? cream : .black).opacity(0.18)))
                }
                b.fill(shell,with:.linearGradient(Gradient(colors:[.clear,pigment(0x391507).opacity(0.8)]),startPoint:.init(x:80,y:88),endPoint:.init(x:80,y:117)))
                for y in [60.0,64,94,98] {
                    b.stroke(oval(89,y,146,33),with:.color(pigment(0x522208).opacity(0.8)),lineWidth:2)
                    b.stroke(oval(89,y+1.6,146,33),with:.color(honey),lineWidth:1)
                }
            }
            g.fill(oval(89,53,144,32),with:grad([0x431c0c,0x804011,0xffba43],89,40,89,69))
            g.stroke(oval(89,53,144,32),with:grad([0xf4a53e,0xfff6b4,0xf7aa35],17,53,161,53),lineWidth:4)
            for angle in [-1.05,-0.55,0,0.55,1.05] {
                g.drawLayer { l in
                    l.translateBy(x:90,y:104); l.rotate(by:.radians(angle))
                    var leaf = Path()
                    leaf.move(to:.zero)
                    leaf.addQuadCurve(to:.init(x:0,y:-19),control:.init(x:-9,y:-10))
                    leaf.addQuadCurve(to:.zero,control:.init(x:9,y:-10))
                    l.stroke(leaf,with:.color(cream),lineWidth:1.5)
                }
            }
            let tip = 39 + 61*fraction
            line(178,110,178+(110-tip)*0.24,tip,small ? 5 : 3,pigment(0xd09057))
            g.fill(oval(178+(110-tip)*0.24,tip,7,7),with:.color(pigment(0xff6438)))
            g.fill(oval(178+(110-tip)*0.24,tip,4,4),with:.color(cream))
            g.fill(oval(178,110,26,12),with:grad([0xa0bfaf,0x416e63,0x182f30],173,104,179,116))
        }
    }
}

struct Air: View {
    let fraction: Double
    let phase: Double
    let age: Double
    var body: some View {
        Canvas { g,s in
            let k = min(s.width/220,s.height/144)
            g.translateBy(x:(s.width-220*k)/2,y:(s.height-144*k)/2)
            g.scaleBy(x:k,y:k)
            let y = 39+61*fraction, x = 178+(110-y)*0.24
            var curl = Path()
            for i in 0...42 {
                let f = Double(i)/42
                let a = x + (4+7*f)*sin(f*8-phase)*min(1,5*f)
                let point = CGPoint(x:a,y:y-4-f*(32+30*fraction))
                if i == 0 { curl.move(to:point) } else { curl.addLine(to:point) }
            }
            g.stroke(curl,with:.linearGradient(Gradient(colors:[cream,.clear]),startPoint:.init(x:x,y:y),endPoint:.init(x:x,y:0)),lineWidth:max(1.6,0.8/k))
            for i in 0...2 {
                let t = (age-Double(i)*0.55)/2.7
                if (0...1).contains(t) {
                    let r = 45+42*t, h = 10+23*t
                    let rect = CGRect(x:89-r,y:53-h-18*t,width:2*r,height:2*h)
                    g.stroke(Path(ellipseIn:rect),with:.color(cream.opacity(0.86*(1-t))),lineWidth:max(1.6,1/k))
                }
            }
        }
    }
}
