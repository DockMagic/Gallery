import SwiftUI

let navy = Color(red:0.10,green:0.17,blue:0.24)
let cream = Color(red:1,green:0.968,blue:0.87)
func ink(_ who:Int) -> Color { who == 1 ? Color(red:0.02,green:0.28,blue:0.57) : Color(red:0.68,green:0.12,blue:0.23) }
func grain(_ i:Int) -> CGFloat {
    let n = sin(CGFloat(i)*43.712)*29173
    return n-floor(n)
}
struct Paper: View {
    var body: some View {
        Canvas { g,s in
            g.fill(Path(CGRect(origin:.zero,size:s)),with:.linearGradient(Gradient(colors:[cream,Color(red:0.94,green:0.88,blue:0.74)]),startPoint:.zero,endPoint:CGPoint(x:s.width,y:s.height)))
            for i in 0..<Int(s.width*s.height/19) {
                let p = CGRect(x:grain(i)*s.width,y:grain(i+29011)*s.height,width:1+grain(i+8)*3,height:0.7)
                g.fill(Path(ellipseIn:p),with:.color(i%2 == 0 ? .brown.opacity(0.13) : .white.opacity(0.6)))
            }
        }
    }
}
func tear(_ center:CGPoint,_ r:CGFloat,_ seed:Int) -> Path {
    var path = Path()
    for k in 0..<64 {
        let a = CGFloat(k)*CGFloat.pi/32
        let x = cos(a), y = sin(a)
        let edge = 0.74+grain(seed*97+k)*0.3
        let p = CGPoint(x:center.x+x*r*edge,y:center.y+y*r*edge)
        if k == 0 { path.move(to:p) } else { path.addLine(to:p) }
    }
    path.closeSubpath()
    return path
}

// One time unit is a fifth of a second. A blocked drop can finish early.
extension Sheet {
    var spreadEnd: Int { 2 + (wave.values.map(\.distance).max() ?? 0) }
    var dryAt: Int { spreadEnd + 5 }
    func dryness(at time: CGFloat, mini: Bool = false) -> CGFloat {
        min(1, max(0, (time - CGFloat(mini ? 3 : spreadEnd))/5))
    }
}

private func center(_ index: Int) -> CGPoint {
    CGPoint(x: index%9*42+21, y: index/9*42+21)
}
private func disc(_ p: CGPoint, _ r: CGFloat) -> Path {
    Path(ellipseIn: CGRect(x:p.x-r,y:p.y-r,width:2*r,height:2*r))
}

// Walk clockwise around ink, counterclockwise around gaps. At a diagonal
// contact turn right to keep the two islands separate.
struct Pool {
    struct Edge: Hashable {
        let vertex, direction: Int
        var end: Int { vertex + [1,10,-1,-10][direction] }
        var point: CGPoint { CGPoint(x:vertex%10*42,y:vertex/10*42) }
    }
    var loops = [[Edge]]()
    init(_ board: Sheet, _ color: Int) {
        var edges = Set<Edge>()
        for i in board.cells.indices where board.cells[i] == color {
            let v = i + i/9
            for d in 0..<4 {
                let j = i + [-9,1,9,-1][d]
                if !board.cells.indices.contains(j) || abs(i%9-j%9)>1 || board.cells[j] != color {
                    edges.insert(Edge(vertex:v + [0,1,11,10][d], direction:d))
                }
            }
        }
        while let first = edges.min(by:{ $0.vertex*4+$0.direction < $1.vertex*4+$1.direction }) {
            var loop = [Edge]()
            var e = first
            while edges.remove(e) != nil {
                loop.append(e)
                let options = [1,0,3].map { Edge(vertex:e.end,direction:(e.direction+$0)%4) }
                guard let next = options.first(where:{ $0 == first || edges.contains($0) }) else { break }
                e = next
            }
            loops.append(loop)
        }
    }
    func outline(mini: Bool) -> Path {
        var path = Path()
        let samples = mini ? 9 : 42
        for loop in loops {
            for (i,e) in loop.enumerated() {
                let prev = loop[(i+loop.count-1)%loop.count]
                let next = loop[(i+1)%loop.count]
                let a = e.point, b = next.point
                let dx = (b.x-a.x)/42, dy = (b.y-a.y)/42
                for k in 0..<samples {
                    let t = CGFloat(k)/CGFloat(samples)
                    let seed = e.vertex*197+e.direction*43+k
                    let jitter = grain(seed)*2.5 + sin(t*11+CGFloat(e.vertex))*0.9
                    var inset = 1.2 + jitter
                    // Pull back from convex corners and round into adjoining sides.
                    if (e.direction-prev.direction+4)%4 == 1 {
                        inset += 7*pow(max(0,1-t*3),2)
                    }
                    if (next.direction-e.direction+4)%4 == 1 {
                        inset += 7*pow(max(0,t*3-2),2)
                    }
                    let start: CGFloat = (e.direction-prev.direction+4)%4 == 1 ? 8 : 0
                    let end: CGFloat = (next.direction-e.direction+4)%4 == 1 ? 34 : 42
                    let along = start + (end-start)*t
                    let p = CGPoint(x:a.x+dx*along-dy*inset,y:a.y+dy*along+dx*inset)
                    if i == 0 && k == 0 { path.move(to:p) } else { path.addLine(to:p) }
                }
            }
            path.closeSubpath()
        }
        return path
    }
}
struct MapInk: View, Animatable {
    let board: Sheet
    var time: CGFloat
    let mini: Bool
    private let outlines: [Path]
    init(board: Sheet, time: CGFloat, mini: Bool = false) {
        self.board = board
        self.time = time
        self.mini = mini
        outlines = [1,2].map { Pool(board,$0).outline(mini:mini) }
    }
    var animatableData: CGFloat {
        get { time }
        set { time = newValue }
    }

    // The paper grain and wash stay registered to the sheet as the ink spreads.
    private static let fibers: Path = {
        var p = Path()
        for i in 0..<3500 {
            let r = CGRect(x:378*grain(i),y:378*grain(i+4000),width:0.6+2*grain(i+8000),height:0.85)
            p.addEllipse(in:r)
        }
        return p
    }()

    private func tide(_ g: inout GraphicsContext, at p: CGPoint, radius: CGFloat, strength: CGFloat) {
        guard radius > 0 else { return }
        let gradient = Gradient(stops:[
            .init(color:.clear,location:0),
            .init(color:cream.opacity(strength),location:0.42),
            .init(color:navy.opacity(strength*0.72),location:0.72),
            .init(color:.clear,location:1)
        ])
        g.fill(disc(p,radius+9),with:.radialGradient(gradient,center:p,startRadius:max(0,radius-10),endRadius:radius+9))
    }

    private func paint(_ context: GraphicsContext, _ who: Int) {
        let shape = outlines[who-1]
        guard !shape.isEmpty else { return }
        var g = context
        let wash = ink(who)
        let dry = board.dryness(at:time,mini:mini)
        let last = board.moves.last?.at
        let fresh = last.map { board.cells[$0] == who } ?? false
        var wetMask = Path()
        if mini && time < 3 {
            g.clip(to:disc(CGPoint(x:189,y:189),time*91))
        }
        if fresh && dry < 1 {
            var visible = Path()
            for i in board.cells.indices where board.cells[i] == who {
                let p = center(i)
                let rect = CGRect(x:p.x-21,y:p.y-21,width:42,height:42)
                guard let front = board.wave[i] else {
                    visible.addRect(rect)
                    continue
                }
                wetMask.addRect(rect)
                let f = mini ? 1 : time-1-CGFloat(front.distance)
                if f >= 1 { visible.addRect(rect) }
                else if f > 0 {
                    let q = center(front.parent)
                    let start = CGPoint(x:(q.x+p.x)/2,y:(q.y+p.y)/2)
                    let r = f*(front.distance == 0 ? 30 : 47)
                    visible.addPath(disc(start,r).intersection(Path(rect)))
                }
            }
            if !mini && time < CGFloat(board.spreadEnd) { g.clip(to:visible) }
        }

        // A diffuse bleed surrounds a single dark capillary line.
        for (width,opacity) in [(7.0,0.10),(4.2,0.19),(2.0,0.48)] {
            g.stroke(shape,with:.color(wash.opacity(opacity)),style:StrokeStyle(lineWidth:width,lineJoin:.round))
        }
        g.clip(to:shape)
        g.fill(shape,with:.color(wash.opacity(0.91)))
        for i in 0..<(mini ? 21 : 78) {
            let p = CGPoint(x:grain(i+61)*378,y:grain(i+203)*378)
            let r = 14+grain(i+607)*68
            let tint = i%3 == 0 ? cream.opacity(0.21) : navy.opacity(0.31)
            g.fill(disc(p,r),with:.radialGradient(Gradient(colors:[tint,.clear]),center:p,startRadius:0,endRadius:r))
        }
        for d in board.moves where board.cells[d.at] == who {
            let p = center(d.at)
            for n in 1...d.size {
                tide(&g,at:p,radius:CGFloat(n)*37,strength:mini ? 0.095 : 0.13)
            }
        }
        g.stroke(shape,with:.color(navy.opacity(0.23)),lineWidth:11)
        g.stroke(shape,with:.color(.black.opacity(0.31)),lineWidth:4)
        if !mini { g.fill(Self.fibers,with:.color(cream.opacity(0.24))) }

        if fresh, let last, dry < 1 {
            g.clip(to:wetMask)
            let wet = 1-dry
            let p = center(last)
            let pale = who == 1 ? Color(red:0.48,green:0.81,blue:1) : Color(red:1,green:0.61,blue:0.65)
            g.fill(shape,with:.color(pale.opacity(0.82*wet)))
            let glint = Gradient(stops:[
                .init(color:.clear,location:0), .init(color:.white.opacity(0.25*wet),location:0.28),
                .init(color:.white.opacity(0.85*wet),location:0.34), .init(color:.clear,location:0.41),
                .init(color:.clear,location:0.58), .init(color:.white.opacity(0.52*wet),location:0.62),
                .init(color:.clear,location:0.76)
            ])
            g.fill(shape,with:.linearGradient(glint,startPoint:CGPoint(x:p.x-34,y:p.y-84),endPoint:CGPoint(x:p.x+34,y:p.y+84)))
            let travel = mini ? CGFloat(board.spreadEnd) : min(time,CGFloat(board.spreadEnd))
            for n in 0...2 {
                tide(&g,at:p,radius:(travel-1-CGFloat(n))*35,strength:0.52*wet)
            }
        }
    }
    var body: some View {
        Canvas { context, size in
            if !mini { context.translateBy(x:0,y:20) }
            context.scaleBy(x:size.width/378,y:size.width/378)
            var grid = Path()
            for i in 0...9 {
                grid.move(to:CGPoint(x:i*42,y:0))
                grid.addLine(to:CGPoint(x:i*42,y:378))
                grid.move(to:CGPoint(x:0,y:i*42))
                grid.addLine(to:CGPoint(x:378,y:i*42))
            }
            context.stroke(grid,with:.color(navy.opacity(0.32)),lineWidth:mini ? 120/size.width : 1)
            paint(context,1)
            paint(context,2)
            for i in Sheet.holes {
                let p = center(i)
                let torn = tear(p,17.64,i)
                context.stroke(torn,with:.color(.white.opacity(0.88)),lineWidth:5.88)
                context.stroke(torn,with:.color(.brown.opacity(0.5)),lineWidth:2.31)
                context.fill(torn,with:.linearGradient(Gradient(colors:[.black,navy,Color.brown]),startPoint:CGPoint(x:p.x,y:p.y-14),endPoint:CGPoint(x:p.x,y:p.y+21)))
            }
            if !mini, time < 1, let i = board.moves.last?.at {
                let p = center(i)
                let y = p.y-28*(1-time*time)
                let drop = CGRect(x:p.x-7,y:y-9,width:14,height:18)
                context.fill(Path(ellipseIn:drop),with:.radialGradient(Gradient(colors:[.white,ink(board.cells[i]),navy]),center:CGPoint(x:p.x-2,y:y-4),startRadius:0,endRadius:10))
            }
        }.padding(.top,mini ? 0 : -20)
    }
}

struct Pour: View {
    let sheet: Sheet
    let moving: Bool
    let wetPreview: Bool
    @State private var settled = false
    var body: some View {
        let end = CGFloat(sheet.dryAt)
        let phase = wetPreview ? CGFloat(sheet.spreadEnd) : (settled || !moving ? end : 0)
        MapInk(board:sheet,time:phase)
            .onAppear { if moving { withAnimation(.linear(duration:Double(end)*0.2)) { settled = true } } }
    }
}
