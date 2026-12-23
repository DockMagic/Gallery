import SwiftUI

extension Color {
    init(weave rgb: Int) {
        self.init(red: Double((rgb >> 16) & 255)/255, green: Double((rgb >> 8) & 255)/255, blue: Double(rgb & 255)/255)
    }
    static let linen = Color(weave: 0xfff1d5)
    static let flax = Color(weave: 0xe2c6aa)
    static let honey = Color(weave: 0xffcd82)
    static let mulberry = Color(weave: 0x281729)
    static let velvet = Color(weave: 0x472a40)
    static let sea = Color(weave: 0x74e5ca)
}
extension Band {
    var dye: Color {
        switch self {
        case .below: Color(weave: 0xb9b3ff)
        case .inside: .sea
        case .above: Color(weave: 0xff9374)
        }
    }
    var mark: String {
        switch self {
        case .below: "↓"
        case .inside: "◆"
        case .above: "↑"
        }
    }
}
struct Cloth: View {
    var body: some View {
        LinearGradient(colors: [.velvet, Color(weave: 0x321d32), .mulberry], startPoint: .topLeading, endPoint: .bottomTrailing)
            .overlay {
                Canvas { ctx,s in
                    var lines = Path()
                    for x in stride(from: -s.height, through: s.width, by: 3) {
                        lines.move(to: CGPoint(x: x, y: 0))
                        lines.addLine(to: CGPoint(x: x+s.height, y: s.height))
                    }
                    ctx.stroke(lines, with: .color(.linen.opacity(0.042)), lineWidth: 0.8)
                    var weft = Path()
                    for y in stride(from: 1.0, through: s.height, by: 4) {
                        weft.move(to: CGPoint(x: 0, y: y))
                        weft.addLine(to: CGPoint(x: s.width, y: y))
                    }
                    ctx.stroke(weft, with: .color(.black.opacity(0.08)), lineWidth: 1)
                }
            }
    }
}
struct Loom: View {
    let stats: Summary
    let event: Pull?
    var miniature = false
    var side = false
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var turns: CGFloat = 0
    @State private var moving: UUID?
    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            let limit = max(1, Int((w - min(24,h*0.45)) / (h > 35 ? 8 : 4)))
            let overflow = !side && !miniature && stats.items.count > limit && w > 67 && h >= 12
            let reserve = String(stats.items.count).count > 3 ? 12 : 7
            let smallLimit = w < 35 ? 4 : min(14,max(10,Int(w/10)))
            let count = miniature ? smallLimit : (overflow ? max(1, limit - (h > 35 ? 5 : reserve)) : stats.items.count)
            HStack(spacing: 2) {
                Weave(items: Array(stats.items.prefix(count)), target: stats.target, miniature: miniature,
                      inserted: stats.items.first { $0.id == moving },
                      turns: reduce ? 0 : turns, moving: moving)
                if overflow {
                    Text("+\(stats.items.count-count)")
                        .font(.system(size: h > 35 ? 12 : 10, weight: .bold, design: .rounded))
                        .foregroundStyle(Color.flax).fixedSize()
                }
            }.frame(width: w,height: h)
        }
        .onChange(of: event, initial: true) { previous, id in
            guard let id, !reduce, previous != id || abs(id.began.timeIntervalSinceNow) < 0.4 else { return }
            moving = id.id
            withAnimation(.linear(duration: 0.8)) { turns += 1 }
        }
        .accessibilityLabel("\(stats.items.count) readings woven in date order")
    }
}

private struct Weave: View, Animatable {
    let items: [Reading]
    let target: Target
    let miniature: Bool
    let inserted: Reading?
    var turns: CGFloat
    var progress: CGFloat {
        let part = turns - floor(turns)
        return part == 0 ? 1 : part
    }
    let moving: UUID?
    var animatableData: CGFloat {
        get { turns }
        set { turns = newValue }
    }
    var body: some View {
        Canvas { ctx,size in
            let w = size.width, h = size.height
            guard w > 4, h > 1 else { return }
            let rail = min(w * 0.11, min(12,max(2,h * 0.21)))
            let inset = rail + min(4,h*0.08)
            let span = w - inset*2
            let margin = min(6,h*0.13)
            let depth = h - 2*margin
            func capsule(_ box: CGRect, _ paint: GraphicsContext.Shading) {
                ctx.fill(Path(roundedRect: box, cornerRadius: min(box.height,box.width)/2), with: paint)
            }
            func stroke(_ path: Path, _ color: Color, _ width: CGFloat) {
                ctx.stroke(path, with: .color(color), style: StrokeStyle(lineWidth: width,lineCap: .round))
            }
            func bar(_ box: CGRect, _ color: Color) { capsule(box,.color(color)) }
            let threads = miniature ? min(5,max(2,Int(depth/3.1))) : max(1,Int(depth/3.5))
            let pitch = depth / CGFloat(threads)
            for row in 0..<threads {
                let y = margin + (CGFloat(row)+0.5)*pitch
                let weight = min(2.5,pitch*0.72)
                bar(CGRect(x: rail/2,y:y-weight/2,width:w-rail,height:weight),.init(weave: 0x946249))
                bar(CGRect(x: rail/2,y:y-weight/2,width:w-rail,height:weight*0.55),.flax)
            }
            for x in [CGFloat(0.5),w-rail-0.5] {
                let rod = CGRect(x:x,y:0.4,width:rail,height:h-0.8)
                capsule(rod,.linearGradient(Gradient(colors: [Color(weave:0x9d5030),.honey,Color(weave:0xd68b4c),Color(weave:0x78351f)]),startPoint: CGPoint(x:x,y:0),endPoint:CGPoint(x:x+rail,y:0)))
                if h > 11 {
                    for y in [margin,h-margin] {
                        bar(CGRect(x:x-0.35,y:y-1.1,width:rail+0.7,height:2.2),.mulberry)
                        bar(CGRect(x:x-0.35,y:y-1,width:rail+0.7,height:1.2),.honey)
                    }
                }
            }
            guard !items.isEmpty else { return }
            // Below the width of one thread, blend contiguous groups of readings into a single ply.
            let n = min(items.count,max(1,Int(span/2.8)))
            let step = min(span/CGFloat(n),miniature ? max(7,w/10) : max(5,depth*0.48))
            let thickness = step*0.94
            let focus = items.firstIndex { $0.id == moving } ?? (items.count-1)
            let active = min(n-1,((focus+1)*n-1)/items.count)
            func yarn(_ i: Int, animated: Bool) {
                let first = i*items.count/n, end = (i+1)*items.count/n
                let item = animated ? (inserted ?? items[focus]) : items[first]
                let band = target.band(item.ticks)
                var color = band.dye
                if end > first+1 && !animated {
                    let group = items[first..<end]
                    let lo = Double(group.filter { target.band($0.ticks) == .below }.count) / Double(group.count)
                    let hi = Double(group.filter { target.band($0.ticks) == .above }.count) / Double(group.count)
                    color = Color(red:0.45+0.28*lo+0.55*hi,green:0.90-0.2*lo-0.32*hi,blue:0.79+0.21*lo-0.34*hi)
                }
                let dest = w-inset-(CGFloat(i)+0.5)*step
                let fromLeft = dest >= w/2
                let origin = fromLeft ? inset+step/2 : w-inset-step/2
                let travel = min(1,progress/0.75)
                let smooth = travel*travel*(3-2*travel)
                let slack = animated ? min(1,max(0,(1-progress)*4)) : 0
                let x = animated ? origin+(dest-origin)*smooth : dest
                let bend = slack * min(span*0.36,depth*1.1) * (fromLeft ? -1 : 1)
                let radius = min(depth*0.46,thickness*0.5)
                let startY = margin+radius, endY = h-margin-radius
                let middle = min(w-inset-radius,max(inset+radius,x+bend))
                var path = Path()
                path.move(to: CGPoint(x:x,y:startY))
                path.addCurve(to: CGPoint(x:x,y:endY),control1:CGPoint(x:middle,y:startY),control2:CGPoint(x:middle,y:endY))
                if animated {
                    var tail = Path()
                    tail.move(to: CGPoint(x:x,y:endY))
                    tail.addQuadCurve(to: CGPoint(x:x+(origin-x)*slack,y:startY),control: CGPoint(x:middle,y:h-margin))
                    stroke(tail,color,min(3,thickness*0.65,margin*2))
                    stroke(tail,.linen.opacity(0.65),min(1.1,thickness/3))
                }
                let width = min(thickness,depth*0.82)
                if animated && slack > 0.04 {
                    stroke(path,.mulberry,width+min(1,margin))
                    stroke(path,color,width)
                    stroke(path,.white.opacity(0.4),width*0.42)
                    return
                }
                if miniature {
                    // Flat, slanting bands cross alternating warp threads. Leave the warp
                    // exposed between stitches and wherever it runs above the band.
                    let half = step * 0.36
                    let slant = min(0.85,step*0.1)
                    let top = margin*0.55, bottom = h-top
                    var bandPath = Path()
                    bandPath.move(to:CGPoint(x:x-half+slant,y:top))
                    bandPath.addLine(to:CGPoint(x:x+half+slant,y:top))
                    bandPath.addLine(to:CGPoint(x:x+half-slant,y:bottom))
                    bandPath.addLine(to:CGPoint(x:x-half-slant,y:bottom))
                    bandPath.closeSubpath()
                    let shades = Gradient(colors:[color,.linen.opacity(0.85),color,color,.mulberry.opacity(0.85)])
                    ctx.fill(bandPath,with:.linearGradient(shades,startPoint:CGPoint(x:x-half,y:top),endPoint:CGPoint(x:x+half,y:bottom)))
                    for row in 0..<threads where (i+row)%2 == 0 {
                        let y = margin+(CGFloat(row)+0.5)*pitch
                        let weight = min(2.5,pitch*0.72)
                        let cross = CGRect(x:x-step/2,y:y-weight/2,width:step,height:weight)
                        ctx.fill(Path(cross),with:.color(Color(weave:0x946249)))
                        ctx.fill(Path(CGRect(x:cross.minX,y:cross.minY,width:step,height:weight*0.55)),with:.color(.flax))
                    }
                    return
                }
                let ratio = CGFloat(item.ticks-target.low)/CGFloat(target.high-target.low)
                let peak = min(0.88,max(0.12,0.18+ratio*0.64))
                // A twill repeat shifts the over-under crossing by one row on each pick.
                let box = CGRect(x:x-step/2,y:margin,width:step,height:depth)
                ctx.fill(Path(box),with:.color(color))
                ctx.fill(Path(box),with:.color(.mulberry.opacity(0.42)))
                let twist: CGFloat = i % 8 < 4 ? 1 : -1
                for row in 0..<threads {
                    let y = margin+(CGFloat(row)+0.5)*pitch
                    let over = (row+(i % 8 < 4 ? i : 7-i))%3 != 0
                    let rung = CGRect(x:x-step*0.51,y:y-pitch*0.4,width:step*1.02,height:pitch*0.8)
                    if !over && threads > 1 {
                        bar(rung,.mulberry.opacity(0.52))
                        bar(rung.insetBy(dx:0,dy:pitch*0.12),.flax.opacity(0.85))
                        bar(CGRect(x:rung.minX,y:y-pitch*0.28,width:rung.width,height:0.65),.linen)
                    } else {
                        let fibers = max(1,Int(step/2.2))
                        let dx = step/CGFloat(fibers)
                        for j in 0..<fibers {
                            let center = x-step/2+(CGFloat(j)+0.5)*dx
                            let lean = min(0.65,dx*0.26)*twist
                            var fiber = Path()
                            fiber.move(to:CGPoint(x:center-lean,y:y+pitch*0.3))
                            fiber.addLine(to:CGPoint(x:center+lean,y:y-pitch*0.3))
                            let diameter = min(pitch*0.74,dx*0.94)
                            stroke(fiber,color,diameter)
                            stroke(fiber,.linen.opacity(0.45),diameter*0.4)
                        }
                    }
                }
                if depth >= 12 {
                    for y in [margin,h-margin] {
                        let edging = CGRect(x:x-step/2,y:y-1.15,width:step,height:2.3)
                        ctx.fill(Path(edging),with:.color(.mulberry))
                        bar(edging.insetBy(dx:0.25,dy:0.3),i%2 == 0 ? .honey : .flax)
                    }
                }
                if depth >= 9 {
                    let r = min(depth*0.16,step*0.46)
                    let cy = margin + r + (1-peak)*(depth-2*r)
                    var jewel = Path()
                    jewel.move(to: CGPoint(x:x,y:cy-r))
                    jewel.addLine(to: CGPoint(x:x+r,y:cy))
                    jewel.addLine(to: CGPoint(x:x,y:cy+r))
                    jewel.addLine(to: CGPoint(x:x-r,y:cy))
                    jewel.closeSubpath()
                    ctx.fill(jewel,with:.color(.mulberry))
                    if r > 2.5 { ctx.stroke(jewel,with:.color(color),lineWidth:1) }
                    if r > 2.5 { bar(CGRect(x:x-1,y:cy-1,width:2,height:2),.linen) }
                }
            }
            for i in 0..<n where progress >= 1 || i != active { yarn(i,animated:false) }
            if progress < 1 { yarn(active,animated:true) }
        }
    }
}
