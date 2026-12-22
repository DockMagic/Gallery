import DockMagicKit
import SwiftUI

extension Color {
    static let ink = Color(red:0.045,green:0.20,blue:0.23)
    static let tide = Color(red:0.02,green:0.36,blue:0.37)
    static let parchment = Color(red:1,green:0.963,blue:0.863)
    static let mutedInk = Color(red:0.26,green:0.36,blue:0.35)
    static let saffron = Color(red:1,green:0.774,blue:0.33)
    static let rust = Color(red:0.72,green:0.24,blue:0.11)
}

struct Sea: View {
    var body: some View {
        ZStack {
            Color.tide
            DMResources.image("sea.jpg")?.resizable()
        }
    }
}

struct Islet: View {
    let kind: Isle
    var body: some View { DMResources.image("isle\(kind.rawValue).png")?.resizable().scaledToFit() }
}

struct CellShape: Shape {
    func path(in rect: CGRect) -> Path {
        let radius = rect.height / 2
        var p = Path()
        for i in 0..<6 {
            let a: Double = Double(i) * Double.pi / 3
            let point = CGPoint(x: rect.midX + radius * CGFloat(sin(a)), y: rect.midY - radius * CGFloat(cos(a)))
            if i == 0 { p.move(to: point) } else { p.addLine(to: point) }
        }
        p.closeSubpath()
        return p
    }
}

struct Projection {
    var step: Double
    var x,y: Double
    init(_ size: CGSize, zoom: [Hex]? = nil) {
        let cells = zoom ?? Hex.sea
        let xs = cells.map { Double($0.q) + Double($0.r)/2 }
        let ys = cells.map { Double($0.r) * 0.866 }
        let l = xs.min() ?? 0, r = xs.max() ?? 0, t = ys.min() ?? 0, b = ys.max() ?? 0
        let pad = zoom == nil ? 1.46 : 1.31 + 0.17 * max(r-l,b-t)
        step = min(size.width/(r-l+pad),size.height/(b-t+pad))
        x = size.width/2 - step*(l+r)/2
        y = size.height/2 - step*(t+b)/2
    }
    func point(_ h: Hex) -> CGPoint {
        CGPoint(x:x + step*(Double(h.q)+0.5*Double(h.r)),y:y+step*Double(h.r)*0.866)
    }
}

struct Miniature: View {
    let game: Voyage
    var body: some View {
        GeometryReader { g in
            let cells = game.board.keys.sorted()
            let map = Projection(g.size,zoom: cells)
            ZStack {
                Sea()
                Canvas { ctx,_ in
                    for h in cells {
                        for n in h.around where n > h && game.board[n] != nil {
                            var bridge = Path()
                            bridge.move(to: map.point(h))
                            bridge.addLine(to: map.point(n))
                            ctx.stroke(bridge,with:.color(.saffron),lineWidth:map.step*0.44)
                        }
                    }
                }
                ForEach(cells,id:\.self) { h in
                    Islet(kind:game.board[h] ?? .home)
                        .frame(width:map.step*1.13,height:map.step*1.13)
                        .position(map.point(h))
                }
            }
        }
    }
}

// Only these small moving elements need new drawing commands on each tick.
struct SeaLife: View {
    let time: Double
    let roosts: [Hex]
    var body: some View {
        Canvas { ctx,size in
            let chart = Projection(size)
            func boat(_ x: Double,_ y: Double,_ scale: Double,_ phase: Double) {
                let a = time*0.19 + phase
                var pen = ctx
                pen.translateBy(x:size.width*(x + 0.036*sin(a)), y:size.height*(y + 0.021*cos(a))+sin(time*1.6+phase))
                let s = chart.step * scale / 55
                pen.scaleBy(x: s*(cos(a) < 0 ? -1 : 1),y:s)
                pen.rotate(by:.radians(0.055*sin(time*1.7+phase)))
                func paint(_ color:Color,_ points:[CGPoint]) {
                    var p = Path()
                    p.addLines(points)
                    p.closeSubpath()
                    pen.fill(p,with:.color(color))
                }
                paint(.white.opacity(0.65),[.init(x:-25,y:11),.init(x:9,y:8),.init(x:12,y:10)])
                paint(.white.opacity(0.45),[.init(x:-19,y:14),.init(x:-3,y:10),.init(x:3,y:11)])
                paint(.ink,[.init(x:-13,y:6),.init(x:15,y:5),.init(x:8,y:11),.init(x:-8,y:11)])
                paint(.saffron,[.init(x:-13,y:5),.init(x:15,y:4),.init(x:12,y:7),.init(x:-11,y:8)])
                paint(.parchment,[.init(x:0,y:-18),.init(x:0,y:3),.init(x:-12,y:4),.init(x:-10,y:-4)])
                paint(Color(red:1,green:0.32,blue:0.16),[.init(x:2,y:-14),.init(x:12,y:2),.init(x:2,y:3)])
                paint(.saffron,[.init(x:0,y:-19),.init(x:-8,y:-18),.init(x:0,y:-15)])
            }
            boat(0.115,0.88,1.04,0)
            boat(0.88,0.115,0.82,2.7)
            for (index,h) in roosts.enumerated() {
                let p = chart.point(h)
                for i in 0..<(index == 0 ? 2 : 1) {
                    let a = time*0.63 + Double(index)*1.57 + Double(i)*0.77
                    var gull = ctx
                    gull.translateBy(x:p.x+cos(a)*chart.step*0.37,y:p.y-17+sin(a)*10)
                    gull.rotate(by:.radians(cos(a)*0.43))
                    let wing = 2.6 + sin(time*3.5+a)*1.5
                    var path = Path()
                    path.move(to:.init(x:-5,y:-wing))
                    path.addQuadCurve(to:.zero,control:.init(x:-2,y:-wing))
                    path.addQuadCurve(to:.init(x:5,y:-wing),control:.init(x:2,y:-wing))
                    gull.stroke(path,with:.color(.ink.opacity(0.65)),lineWidth:3)
                    gull.stroke(path,with:.color(.white),lineWidth:1.6)
                }
            }
        }.allowsHitTesting(false)
    }
}

struct Compass: View {
    var body: some View {
        Canvas { ctx,s in
            ctx.translateBy(x:s.width/2,y:s.height/2)
            let r = s.width * 0.46
            ctx.stroke(Path(ellipseIn:CGRect(x:-r*0.66,y:-r*0.66,width:r*1.32,height:r*1.32)),with:.color(.parchment),lineWidth:1)
            for i in 0..<8 {
                let length = i%2 == 0 ? r : r*0.68
                var p = Path()
                p.addLines([.init(x:-3,y:-3),.init(x:0,y:-length),.init(x:3,y:-3),.zero])
                ctx.fill(p,with:.color(i==0 ? .saffron : .parchment.opacity(i%2 == 0 ? 1:0.55)))
                ctx.rotate(by:.degrees(45))
            }
        }
    }
}

struct Landfall: View {
    let kind: Isle
    let animate: Bool
    @State private var down = false
    @State private var spray = false
    @Environment(\.accessibilityReduceMotion) var reduced
    var body: some View {
        ZStack {
            if animate && !reduced {
                Ellipse().stroke(.white,lineWidth:1.7).frame(height:24)
                    .scaleEffect(spray ? 1.55 : 0.42).offset(y:12).opacity(spray ? 0 : 0.95)
                ForEach(0..<12,id:\.self) { i in
                    let a = Double(i) * .pi / 6
                    Capsule().fill(.white).frame(width:3,height:CGFloat(4+i%4))
                        .rotationEffect(.radians(a))
                        .offset(x:sin(a)*(spray ? 43:12),y:10-cos(a)*(spray ? 31:6))
                        .opacity(spray ? 0 : 1)
                }
            }
            Islet(kind:kind)
                .shadow(color:.ink.opacity(0.32),radius:2,y:3)
                .offset(y:animate && !down && !reduced ? -24 : 0)
        }
        .onAppear {
            guard animate && !reduced else { return }
            withAnimation(.spring(response:0.33,dampingFraction:0.63)) { down = true }
            withAnimation(.easeOut(duration:0.49).delay(0.12)) { spray = true }
        }
    }
}

struct Chart: View {
    let game: Voyage
    var selected: Isle? = nil
    var context: PopupContext? = nil
    var landing: Hex? = nil
    var play: (Hex)->Void = { _ in }
    @State private var hover: Hex?
    var body: some View {
        GeometryReader { g in
            let map = Projection(g.size)
            ZStack {
                Sea()
                Compass().frame(width:44,height:44).position(x:42,y:42)
                if let tile = selected {
                    ForEach(Hex.sea,id:\.self) { h in
                        if game.board[h] == nil {
                            let active = game.frontier.contains(h)
                            let blocked = game.storm.contains(h)
                            let target = active && !blocked
                            let hot = hover == h && target
                            ZStack {
                                CellShape()
                                    .fill(blocked ? Color.ink.opacity(0.85) : target ? (hot ? .saffron : .tide.opacity(0.76)) : Color.white.opacity(0.055))
                                CellShape()
                                    .stroke(target ? Color.saffron : .white.opacity(active ? 0.7:0.34),style: StrokeStyle(lineWidth:target ? 1.7:0.8,lineJoin:.round))
                                if blocked {
                                    Image(systemName:"cloud.bolt.rain.fill").symbolRenderingMode(.palette)
                                        .foregroundStyle(Color.white,Color.saffron,Color.white).font(.system(size:21))
                                } else if target {
                                    Text("+\(game.points(tile,at:h))").font(.system(size:16,weight:.bold,design:.rounded))
                                        .foregroundStyle(hot ? Color.ink : .white)
                                }
                            }
                            .frame(width:map.step-4,height:(map.step-4)*1.1547)
                            .contentShape(CellShape())
                            .onHover { on in if on { hover = h } else if hover == h { hover = nil } }
                            .onTapGesture { if target { play(h) } }
                            .accessibilityLabel(blocked ? "Storm" : "Place \(tile.name) for \(game.points(tile,at:h)) points")
                            .accessibilityHidden(!active)
                            .position(map.point(h))
                        }
                    }
                }
                ForEach(game.board.keys.sorted(),id:\.self) { h in
                    Landfall(kind:game.board[h] ?? .home,animate:landing == h)
                        .frame(width:map.step*1.04,height:map.step*1.04)
                        .position(map.point(h))
                        .allowsHitTesting(false)
                }
                let centers = game.rings.sorted()
                if let c = context {
                    DMAnimation(c,fps:12) { seconds in
                        SeaLife(time:seconds,roosts:centers)
                    }
                } else {
                    SeaLife(time:0,roosts:centers)
                }
            }
        }
    }
}
