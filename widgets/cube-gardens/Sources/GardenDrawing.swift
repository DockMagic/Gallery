import SwiftUI

extension Color {
    init(garden rgb: Int) {
        self.init(red: Double(rgb >> 16)/255, green: Double((rgb >> 8) & 255)/255, blue: Double(rgb & 255)/255)
    }
    static let pine = Color(garden: 0x153f33)
    static let quiet = Color(garden: 0x476758)
    static let linen = Color(garden: 0xfffdf1)
    static let gold = Color(garden: 0xffcf65)
}

private typealias P = CGPoint
private extension CGPoint {
    func add(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: self.x+x, y: self.y+y) }
}

struct PlotMap {
    let size: CGSize
    let n: Int
    let w, h: CGFloat
    let mini: Bool
    init(_ size: CGSize, _ n: Int, mini: Bool = false) {
        self.size = size
        self.n = n
        self.mini = mini
        let count = CGFloat(n) * 2
        if mini {
            w = min(size.width/(count+0.75), size.height/((count+2.6)*0.76))
            h = w*0.76
        } else {
            w = min((size.width-74)/(count+1.8), (size.height-42)/((count+1.95)*0.69))
            h = min(w*0.78, (size.height-42)/(count+1.95))
        }
    }
    var center: CGPoint { P(x:size.width/2,y:size.height/2+(mini ? h*0.35 : -1)) }
    func bed(_ i: Int) -> CGPoint {
        center.add(CGFloat(i%n-i/n)*w, CGFloat(i%n+i/n+1-n)*h)
    }
    func clue(_ index: Int) -> CGPoint {
        let d = CGFloat(index%n) + 0.5
        let a = CGFloat(n)-d
        let offset: CGFloat = 0.94
        switch index/n {
        case 0: return center.add((d+offset)*w,-(a+offset)*h)
        case 1: return center.add((a+offset)*w,(d+offset)*h)
        case 2: return center.add(-(a+offset)*w,(d+offset)*h)
        default:return center.add(-(d+offset)*w,-(a+offset)*h)
        }
    }
    var radius: CGFloat { min(17,max(12,h*0.45)) }
    func rise(_ height: Double) -> CGFloat {
        h * CGFloat(height) * (mini ? 1.62 : 1.23) / CGFloat(n)
    }
    var noteStep: CGFloat { min(14,max(10.6,h*0.43)) }
    func noteBox(_ i: Int, count: Int) -> CGRect {
        let cols = min(3,count), rows = count > 3 ? 2 : 1
        let p = bed(i).add(0,-h*0.32)
        let width = CGFloat(cols)*noteStep+4, height = CGFloat(rows)*noteStep+1
        return CGRect(x:p.x-width/2,y:p.y-height/2,width:width,height:height)
    }
    var order: [Int] {
        (0..<(n*n)).sorted { bed($0).y < bed($1).y }
    }
    // Negative values denote edge markers. Test the visible crown and sides
    // front to back so a click lands on the same object the pointer sees.
    func hit(_ p: CGPoint, game: GardenGame) -> Int? {
        for i in 0..<4*n {
            let q = clue(i)
            if hypot(q.x-p.x,q.y-p.y) <= radius+4 { return -1-i }
        }
        for i in game.beds.indices where game.beds[i] < 0 {
            if noteBox(i,count:(-game.beds[i]).nonzeroBitCount).contains(p) { return i }
        }
        for i in order.reversed() where game.beds[i] > 0 {
            let q = bed(i)
            let dy = q.y-p.y
            if abs(p.x-q.x)/w + max(0,-dy,dy-rise(Double(game.beds[i])))/h <= 0.6 { return i }
        }
        return order.first { i in
            let q = bed(i)
            return abs(p.x-q.x)/w + abs(p.y-q.y)/h <= 1
        }
    }
}

private struct Brush {
    let g: GraphicsContext
    func path(_ points: [P], _ round: CGFloat = 0) -> Path {
        var line = Path()
        let last = points.last!
        line.move(to: P(x:(last.x+points[0].x)/2,y:(last.y+points[0].y)/2))
        for i in points.indices {
            let p = points[i], q = points[(i+1)%points.count], r = points[(i+points.count-1)%points.count]
            let t = min(0.48,round/max(0.01,hypot(p.x-q.x,p.y-q.y)))
            let u = min(0.48,round/max(0.01,hypot(p.x-r.x,p.y-r.y)))
            line.addLine(to:p.add((r.x-p.x)*u,(r.y-p.y)*u))
            if round > 0 { line.addQuadCurve(to:p.add((q.x-p.x)*t,(q.y-p.y)*t),control:p) }
        }
        line.closeSubpath()
        return line
    }
    func diamond(_ p: P, _ x: CGFloat, _ y: CGFloat, _ radius: CGFloat = 0) -> Path {
        path([p.add(0,-y),p.add(x,0),p.add(0,y),p.add(-x,0)],radius)
    }
    func oval(_ p: P,_ x: CGFloat,_ y: CGFloat,_ color: Color) {
        g.fill(Path(ellipseIn:CGRect(x:p.x-x,y:p.y-y,width:2*x,height:2*y)),with:.color(color))
    }
    func wash(_ shape: Path,_ a: Int,_ b: Int) {
        let rect = shape.boundingRect
        g.fill(shape, with:.linearGradient(Gradient(colors:[Color(garden:a),Color(garden:b)]),
                   startPoint:P(x:rect.minX,y:rect.minY),endPoint:P(x:rect.midX,y:rect.maxY)))
    }
    func line(_ p: P,_ q: P,_ color: Color,_ width: CGFloat = 1) {
        var path = Path()
        path.move(to:p)
        path.addLine(to:q)
        g.stroke(path,with:.color(color),style:StrokeStyle(lineWidth:width,lineCap:.round))
    }
    func number(_ value: Int, _ p: P, _ size: CGFloat, _ color: Color) {
        let label = Text(String(value)).font(.system(size:size,weight:.bold,design:.rounded)).foregroundColor(color)
        g.draw(label, at:p)
    }

    func plinth(_ m: PlotMap) {
        let p=m.center, x=m.w*(CGFloat(m.n)+0.1), y=m.h*(CGFloat(m.n)+0.1)
        let depth=m.mini ? m.h*0.7 : m.h*0.39
        let rad=m.w*0.15
        for k in m.mini ? [0.07] : [1.0,0.72,0.35] {
            let d = CGFloat(k)*depth
            g.fill(diamond(p.add(0,depth+d),x+d,y+d,rad+d),with:.color(.pine.opacity(0.07)))
        }
        for (amount,left,right) in [(1.0,0x8b7554,0x665847),(0.79,0xd0bc91,0xaa987a),(0.31,0xeadbbd,0xc7b896)] {
            let offset=depth*amount
            g.fill(diamond(p.add(0,offset),x,y,rad),with:.color(Color(garden:left)))
            g.fill(path([p,p.add(x,0),p.add(x,offset),p.add(0,y+offset)],rad*0.55),with:.color(Color(garden:right)))
        }
        if !m.mini {
            for i in 1..<m.n {
                for side: CGFloat in [-1,1] {
                    let q=p.add(side*m.w*CGFloat(i),y-m.h*CGFloat(i))
                    line(q,q.add(0,depth*0.78),.pine.opacity(0.22),1)
                }
            }
        }
        wash(diamond(p,x,y,rad),0xfffbed,0xeadfc5)
        for i in m.order {
            let q=m.bed(i)
            if !m.mini {
                g.stroke(diamond(q,m.w,m.h),with:.color(Color(garden:0xd4c8ac)),lineWidth:0.85)
                g.stroke(diamond(q.add(0,1),m.w,m.h),with:.color(.white.opacity(0.86)),lineWidth:0.7)
            }
            let r=m.mini ? 0.83 : 0.79
            g.fill(diamond(q,m.w*r,m.h*r,rad),with:.color(Color(garden:0x899863)))
            let inset = m.mini ? 0 : 2.4
            wash(diamond(q.add(0,inset/2),m.w*r-inset,m.h*r-inset/2,rad),0x9ebf68,0xc6dd87)
            if !m.mini {
                for k in 0..<9 {
                    let t = CGFloat((k*41+i*23)%89)/89 - 0.5
                    let u = CGFloat((k*29+i*11)%73)/73 - 0.5
                    let spot=q.add((t-u)*m.w*0.61,(t+u)*m.h*0.61)
                    oval(spot,1.55,0.86,k%2==0 ? .linen.opacity(0.52) : .pine.opacity(0.18))
                }
            }
        }
    }

    func sprout(_ p: P, _ scale: CGFloat, bloom: Bool) {
        let s=scale
        oval(p.add(0,s*0.18),s*0.98,s*0.3,.pine.opacity(0.14))
        for sign: CGFloat in [-1,1] {
            var leaf = Path()
            let q = p.add(sign*s,-s*(sign<0 ? 0.7 : 1.05))
            leaf.move(to:p)
            leaf.addQuadCurve(to:q,control:p.add(sign*s,-0.05*s))
            leaf.addQuadCurve(to:p,control:p.add(0,-s))
            g.fill(leaf,with:.color(Color(garden:sign<0 ? 0x519347 : 0x3f803e)))
        }
        if bloom {
            oval(p.add(0,-s*0.77),s*0.38,s*0.35,.linen)
            oval(p.add(0,-s*0.75),s*0.17,s*0.17,.gold)
        }
    }

    func hedge(_ m: PlotMap,_ p: P,_ height: Double,_ lit: Bool) {
        let x=m.w*(m.mini ? 0.72 : 0.6), y=m.h*(m.mini ? 0.72 : 0.6)
        let z=m.rise(height), crown=p.add(0,-z)
        let r=x*0.23
        g.fill(diamond(p.add(x*0.16,y*0.15),x*1.1,y*1.07,r),with:.color(.pine.opacity(0.28)))
        let a=p.add(-x,0), b=p.add(0,y), c=p.add(x,0)
        let A=a.add(0,-z), B=b.add(0,-z), C=c.add(0,-z)
        let body=path([a,A,crown.add(0,-y),C,c,b],min(r,z/2))
        wash(body,0x459848,0x135739)
        wash(path([B.add(-0.4,0),C,c,b.add(-0.4,0)],min(r*0.66,z/2)),0x297346,0x0a422e)
        let top=diamond(crown,x,y,r)
        wash(top,lit ? 0xffe475 : 0xa8df57,lit ? 0xebac34 : 0x54ab38)
        if m.mini { return }
        g.stroke(top,with:.color(.linen.opacity(0.38)),lineWidth:1.2)
        // Top-clipped boxwood, with flecks of sun on the west face.
        for k in 0..<Int(z*0.8) {
            let u = CGFloat((k*17+5)%41)/41
            let v = CGFloat((k*31+1)%43)/43
            let side: CGFloat = k%2==0 ? 1 : -1
            let q = B.add(side*x*(0.1+u*0.79),z*(0.13+0.76*v)-y*(0.1+u*0.79))
            oval(q,1.35,1.1,k%3 == 0 ? .pine.opacity(0.32) : Color(garden:0xc4ec6f).opacity(side<0 ? 0.38 : 0.21))
        }
        for side: CGFloat in [-1,1] {
            for k in 0..<3 {
                let q = crown.add(side*x*(0.43+0.11*CGFloat(k)),y*(k==0 ? 0.18 : -0.06))
                oval(q,x*0.067,y*0.064,.linen.opacity(0.45))
            }
        }
    }
}

struct Growth: VectorArithmetic {
    var values: [Double]
    static var zero: Growth { Growth(values: Array(repeating:0,count:36)) }
    init(values: [Double]) { self.values = values }
    init(_ game: GardenGame) {
        self = .zero
        for i in game.beds.indices { values[i] = Double(max(0,game.beds[i])) }
    }
    static func + (a: Growth,b: Growth) -> Growth { Growth(values:zip(a.values,b.values).map(+)) }
    static func - (a: Growth,b: Growth) -> Growth { Growth(values:zip(a.values,b.values).map(-)) }
    mutating func scale(by rhs: Double) { values = values.map { $0*rhs } }
    var magnitudeSquared: Double { values.reduce(0) { $0 + $1*$1 } }
}

struct GardenScene: View, Animatable {
    let game: GardenGame
    var mini = false
    var hover: Int?
    var checked = false
    var animatableData: Growth
    var body: some View {
        Canvas { context, size in
            let m = PlotMap(size,game.n,mini:mini)
            let brush = Brush(g:context)
            let clue = hover.flatMap { $0 < 0 ? -1-$0 : nil }
            let lit = clue.map { game.visible($0,in:game.beds) } ?? []
            let row = clue.map(game.line) ?? []
            brush.plinth(m)
            for i in m.order {
                let p = m.bed(i), height = animatableData.values[i]
                if !mini && (row.contains(i) || i == hover) {
                    let ring=brush.diamond(p,m.w*0.86,m.h*0.86,m.w*0.15)
                    context.fill(ring,with:.color(.gold.opacity(0.34)))
                    context.stroke(ring,with:.color(i == hover ? .pine : Color(garden:0xe29c26)),lineWidth:2.6)
                }
                if height > 0.01 {
                    brush.hedge(m,p,height,lit.contains(i))
                } else if game.beds[i] == 0 {
                    if mini {
                        if game.planted == 0 {
                            if m.w >= 5 {
                                brush.sprout(p.add(0,m.h*0.16),m.w*0.44,bloom:i%3==1)
                            } else {
                                brush.oval(p,m.w*0.35,m.h*0.34,.pine.opacity(0.65))
                            }
                        }
                    } else {
                        brush.sprout(p.add(0,3),m.w*0.157,bloom:i%3==1)
                    }
                } else if mini {
                    brush.oval(p,m.w*0.43,m.h*0.44,.gold)
                }
            }
            if mini { return }

            let wrong = checked ? game.mistakes : []
            for i in game.beds.indices {
                let bed = game.beds[i], p = m.bed(i)
                if bed > 0 {
                    let q = p.add(0,-m.rise(animatableData.values[i]))
                    let r = min(12,max(9,m.h*0.34))
                    brush.oval(q.add(0,1),r+0.6,r+0.6,.pine.opacity(0.3))
                    let error = wrong.contains(i)
                    brush.oval(q,r,r,error ? Color(garden:0xb43727) : lit.contains(i) ? .gold : .linen)
                    brush.number(bed,q,r*1.45,error ? .white : .pine)
                    if error {
                        let badge=q.add(r*1.08,-r*0.77)
                        brush.oval(badge,5.4,5.4,.linen)
                        brush.line(badge.add(-2,-2),badge.add(2,2),Color(garden:0xb43727),1.8)
                        brush.line(badge.add(-2,2),badge.add(2,-2),Color(garden:0xb43727),1.8)
                    }
                } else if bed < 0 {
                    let notes = (1...game.n).filter { (-bed) & (1 << ($0-1)) != 0 }
                    let step = m.noteStep
                    let rect = m.noteBox(i,count:notes.count)
                    context.fill(Path(roundedRect:rect,cornerRadius:6),with:.color(.linen))
                    for (k,note) in notes.enumerated() {
                        let q = P(x:rect.minX+2+step*(CGFloat(k%3)+0.5),y:rect.minY+0.5+step*(CGFloat(k/3)+0.5))
                        brush.number(note,q,step*0.96,.quiet)
                    }
                }
            }

            let clues=game.clues
            for i in clues.indices {
                let q=m.clue(i), active=i==clue, r=m.radius
                let filled=game.line(i).allSatisfy { game.beds[$0] > 0 }
                let match=filled && game.visible(i,in:game.beds).count == clues[i]
                let color: Color = active ? .gold : match ? .pine : .linen
                brush.oval(q.add(0,2),r+0.6,r+0.6,.pine.opacity(0.23))
                brush.oval(q,r,r,color)
                brush.number(clues[i],q,r*1.2,match && !active ? .linen : .pine)
                if active {
                    let e=q.add((q.x < m.center.x ? -1 : 1)*(r+12),0)
                    brush.oval(e,11,11,.pine)
                    var eye=Path()
                    eye.move(to:e.add(-7,0))
                    eye.addQuadCurve(to:e.add(7,0),control:e.add(0,-9))
                    eye.addQuadCurve(to:e.add(-7,0),control:e.add(0,9))
                    context.fill(eye,with:.color(.linen))
                    brush.oval(e,2.9,2.9,.pine)
                }
            }
        }
    }
}

// Small border plantings sit outside the puzzle's four sightlines.
struct GardenBorder: View {
    var looking: Bool
    @Environment(\.accessibilityReduceMotion) private var reduced
    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size
            let unit = min(size.width/600,size.height/460)
            Canvas { context, _ in
                var left = context
                left.translateBy(x:5,y:size.height-9)
                left.scaleBy(x:unit,y:unit)
                bunch(left)
                var right = context
                right.translateBy(x:size.width-5,y:9)
                right.scaleBy(x:-unit,y:-unit)
                bunch(right)
            }
            Canvas { context, _ in
                context.translateBy(x:17,y:16)
                context.rotate(by:.degrees(-22))
                let b=Brush(g:context)
                b.oval(P(x:-5,y:-3),5.6,6.6,Color(garden:0xf2a639))
                b.oval(P(x:5,y:-3),5.6,6.6,Color(garden:0xe88a27))
                for d: CGFloat in [-1,1] {
                    b.oval(P(x:d*4,y:4),3.8,4,Color(garden:0xffbe37))
                    b.oval(P(x:d*6,y:-5),1.6,1.6,.linen)
                    b.line(P(x:0,y:-2),P(x:d*3,y:-9),.quiet,0.9)
                }
                b.oval(.zero,1.4,5,.pine)
            }
            .frame(width:34,height:32)
            .scaleEffect(x:looking ? 0.74 : 1,y:1)
            .rotationEffect(.degrees(looking ? 13 : 0))
            .position(x:size.width*0.14+(looking ? 6 : 0),y:size.height*0.18-(looking ? 7 : 0))
            .animation(reduced ? nil : .easeInOut(duration:0.42),value:looking)
        }.allowsHitTesting(false)
    }

    private func bunch(_ g: GraphicsContext) {
        let b=Brush(g:g)
        func leaf(_ p: P,_ q: P,_ width: CGFloat,_ tone: Int) {
            let length=hypot(q.x-p.x,q.y-p.y)
            let x=(q.y-p.y)*width/length, y=(p.x-q.x)*width/length
            let mid=P(x:(p.x+q.x)*0.5,y:(p.y+q.y)*0.5)
            var petal=Path()
            petal.move(to:p)
            petal.addQuadCurve(to:q,control:mid.add(x,y))
            petal.addQuadCurve(to:p,control:mid.add(-x,-y))
            g.fill(petal,with:.color(Color(garden:tone)))
            b.line(p,mid,.linen.opacity(0.36),1)
        }
        let root=P(x:14,y:-14)
        for (dx,dy) in [(14,-84),(77,-25),(56,-57)] {
            let tip=P(x:dx,y:dy)
            b.line(root,tip,Color(garden:0x74a27a),1.5)
            for i in 0..<5 {
                let t=CGFloat(i)/6, sign:CGFloat = i%2 == 0 ? -1 : 1
                let p=root.add((tip.x-root.x)*t,(tip.y-root.y)*t)
                let a=(tip.x-root.x)*0.31, d=(tip.y-root.y)*0.31
                leaf(p,p.add(a+d*sign*0.71,d-a*sign*0.71),14,i%2==0 ? 0x7db486 : 0x519779)
            }
            leaf(root.add((tip.x-root.x)*0.78,(tip.y-root.y)*0.78),tip,10,0x96bd63)
        }
        for (x,y,r) in [(23,-28,8),(47,-20,6),(16,-51,5)] {
            let p=P(x:x,y:y), size=CGFloat(r)
            for k in 0..<5 {
                let t=CGFloat(k)*2*CGFloat.pi/5
                b.oval(p.add(cos(t)*size*0.63,sin(t)*size*0.63),size*0.51,size*0.51,.linen)
            }
            b.oval(p,size*0.43,size*0.43,Color(garden:0xec9a2e))
        }
    }
}
