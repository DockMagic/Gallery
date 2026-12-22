import SwiftUI

struct Seed {
    var n:UInt64
    mutating func roll(_ max:Double = 1) -> Double {
        n = n &* 6364136223846793005 &+ 1442695040888963407
        return max*Double(n>>32)/4294967296
    }
}

extension Press {
    func fan(_ color:Color) {
        let limbs:[[V]] = [
            [V(0,5),V(-2,-13),V(3,-24),V(1,-33),V(5,-43)],
            [V(1,-6),V(12,-12),V(14,-26),V(21,-34)],
            [V(13,-19),V(23,-22),V(25,-28)],
            [V(-1,-10),V(-13,-17),V(-12,-32),V(-17,-37)],
            [V(-13,-20),V(-20,-24),V(-23,-35)],
            [V(2,-25),V(-5,-30),V(-6,-40)]
        ]
        for (i,b) in limbs.enumerated() {
            line(b,color,i==0 ? 5:3.5)
            if let a = b.last { dot(a.x,a.y,2.8,pink) }
        }
    }
    func stone(_ r:Double) {
        var edge = [V]()
        for i in 0..<20 { edge.append(polar(Double(i)*tau/20,r+2*sin(Double(i)*17))) }
        cut(edge,night,2,teal)
        for i in -4...4 {
            let x = Double(i)*r/5
            let y = -sqrt(r*r-x*x)+5
            line([V(x,y),V(x-4,y+6),V(x-3,y+10)],sea,2)
        }
        for i in 0...4 {
            let y = Double(i)*3
            bow(V(-r/2,y),V(0,8+y),V(r/2,y-4),navy,1.5)
        }
    }
    func landscape(_ level:Int) {
        let c = Cove.route[level]
        var seed = Seed(n:UInt64(75+level))
        let water = Gradient(colors:[Color(ink:0x9fe4bc),Color(ink:0x38b3a3),Color(ink:0x147987),Color(ink:0x0a475a),navy])
        g.fill(Path(CGRect(x:0,y:0,width:648,height:320)),with:.linearGradient(water,startPoint:point(0,-6),endPoint:point(0,330)))
        for _ in 0..<27 {
            let x = seed.roll(840)
            let w = seed.roll(46)+2
            cut([V(x,0),V(x+w,0),V(x-158+w,270),V(x-185,270)],foam.opacity(0.025+seed.roll(0.055)))
        }
        // Receding shelves and far-off forests
        for j in 0...2 {
            let col = [teal.opacity(0.38),sea.opacity(0.5),navy.opacity(0.62)][j]
            var shelf = [V(0,320)]
            for i in 0...60 {
                let x = 10.8*Double(i)
                let y = 176+Double(j)*37+sin(x/57+Double(j)*5)*29+seed.roll(18)
                shelf.append(V(x,y))
                if i%5==0 {
                    for k in 0...3 {
                        let h = seed.roll(50)+12
                        let u = x+Double(k)*5
                        cut([V(u-5,y+11),V(u+4,y-h/2),V(u-3,y-h),V(u+9,y-h/2),V(u+5,y+14)],col)
                    }
                }
            }
            shelf.append(V(648,320))
            cut(shelf,col)
        }
        for _ in 0..<290 {
            let x = seed.roll(648), y = seed.roll(320)
            let r = seed.roll()
            oval(x,y,0.5+1.1*r,0.65,foam.opacity(0.12+0.38*r))
        }
        for anchor in [V(121,86),V(500,138)] {
            for _ in 0..<8 {
                let a = anchor+V(seed.roll(77),seed.roll(29))
                let z = at(a,0.45+seed.roll(0.6),-0.2)
                z.oval(0,0,6,2.3,sea.opacity(0.5))
                z.cut([V(-4,0),V(-10,3),V(-10,-3)],sea.opacity(0.5))
            }
        }
        for roof in [true,false] {
            let s = roof ? 1.0 : -1.0
            let limit = roof ? 0.0:320.0
            for strata in [2,1,0] {
                var border = [V(0,limit)]
                for i in 0...108 {
                    let x = Double(i)*6
                    let y = c.edge(roof,x)+s*(Double(strata)*9+seed.roll(6)-3)
                    border.append(V(x,y))
                }
                border.append(V(648,limit))
                cut(border,[night,sea,teal.opacity(0.67)][strata])
                if strata==0 { line(Array(border.dropFirst().dropLast()),navy,2) }
            }
            for _ in 0..<135 {
                let x = seed.roll(648)
                let h = seed.roll(35)
                let y = c.edge(roof,x) - s*h
                let l = seed.roll(12)+4
                let a = roof ? -6.0:6.0
                cut([V(x,y),V(x+2,y-s*4),V(x+a,y-s*l),V(x-1,y-s*3)],h<10 ? teal:sea.opacity(0.62))
            }
            for _ in 0..<65 {
                let x = seed.roll(648), y = c.edge(roof,x) - s*seed.roll(28)
                dot(x,y,seed.roll(2)+0.6,sea)
            }
        }
        for (v,r) in c.rocks { at(v).stone(r) }
        for (x,r,col) in [(34.0,1.22,redInk),(116.0,0.64,gold),(228.0,0.56,redInk),(367.0,0.87,redInk),(532.0,0.49,gold),(624.0,1.33,redInk)] {
            at(V(x,c.edge(false,x)+12),r,0.22*sin(x)).fan(col)
        }
        for _ in 0..<52 {
            let x = seed.roll(648)
            let y = c.edge(false,x)+seed.roll(19)
            let a = seed.roll(9)+3
            oval(x,y,a,a*0.64,navy,1.2,night)
            bow(V(x-a*0.7,y),V(x,y-a*0.68),V(x+a*0.57,y-a*0.4),teal,1)
        }
    }
    func kelp(_ c:Cove,_ t:Double) {
        for (i,x) in [7.0,18,78,96,185,253,332,391,412,498,561,601,637].enumerated() {
            let h = i==0 || i==12 ? 108.0 : 36+21*(1+sin(x))
            let sway = sin(t*1.13+x)*0.12+cos(x)*0.28
            let f = at(V(x,c.edge(false,x)+15),h/80,sway)
            let color = i%3==0 ? mint:Color(ink:0x37b594)
            f.bow(.zero,V(-9,-40),V(2,-72),color,2)
            for k in 0..<7 {
                let a = Double(k)
                let side = k%2==0 ? 1.0:-1.0
                let p = f.at(V(-4+a*0.4,-13-a*8),1-a*0.048,sin(t*1.5+a+x)*0.14,side)
                var leaf = Path()
                leaf.move(to:.zero)
                leaf.addCurve(to:point(15,-23),control1:point(14,-6),control2:point(16,-9))
                leaf.addQuadCurve(to:.zero,control:point(-1,-16))
                p.paint(leaf,color,1,navy)
                p.line([V(2,-4),V(10,-15)],sea,1.35)
            }
        }
    }
    func action(_ dive:Dive,_ t:Double) {
        let v = dive.state, c = v.cove
        kelp(c,t)
        for f in c.flows {
            let a = at(f.center,1,atan2(f.force.y,f.force.x))
            for j in -1...1 {
                let y = Double(j)*13
                let drift = sin(t*2+Double(j)*0.85)*6
                let l = 34-abs(y)
                a.bow(V(-l+drift,y+1),V(-10,y-6),V(l-7+drift,y),foam.opacity(0.53),1.7)
                a.line([V(l-14+drift,y-5),V(l-6+drift,y),V(l-15+drift,y+4)],foam.opacity(0.85),2)
            }
        }
        for i in c.pearls.indices where !v.has(i) {
            at(c.pearls[i]+V(0,2*sin(t*1.7+Double(i)))).pearl(t)
        }
        for i in c.jelly.indices {
            at(c.jellyAt(i,dive.time)).jelly(t+Double(i))
        }
        let guest = at(c.end+V(0,3*sin(t*1.3)),1.05,sin(t*1.8)*0.1)
        guest.friend(v.area,t)
        if !v.delivered {
            guest.cut([V(-5,-39),V(1,-30),V(5,-40)],paper,1.4)
            guest.at(V(0,-47),1.13).envelope()
        }
        for b in dive.bubbles {
            dot(b.pos.x,b.pos.y,2.2+1.6*cos(b.age*8),.clear,1.2,foam.opacity(max(0,1-b.age/1.1)))
        }
        if !dive.running && !dive.finished {
            for i in 0..<4 {
                let a = Double(i)
                let p = v.pos+V((-31-a*7)*dive.facing,-3-a*a*2+sin(t+a)*2)
                dot(p.x,p.y,2+cos(a*2),.clear,1.1,foam.opacity(0.8))
            }
        }
        let pose = at(v.pos,1.1,0.12*dive.velocity.y/155*dive.facing,dive.facing)
        if dive.immunity>0 {
            dot(v.x,v.y,31+2*sin(t*14),redInk.opacity(0.23),2,redInk)
        }
        if dive.sparkle>0 {
            for i in 0..<7 { shine(v.pos+polar(Double(i)*tau/7,44-16*dive.sparkle),6*dive.sparkle,paper) }
        }
        pose.wash(V(24,0),36,gold.opacity(0.6))
        pose.sub(t,!v.delivered)
        if c.dark {
            let r = v.radius
            let fog = Gradient(stops:[.init(color:.clear,location:0),.init(color:gold.opacity(0.11),location:0.77),.init(color:night,location:1)])
            g.fill(Path(CGRect(x:0,y:0,width:648,height:320)),with:.radialGradient(fog,center:pt(v.pos),startRadius:0,endRadius:r))
            let d = c.end-v.pos
            if length(d)>r-22 {
                let a = at(v.pos+unit(d)*(r-26),1,atan2(d.y,d.x))
                a.cut([V(-7,-7),V(9,0),V(-7,7),V(-3,0)],gold,1.6)
            }
        }
    }
}

struct Seabed:View,Equatable {
    let level:Int
    var body:some View {
        Canvas { ctx,_ in Press(g:ctx).landscape(level) }
    }
}
