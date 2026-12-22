import SwiftUI

func ink(_ n:Int) -> Color {
    Color(red: Double(n>>16)/255, green: Double(n>>8 & 255)/255, blue: Double(n & 255)/255)
}
let cream = ink(0xffe7ac), gold = ink(0xd5a356), dark = ink(0x130f0c)
let metal = LinearGradient(colors:[cream,gold,ink(0x98602b),gold],startPoint:.topLeading,endPoint:.bottomTrailing)
let shell = LinearGradient(colors:[ink(0x513227),ink(0x231512),ink(0x392019)],startPoint:.top,endPoint:.bottom)

func port(_ i:Int,_ right:Bool) -> CGPoint { CGPoint(x:right ? 282:138,y:38+56*i) }
func row(_ p:CGPoint,_ right:Bool) -> Int? {
    (0..<5).first {
        abs(p.y-port($0,right).y) <= 27 && (right ? 247...416 : 4...173).contains(p.x)
    }
}

func lamp(_ g: inout GraphicsContext,_ p:CGPoint,_ r:CGFloat,_ lit:Bool,_ red:Bool = false,_ small:Bool = false) {
    let tint = red ? ink(0xff3921) : ink(0xffae19)
    func disc(_ radius:CGFloat,_ colors:[Color]) {
        let rect = CGRect(x:p.x-radius,y:p.y-radius,width:2*radius,height:2*radius)
        g.fill(Path(ellipseIn:rect),with:.radialGradient(Gradient(colors:colors),center:p,startRadius:0,endRadius:radius))
    }
    if lit { disc(r*(small ? 1.55:2.5),[tint,tint.opacity(0)]) }
    disc(r,[gold,gold,cream,ink(0x74421b)])
    disc(r*0.78,lit ? [.white,red ? .pink:cream,tint] : [ink(0x96634a),ink(0x592f1c),dark])
    disc(r*0.24,[.white.opacity(0.6),.clear])
}

struct Panel: View {
    let game: Exchange
    let finger: CGPoint
    let swing: CGFloat
    let still: Bool
    var body: some View {
        Canvas { g,size in
            let demo = game.phase == .ready
            func circle(_ p:CGPoint,_ r:CGFloat) -> Path {
                Path(ellipseIn:CGRect(x:p.x-r,y:p.y-r,width:r*2,height:r*2))
            }
            func wire(_ a:CGPoint,_ b:CGPoint,_ color:Color,_ sway:CGFloat) {
                let low = min(292,max(a.y,b.y)+34+sway*0.48)
                var path = Path()
                path.move(to:a)
                path.addCurve(to:b,control1:CGPoint(x:a.x+sway,y:low),control2:CGPoint(x:b.x+sway,y:low))
                g.stroke(path,with:.color(.black.opacity(0.65)),lineWidth:10)
                g.stroke(path,with:.color(color),lineWidth:7)
                g.stroke(path,with:.color(cream.opacity(0.44)),style:StrokeStyle(lineWidth:5,dash:[1.6,3.4]))
                for p in [a,b] {
                    g.fill(circle(p,11),with:.color(dark))
                    g.fill(circle(p,9),with:.linearGradient(Gradient(colors:[cream,gold,ink(0x70451b)]),startPoint:CGPoint(x:p.x,y:p.y-9),endPoint:CGPoint(x:p.x,y:p.y+9)))
                    g.fill(circle(p,5),with:.color(color))
                }
            }
            for side in [false,true] {
                let box = CGRect(x:side ? 253:1,y:1,width:166,height:298)
                let frame = Path(roundedRect:box,cornerRadius:12)
                g.fill(frame,with:.linearGradient(Gradient(colors:[ink(0x27403a),ink(0x111f1e)]),startPoint:box.origin,endPoint:CGPoint(x:box.maxX,y:box.maxY)))
                g.stroke(frame,with:.color(gold.opacity(0.75)),lineWidth:1.5)
                for i in 0..<5 {
                    let line = side ? game.order[i]:i
                    let jack = port(i,side)
                    let bulb = CGPoint(x:side ? 329:91,y:jack.y)
                    let badge = CGPoint(x:side ? 380:40,y:jack.y)
                    let call = game.calls.first { $0.line == line }
                    let lost = game.missed[line]
                    let active = call != nil || (demo && line == 1)
                    let urgent = (call?.end ?? .infinity)-game.time < 1
                    g.fill(circle(badge,19),with:.color(active ? cream:ink(0xc4ae83)))
                    g.stroke(circle(badge,21),with:.color(gold.opacity(0.5)),lineWidth:1)
                    let icon = ["star.fill","moon.fill","suit.diamond.fill","heart.fill","suit.club.fill"][line]
                    g.draw(Text(Image(systemName:icon)).font(.system(size:20)).foregroundColor(dark),at:badge)
                    lamp(&g,bulb,12,active,urgent)
                    if let call {
                        let arc = circle(bulb,17).trimmedPath(from:0,to:(call.end-game.time)/call.duration)
                        g.stroke(arc,with:.color(urgent ? .red:cream),lineWidth:2.5)
                    }
                    g.fill(circle(jack,16),with:.linearGradient(Gradient(colors:[cream,gold,ink(0x6b3a18),gold]),startPoint:CGPoint(x:jack.x,y:jack.y-16),endPoint:CGPoint(x:jack.x,y:jack.y+16)))
                    g.fill(circle(jack,11),with:.color(.black))
                    g.stroke(circle(jack,8),with:.color(ink(0x45372a)),lineWidth:2)
                    if let lost {
                        let f = (game.time-lost)*2
                        for k in 0..<9 {
                            let angle = Double(k)*2.4
                            let d = still ? 13:10+12*f
                            g.fill(circle(CGPoint(x:bulb.x+d*cos(angle),y:bulb.y+d*sin(angle)),2-f),with:.color(.orange.opacity(1-f)))
                        }
                    }
                }
            }
            if demo { wire(port(2,false),port(0,true),ink(0x288d83),0) }
            for (line,start) in game.effects {
                let b = port(game.order.firstIndex(of:line)!,true)
                let f = (game.time-start)/0.54
                g.opacity = still ? 1:min(1,(1-f)*3)
                wire(port(line,false),b,ink(0x26877a),still ? 0:12*sin(f*8)*(1-f))
                if f < 0.55 {
                    lamp(&g,b,still ? 6:10-11*f,true)
                    g.stroke(circle(b,still ? 14:12+20*f),with:.color(cream.opacity(1-f*1.8)),lineWidth:2)
                }
                g.opacity = 1
            }
            if let i = game.held {
                wire(port(i,false),finger,ink(0xc34c29),still ? 0:swing)
            }
        }.frame(width:420,height:300)
    }
}
