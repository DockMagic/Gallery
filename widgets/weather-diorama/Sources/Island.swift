import SwiftUI
import DockMagicKit

typealias Point = CGPoint
func tint(_ a:Int, _ b:Int, _ f:Double) -> Int {
    var c = 0
    for s in [0,8,16] {
        let u = Double((a >> s)&255), v = Double((b >> s)&255)
        c |= max(0,min(255,Int(u + (v-u)*f))) << s
    }
    return c
}
func ink(_ rgb:Int) -> Color {
    Color(red:Double(rgb>>16)/255,green:Double((rgb>>8)&255)/255,blue:Double(rgb&255)/255)
}

// One interpolated state drives the lighting, material colours, snow and particles.
struct Climate: VectorArithmetic {
    var v = SIMD8<Double>(repeating:0)
    static let zero = Climate()
    static func + (a:Self,b:Self)->Self { Self(v:a.v+b.v) }
    static func - (a:Self,b:Self)->Self { Self(v:a.v-b.v) }
    var magnitudeSquared:Double { (v*v).sum() }
    mutating func scale(by rhs:Double) { v *= rhs }
    var rotation:Double { v[0] }
    var dark:Double { v[1] }
    var cloud:Double { v[2] }
    var rain:Double { v[3] }
    var flakes:Double { v[4] }
    var cover:Double { v[5] }
    var wind:Double { v[6] }
    var dusk:Double { v[7] }
    static func make(_ w:Weather?, turns:Int, hour:Int = 12) -> Self {
        var s = Self()
        s.v[0] = Double(turns)
        guard let w else { return s }
        s.v[1] = w.night ? 1 : 0
        s.v[2] = min(1,Double(w.weather_code)/3)
        s.v[3] = w.rainy ? min(1,0.42+(w.precipitation ?? 0)*0.25) : 0
        s.v[4] = w.snowy ? 1 : 0
        s.v[5] = max(w.cover ?? 0,w.snowy ? 0.22 : 0)
        s.v[6] = min(80,max(0,w.wind_speed_10m ?? 0))
        s.v[7] = max(0,1-Double(min(abs(hour-6),abs(hour-18)))/2.5)*(1-0.6*s.cloud)
        return s
    }
    var sky:[Color] {
        let high = tint(tint(0x8dcfef,0x98acc7,cloud),0xeaada1,dusk)
        let low = tint(tint(0xe2f5ef,0xdbe7ed,cloud),0xffdfab,dusk)
        return [ink(tint(high,0x222952,dark)),ink(tint(low,tint(0x536da0,0xb87d96,dusk),dark))]
    }
    var speed:Double { 2.1*wind/(wind+22) }
}

struct Painter {
    var g:GraphicsContext
    let s:Climate
    let k, a, b, ox, oy:Double
    let mini:Bool
    init(_ context:GraphicsContext,_ size:CGSize,_ climate:Climate,_ small:Bool) {
        g = context; s = climate; mini = small
        let theta = Double.pi*(0.25+0.5*s.rotation)
        a = cos(theta); b = sin(theta)
        k = min(size.width/274,size.height/273)
        ox = size.width/2; oy = size.height*0.602
        g.translateBy(x:ox,y:oy)
        g.scaleBy(x:k,y:k)
    }
    func p(_ x:Double,_ y:Double,_ z:Double = 0) -> Point {
        Point(x:x*a-y*b,y:(x*b+y*a)*0.465-z*0.885)
    }
    func depth(_ x:Double,_ y:Double) -> Double { x*b+y*a }
    func clay(_ c:Int) -> Color {
        ink(tint(tint(c,0x62839a,0.13*s.cloud),0x172756,0.48*s.dark))
    }
    func path(_ pts:[Point]) -> Path {
        Path { q in q.addLines(pts); q.closeSubpath() }
    }
    func face(_ pts:[Point],_ c:Int) { g.fill(path(pts),with:.color(clay(c))) }
    func line(_ u:Point,_ v:Point,_ width:Double,_ color:Color) {
        var q = Path(); q.move(to:u); q.addLine(to:v)
        g.stroke(q,with:.color(color),style:StrokeStyle(lineWidth:width,lineCap:.round))
    }
    func disk(_ o:Point,_ rx:Double,_ ry:Double,_ color:Color) {
        g.fill(Path(ellipseIn:CGRect(x:o.x-rx,y:o.y-ry,width:2*rx,height:2*ry)),with:.color(color))
    }
    func ring(_ x:Double,_ y:Double,_ z:Double,_ r:Double,_ n:Int=12) -> [Point] {
        (0..<n).map { i in
            let t = Double(i)*2 * .pi/Double(n)
            return p(x+r*cos(t),y+r*sin(t),z)
        }
    }
    func band(_ top:[Point],_ base:[Point],_ c:Int) {
        for i in top.indices {
            let j = (i+1)%top.count
            let u = top[i], v = top[j]
            if v.x >= u.x { continue }
            let shade = (v.y-u.y)/max(0.01,hypot(v.x-u.x,v.y-u.y))
            let col = shade > 0 ? tint(c,0xffefc9,shade*0.27) : tint(c,0x392640,-shade*0.30)
            let q = path([u,v,base[j],base[i]])
            g.stroke(q,with:.color(clay(col)),lineWidth:0.48)
            g.fill(q,with:.color(clay(col)))
        }
    }
    func cone(_ x:Double,_ y:Double,_ z:Double,_ h:Double,_ r:Double,_ top:Double,_ c:Int,_ n:Int=10) {
        let lid = ring(x,y,z+h,top,n)
        band(lid,ring(x,y,z,r,n),c)
        face(lid,tint(c,0xffedc0,0.18))
    }
    func ground() {
        func edge(_ r:Double,_ z:Double) -> [Point] {
            (0..<32).map { i in
                let t = Double(i) * .pi/16
                func curve(_ a:Double)->Double { (a < 0 ? -1 : 1)*pow(abs(a),0.49) }
                return p(r*curve(cos(t)),r*curve(sin(t)),z)
            }
        }
        let turf = tint(0xaed877,0xf5fcff,s.cover)
        let rim = edge(97,0)
        let under = edge(98,-16)
        band(edge(94,-29),edge(76,-46),0x905449)
        band(under,edge(94,-30),0xc68160)
        band(edge(101,-5),under,tint(0x70a95f,0xa3cbe0,s.cover))
        band(rim,edge(101,-6),tint(0x94c759,0xd2e8f4,s.cover))
        face(rim,turf)
        for i in 0..<22 {
            let t = Double(i)*2 * .pi/22
            let x = cos(t), y = sin(t)
            let r = 96/pow(pow(x,4)+pow(y,4),0.25)
            if depth(x,y)>0.36 {
                disk(p(x*r,y*r,-22-Double(i%3)),2.2+Double(i%2),1.6,clay(i%2==0 ? 0xecab79 : 0xa76350))
            }
        }
        if !mini {
            for i in 0..<180 {
                let x = Double((i*73)%177)-88, y = Double((i*i*13+17*i)%173)-86
                if abs(x)+abs(y)<148 {
                    disk(p(x,y),Double(i%4)+1,1,clay(i%2==0 ? 0xf7e993:0x659c48).opacity(0.52*(1-s.cover)))
                }
            }
        }
        pond()
        for i in 0..<8 {
            let j = Double(i)
            let o = p(-24+8*sin(j*0.82),12+j*10)
            disk(o,8,4,clay(0xaf905e))
            disk(Point(x:o.x,y:o.y-1.6),8,4,clay(tint(0xffdfaa,0xffffff,s.cover)))
        }
        for (x,y,r) in [(-29.0,-26.0,52.0),(51,-51,37),(-70,46,21),(-52,64,15),(13,-78,15),(75,4,13)] {
            disk(p(x+4,y+5),r,r*0.46,clay(0x305e45).opacity(0.24))
        }
        if !mini {
            for (x,y) in [(62.0,68.0),(72,55),(79,36),(24,74),(-60,13),(-8,-74),(18,-53),(-74,-44)] {
                cone(x,y,0,4,6,4,0xbcb7a4,6)
            }
            for i in 0..<28 {
                let j = Double(i)
                let x = -52 + 12*sin(j*27) + (i%2 == 0 ? 49:0)
                let y = 30 + 48*abs(cos(j*17))
                let u = p(x,y,4+Double(i%4))
                line(p(x,y),u,1.4,clay(0x60984e))
                disk(u,2,2,clay([0xff7856,0xfffaf0,0xffca42][i%3]))
            }
        }
    }
    func pond() {
        func shore(_ r:Double,_ h:Double) -> [Point] {
            (0..<28).map { i in
                let t = Double(i)*Double.pi/14
                let f = r*(1+0.08*cos(t*3)+0.12*sin(t*2))
                return p(41+36*f*cos(t),38+35*f*sin(t),h)
            }
        }
        face(shore(1.12,0),tint(0xf6d69a,0xffffff,s.cover))
        face(shore(1,0),0x388f9b)
        face(shore(0.94,-1),0x64d7d8)
        face(shore(0.74,-1),0x45bdcf)
        for (x,y) in [(19.0,31.0),(24,24),(60,51)] {
            disk(p(x,y),5,2.3,clay(0x82bb53))
            disk(p(x,y,2),2,1.5,clay(0xffb5ad))
        }
        for i in 0..<4 {
            let u = p(30+Double(i*6),39+sin(Double(i)*4)*15)
            line(u,Point(x:u.x+7,y:u.y),1.4,Color.white.opacity(0.68))
        }
    }
    func pine(_ x:Double,_ y:Double,_ scale:Double) {
        cone(x,y,0,18*scale,4*scale,3*scale,0x895140,6)
        for i in 0..<3 {
            let h = (11+Double(i)*14)*scale, r = (21-Double(i)*3)*scale
            cone(x,y,h,31*scale,r,1,[0x297865,0x399672,0x65b77b][i])
            if s.cover > 0.01 {
                let f = 0.8*s.cover
                cone(x,y,h+31*scale*(1-f),scale*(31*f+2),r*f+2,1,0xedf8ff)
            }
        }
    }
    func tree(_ x:Double,_ y:Double,_ scale:Double) {
        cone(x,y,0,30*scale,5*scale,3*scale,0x925540,7)
        let colors = [0x558e42,0x78b544,0xa6d454]
        for i in 0..<3 {
            let r = [12.0,22,21,12]
            cone(x,y,(17+Double(i)*13)*scale,13*scale,r[i]*scale,r[i+1]*scale,tint(colors[i],0xffffff,s.cover*Double(i)/2))
        }
    }
    func house() {
        func q(_ x:Double,_ y:Double,_ z:Double)->Point { p(x-29,y-26,z) }
        let signX:Double = b>0 ? 1:-1, signY:Double = a>0 ? 1:-1
        // Gable axis runs along Y. Both ends and both long walls have windows.
        for end in [false,true] {
            func w(_ x:Double,_ z:Double) -> Point { end ? q(x,31*signY,z):q(30*signX,x,z) }
            func panel(_ x:Double,_ z:Double,_ r:Double,_ h:Double,_ color:Color) {
                g.fill(path([w(x-r,z),w(x+r,z),w(x+r,z+h),w(x-r,z+h)]),with:.color(color))
            }
            let stucco = clay(end ? 0xffe6ba:0xf5bf89)
            panel(0,0,end ? 30:31,41,stucco)
            panel(0,0,end ? 30:31,5,clay(0xb37957))
            panel(0,36,end ? 30:31,5,clay(0xcd8e67))
            if end {
                g.fill(path([w(-30,40),w(0,73),w(30,40)]),with:.color(stucco))
                panel(-11,0,9,30,clay(0x9f5039))
                panel(-11,0,6.6,27,clay(0x337477))
                disk(w(-7,12),1.5,1.5,ink(0xffcb6f))
                disk(w(0,50),5.4,5.4,clay(0x813f34))
                disk(w(0,50),3.7,3.7,ink(tint(0x426476,0xffdc77,s.dark)))
            }
            for x in end ? [14.0] : [-14.0,14.0] {
                panel(x,10,9,20,clay(0x934937))
                panel(x,12,7,16,ink(tint(0x37617a,0xffcf57,s.dark)))
                panel(x,12,0.9,16,clay(0xffe6ba))
                panel(x,19,7,2,clay(0xffe6ba))
                panel(x,9,11,3,clay(0xb66145))
                disk(w(x,20),14,14,ink(0xffca49).opacity(0.20*s.dark))
            }
        }
        func chimney() {
            let x = -42.0, y = -41.0
            cone(x,y,48,32,8,8,0xa04538,4)
            cone(x,y,78,6,10,10,0xffce99,4)
        }
        if signX > 0 { chimney() }
        for d in [-signX,signX] {
            let c = d>0 ? 0xe76548:0xff8862
            let h = 6+s.cover*10
            func roof(_ z:Double) -> [Point] { [q(0,-37,72+z),q(36*d,-37,36+z),q(36*d,37,36+z),q(0,37,72+z)] }
            let bottom = roof(0), top = roof(h)
            face(bottom,0x8c352d)
            for i in [1,signY>0 ? 2:0] {
                face([bottom[i],bottom[i+1],top[i+1],top[i]],0xb94736)
            }
            face(top,tint(c,0xfffaff,min(1,s.cover*2.8)))
            if !mini {
                for i in 1...5 {
                    let f = Double(i)*6
                    line(q(f*d,-36,72+h-f),q(f*d,36,72+h-f),1.4,clay(0x903d32).opacity(0.28*(1-s.cover)))
                }
            }
            if s.cover>0.01 {
                let white = clay(0xf7fcff)
                line(top[1],top[2],2+9*s.cover,white)
                let j = signY>0 ? 2:0
                line(top[j],top[j+1],2+8*s.cover,white)
            }
        }
        line(q(0,-37,78+s.cover*10),q(0,37,78+s.cover*10),6,clay(tint(0xfb7651,0xffffff,min(1,s.cover*3))))
        if signX < 0 { chimney() }
    }
    func mill() {
        func part(_ z:Double,_ h:Double,_ r:Double,_ r2:Double,_ c:Int) { cone(51,-51,z,h,r,r2,c,12) }
        part(0,8,22,21,0xb67452)
        part(8,76,20,12,0xffe2b3)
        part(58,6,17,16,0xd96947)
        part(81,5,18,18,0x924e41)
        part(86,28,19,2,tint(0x2f7980,0xffffff,s.cover))
        let o = p(51,-51)
        for z in [14.0,42,70] {
            let u = Point(x:o.x,y:o.y-z*0.885+7)
            line(u,Point(x:u.x,y:u.y+6),6,ink(tint(0x4d4450,0xffb447,s.dark)))
        }
    }
    func objects(front:Bool) {
        let items:[(Double,Double,Int)] = [(-29,-26,0),(-72,40,1),(-49,66,2),(12,-76,3),(76,1,4),(-75,-66,5),(51,-51,6)]
        let mid = depth(51,-51)
        for (x,y,i) in items.sorted(by:{depth($0.0,$0.1)<depth($1.0,$1.1)}) where (depth(x,y)>mid) == front {
            switch i {
            case 0: house()
            case 1: pine(x,y,1.17)
            case 2: pine(x,y,0.79)
            case 3: pine(x,y,0.8)
            case 4: tree(x,y,0.78)
            case 5: tree(x,y,1.0)
            default: mill()
            }
        }
    }
    func sails(_ turn:Double) {
        let hub = p(51,-51,91)
        for i in 0..<4 {
            let t = turn+Double(i)*Double.pi/2
            func blade(_ u:Double,_ v:Double) -> Point {
                Point(x:hub.x+u*cos(t)-v*sin(t),y:hub.y+(u*sin(t)+v*cos(t))*0.9)
            }
            face([blade(9,0),blade(16,-8),blade(38,-10),blade(38,0)],0x914530)
            face([blade(12,-1),blade(17,-6),blade(36,-8),blade(36,-1)],0xfff3c8)
            line(hub,blade(39,0),mini ? 5:3,clay(0x76392b))
        }
        disk(hub,6,6,clay(0x8d4937))
        disk(hub,3,3,clay(0xf9ab4e))
    }
}

extension Painter {
    func weather(_ seconds:Double) {
        if s.rain>0 {
            for i in 0..<7 {
                let t = (seconds*1.17+Double(i)*0.437).truncatingRemainder(dividingBy:1)
                let u = p(41+17*sin(Double(i)*5),38+18*cos(Double(i)*7))
                let r = 2+10*t
                let oval = CGRect(x:u.x-r,y:u.y-r*0.46,width:2*r,height:r*0.92)
                g.stroke(Path(ellipseIn:oval),with:.color(.white.opacity((1-t)*s.rain)),lineWidth:mini ? 3:1.6)
            }
        }
        for snow in [false,true] {
            let power = snow ? s.flakes:s.rain
            if power < 0.001 { continue }
            let lean = min(s.wind*0.01,0.4)
            for i in 0..<(mini ? 18:94) {
                let n = Double(i)
                let t = (seconds*(snow ? 0.15:0.68)+n*0.7123).truncatingRemainder(dividingBy:1)
                let y = t*244-151
                let x = (n*91.21).truncatingRemainder(dividingBy:294)-147-lean*y+(snow ? sin(n+seconds*2)*7:0)
                let alpha = power*min(1,min(t,1-t)*6)
                let o = Point(x:x,y:y)
                if snow { disk(o,2.1,2.1,.white.opacity(alpha)) }
                else { line(o,Point(x:x-lean*11,y:y+11),mini ? 3:1.5,ink(0xecfcff).opacity(alpha*0.86)) }
            }
        }
    }
    func heaven() {
        if s.dark>0 {
            for i in 0..<34 {
                let n = Double(i)
                disk(Point(x:sin(n*76)*170,y:-100+55*cos(n*28)),1,1,.white.opacity(s.dark*0.74))
            }
        }
        let u = Point(x:-96,y:-104)
        let sun = min(1,(1-s.cloud)*3)
        disk(u,31,31,.white.opacity(0.14*sun))
        disk(u,25,25,.white.opacity(0.24*sun))
        disk(u,20,20,ink(tint(0xffdc79,0xfff7d3,s.dark)).opacity(sun))
        if s.dark>0 {
            disk(Point(x:u.x+7,y:u.y-7),16,16,ink(0x35436b).opacity(s.dark*sun))
        }
        for (x,y,r) in [(-103.0,-78.0,0.72),(98.0,-107.0,0.93),(104.0,-36.0,0.64),(-69.0,-101.0,1.0),(52.0,-126.0,0.78)] {
            let c = ink(tint(tint(0xffffff,0xecf6ff,s.cloud),0x7986ad,s.dark))
            let alpha = x == -69 || x == 52 ? s.cloud*0.92:0.78
            var cloud = g
            cloud.opacity = alpha
            cloud.translateBy(x:x,y:y)
            cloud.scaleBy(x:r,y:r)
            cloud.drawLayer { layer in
                for (dx,dy,w,h) in [(0.0,0.0,34.0,8.0),(-10,-6,15,12),(6,-9,13,15),(20,-4,10,9)] {
                    layer.fill(Path(ellipseIn:CGRect(x:dx-w,y:dy-h,width:w*2,height:h*2)),with:.color(c))
                }
            }
        }
    }
}

final class Rotor {
    private var last:Double?
    private var turn = 0.64
    func position(_ seconds:Double,_ speed:Double)->Double {
        if let last { turn += max(0,min(0.3,seconds-last))*speed }
        last = seconds
        return turn
    }
}
struct IslandArt: View, Animatable {
    var climate:Climate
    var tile:TileContext?
    var popup:PopupContext?
    @State private var rotor = Rotor()
    var animatableData:Climate {
        get { climate }
        set { climate = newValue }
    }
    func moving(_ t:Double) -> some View {
        let phase = rotor.position(t,climate.speed)
        return Canvas { g,size in
            let painter = Painter(g,size,climate,tile != nil)
            painter.sails(phase)
            painter.weather(t)
        }
    }
    var body:some View {
        ZStack {
            Canvas { g,size in
                let painter = Painter(g,size,climate,tile != nil)
                if tile == nil { painter.heaven() }
                painter.ground()
                painter.objects(front:false)
            }
            if climate.wind+climate.rain+climate.flakes < 0.001 {
                moving(0)
            } else if let tile {
                DMAnimation(tile,fps:8) { t in moving(t) }
            } else if let popup {
                DMAnimation(popup,fps:16) { t in moving(t) }
            }
            Canvas { g,size in
                Painter(g,size,climate,tile != nil).objects(front:true)
            }
        }.accessibilityHidden(true)
    }
}
