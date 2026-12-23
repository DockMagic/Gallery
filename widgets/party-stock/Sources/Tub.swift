import SwiftUI

func ink(_ hex: UInt32) -> Color {
    Color(red: Double((hex >> 16) & 255)/255, green: Double((hex >> 8) & 255)/255, blue: Double(hex & 255)/255)
}
let cream = ink(0xFFF3D6), gold = ink(0xFFD06D), foam = ink(0xA8D4D5), deep = ink(0x072330)
let lagoon = ink(0x154454), coral = ink(0xFF9978), mint = ink(0x82E4C8)
func face(_ size: CGFloat, _ weight: Font.Weight = .bold) -> Font {
    .system(size: size,weight: weight,design: .rounded).monospacedDigit()
}

struct StockArt: Equatable {
    var drinks = [0,0,0]
    var ice = 0
    var items = 0
    private var hasList = false
    init(_ party: Party? = nil) {
        let rows = party?.rows ?? []
        hasList = !rows.isEmpty
        for row in rows where !row.done {
            items += 1
            switch row.item {
            case .soft: drinks[0] = row.remaining
            case .wine: drinks[1] = row.remaining
            case .beer: drinks[2] = row.remaining
            case .ice: ice = row.remaining
            case .food: break
            }
        }
    }
    var total: Int { drinks.reduce(0,+) }
    func bottleLabel(compact: Bool) -> String? {
        guard hasList else { return nil }
        if compact { return String(total) }
        return "\(total) \(total == 1 ? "bottle" : "bottles")"
    }
    func bottles(_ capacity: Int) -> [Int] {
        var used = [0,0,0], slots = [Int]()
        while slots.count < min(total,capacity) {
            let choices = drinks.indices.filter { used[$0] < drinks[$0] }
            guard let choice = choices.max(by: { a,b in
                if (used[a] == 0) != (used[b] == 0) { return used[b] == 0 }
                return drinks[a]*(used[b]+1) < drinks[b]*(used[a]+1)
            }) else { break }
            used[choice] += 1
            slots.append(choice)
        }
        return slots
    }
}

struct Tub: View {
    let stock: StockArt
    @State private var prior: StockArt?
    @State private var progress: Double = 1
    @Environment(\.accessibilityReduceMotion) private var reduced
    var body: some View {
        TubFrame(before: prior ?? stock, after: stock, phase: reduced ? 1 : progress)
            .onChange(of: stock) { old, _ in
                prior = old
                withAnimation(reduced ? nil : .linear(duration: 0.7)) { progress += 1 }
            }
            .accessibilityLabel("\(stock.total) bottles and \(stock.ice) bags of ice left to buy")
    }
}

// A finite SwiftUI transaction drives both the Dock and popup canvases.
struct Settle {
    let t: Double
    var impact: Double { min(1,t/0.55) }
    var drop: Double { 1 - impact*impact }
    var bounce: Double {
        let tail = max(0,(t-0.55)/0.45)
        return sin(tail * .pi*1.5) * (1-tail)
    }
    var travel: Double { -39*drop + 11*bounce }
    var rock: Double { 12*drop - 13*bounce }
    var scale: Double { 1 - 0.62*drop }
    func fill(from: Int, to: Int) -> Double {
        func level(_ n: Int) -> Double { n == 0 ? 0 : 12 + 18 * Double(n)/(Double(n)+5) }
        let a = level(from), b = level(to)
        let f = min(1,t*7/6)
        if f == 1 { return b }
        let baseline = a + (b-a)*f*f*(3-2*f)
        let ripple = sin(2 * .pi*f)*(1-f)
        let amplitude = min(25,max(a,b))
        return max(0,baseline - amplitude*ripple)
    }
}

private struct TubFrame: View, Animatable {
    var before: StockArt
    var after: StockArt
    var phase: Double
    var animatableData: Double {
        get { phase }
        set { phase = newValue }
    }
    var body: some View {
        Canvas { ctx, size in
            let scale = min(size.width/160,size.height/120)
            guard scale > 0 else { return }
            let t = phase == phase.rounded() ? 1 : phase - floor(phase)
            let height = Settle(t:t).fill(from:before.ice,to:after.ice)
            if size.height < 22 {
                Metal.pocket(&ctx,size:size,from:before,to:after,height:height,t:t)
                return
            }
            let center = (before.total == 0 ? 15.0 * (1-t) : 0) + (after.total == 0 ? 15.0 * t : 0)
            ctx.translateBy(x: (size.width-160*scale)/2,y:(size.height-120*scale)/2-CGFloat(center)*scale)
            ctx.scaleBy(x:scale,y:scale)
            let miniature = scale < 0.34
            let capacity = miniature ? 3 : (scale < 0.68 ? 5 : 7)
            let old = before.bottles(capacity), current = after.bottles(capacity)
            let iceY = 79-height
            Metal.back(&ctx,small:miniature)
            if height > 0.01 {
                Metal.ice(&ctx,y:iceY,front:false,small:miniature)
            }
            let layout = current.count >= old.count || t >= 1 ? current : old
            for i in layout.indices.reversed() {
                let leaving = i >= current.count
                let step = leaving ? 1-min(t*1.6,1) : t
                if leaving && step <= 0 { continue }
                let kind = leaving ? old[i] : current[i]
                let columns = [0.0,-1,1,-0.52,0.52,-0.25,0.25]
                let column = columns[i]
                let direction = i % 2 == 0 ? 1.0 : -1.0
                let motion = Settle(t:step)
                let width: Double = miniature ? 32 : (capacity == 5 ? 24 : 19)
                let length = (miniature ? 62.0 : 61.0) - Double(i%3)*4 + (kind == 1 ? 5 : 0)
                var glass = ctx
                let base = 80 - height*0.18
                glass.translateBy(x:80 + column * (miniature ? 33 : 39),
                                  y: base + motion.travel + center*motion.drop)
                let tilt = column*16 + direction*motion.rock
                glass.rotate(by:.degrees(tilt))
                let grow = motion.scale
                glass.scaleBy(x:width/24*grow,y:length/70*grow)
                Metal.bottle(&glass,kind:kind,small:miniature)
            }
            if height > 0.01 {
                Metal.ice(&ctx,y:iceY+13,front:true,small:miniature)
            }
            Metal.front(&ctx,small:miniature)
            if let count = after.bottleLabel(compact:scale < 0.85 || after.total >= 10000) {
                let points = min(34.0, min(20.0/scale, 160.0/Double(count.count)))
                let label = Text(count).font(face(points,.heavy)).foregroundStyle(deep)
                ctx.draw(label,at:CGPoint(x:80,y:94))
            }
        }
    }
}

enum Metal {
    static func oval(_ x: Double,_ y: Double,_ w: Double,_ h: Double) -> Path {
        Path(ellipseIn: CGRect(x:x,y:y,width:w,height:h))
    }
    static func box(_ x: Double,_ y: Double,_ w: Double,_ h: Double,_ r: Double) -> Path {
        Path(roundedRect:CGRect(x:x,y:y,width:w,height:h),cornerRadius:r)
    }
    static func shape(_ points: [(Double,Double)]) -> Path {
        Path { path in
            for (i,p) in points.enumerated() {
                if i == 0 { path.move(to:CGPoint(x:p.0,y:p.1)) }
                else { path.addLine(to:CGPoint(x:p.0,y:p.1)) }
            }
            path.closeSubpath()
        }
    }
    static func wash(_ colors: [UInt32],_ x: Double,_ end: Double) -> GraphicsContext.Shading {
        .linearGradient(Gradient(colors:colors.map(ink)),startPoint:CGPoint(x:x,y:0),endPoint:CGPoint(x:end,y:0))
    }
    // At the shortest side sizes each colour represents a drink type.
    // Bottle width and height encode its quantity. The exact total is
    // also in the tile's accessible value and in the popup.
    static func pocket(_ g: inout GraphicsContext, size: CGSize, from:StockArt, to:StockArt, height:Double, t:Double) {
        let count = to.bottleLabel(compact:true)
        let width = count.map { min(size.width * 0.60, CGFloat($0.count)*6.2 + 2) } ?? 0
        let span: CGFloat = count == nil ? 26 : 23
        let scale = min((size.width-width)/span,size.height/11)
        let origin = (size.width-width-span*scale)/2 + 13*scale
        let label = g
        g.translateBy(x:origin,y:size.height/2)
        g.scaleBy(x:scale,y:min(size.height/11,1.5*scale))
        g.fill(oval(-11,-0.6,22,3.4),with:.color(deep))
        g.stroke(oval(-11,-0.6,22,3.4),with:.color(foam),lineWidth:1)
        let kinds = to.drinks.indices.filter { to.drinks[$0] > 0 || (t < 1 && from.drinks[$0] > 0) }
        for (index,kind) in kinds.enumerated() {
            let count = Double(max(from.drinks[kind],to.drinks[kind]))
            let leaving = to.drinks[kind] == 0
            let motion = Settle(t:leaving ? 1-t:t)
            let amount = leaving ? count:Double(to.drinks[kind])
            let x = Double(index) - Double(kinds.count-1)*0.5
            var bottleLayer = g
            bottleLayer.translateBy(x:x*5.8,y:2.82+motion.travel*0.089)
            bottleLayer.rotate(by:.degrees(x*18+motion.rock))
            let factor = amount/(amount+4)
            bottleLayer.scaleBy(x:(0.16+factor*0.066)*motion.scale,y:(0.096+factor*0.012)*motion.scale)
            bottle(&bottleLayer,kind:kind,small:true)
        }
        if height > 0.3 {
            for i in 0..<5 {
                var shard = g
                shard.translateBy(x:Double(i-2)*4,y:2.5-height*0.085)
                shard.rotate(by:.degrees(i%2 == 0 ? 24:-21))
                shard.scaleBy(x:0.20,y:0.14)
                cube(&shard)
            }
        }
        for x in [-12.0,9.0] { g.stroke(oval(x,0.4,3,2.8),with:.color(foam),lineWidth:1) }
        let face = shape([(-11,0.6),(-8,4.4),(0,5),(8,4.4),(11,0.6)])
        g.fill(face,with:wash([0x52768D,0xF7FEFF,0x8DAABC,0xD8E7EF,0x52768D],-11,11))
        g.fill(box(-11,0.6,22,1,0.5),with:.color(cream))
        if let count {
            let x = origin+scale*10
            let h = min(12,size.height)
            label.fill(box(x,(size.height-h)/2,width,h,2.5),with:wash([0xA8C4CE,0xECF7FA,0xBAD4DD],x,x+width))
            let pt = min(10.5,(width-1)*1.55/CGFloat(count.count))
            label.draw(Text(count).font(.system(size:pt,weight:.heavy,design:.rounded)).foregroundStyle(deep),
                       at:CGPoint(x:x+width/2,y:size.height/2))
        }
    }
    static func back(_ g: inout GraphicsContext,small: Bool) {
        g.fill(oval(28,104,104,13),with:.color(.black.opacity(0.28)))
        for side in [false,true] {
            var s = g
            if side { s.translateBy(x:160,y:0); s.scaleBy(x:-1,y:1) }
            s.stroke(oval(5,62,28,23),with:.color(ink(0x567485)),lineWidth:small ? 9:6)
            s.stroke(oval(5,61,28,23),with:.color(ink(0xD1E8ED)),lineWidth:small ? 5:3)
        }
        let rim = oval(14,41,132,37)
        g.fill(rim,with:wash([0x446272,0x172E41,0x375768,0x658CA0],15,145))
        g.stroke(rim,with:.color(ink(0xDDF6FF)),lineWidth:small ? 6:4)
    }
    // Local origin is the centre of the bottle base.
    static func bottle(_ g: inout GraphicsContext,kind: Int,small: Bool) {
        let palettes: [[UInt32]] = [
            [0x712328,0xF44935,0xFF9063,0xE74A30,0x962122],
            [0x073E38,0x168958,0x80DD8C,0x249D68,0x04533E],
            [0x6A2E11,0xBD5A12,0xFFB729,0xE17A12,0x85330B]]
        let p = palettes[kind]
        let glass = Path { b in
            b.move(to:CGPoint(x:-5.5,y:-67))
            b.addLine(to:CGPoint(x:-6,y:-47))
            b.addCurve(to:CGPoint(x:-12,y:-33),control1:CGPoint(x:-6,y:-41),control2:CGPoint(x:-12,y:-41))
            b.addLine(to:CGPoint(x:-12,y:-4))
            b.addQuadCurve(to:CGPoint(x:-8,y:0),control:CGPoint(x:-12,y:0))
            b.addLine(to:CGPoint(x:8,y:0))
            b.addQuadCurve(to:CGPoint(x:12,y:-4),control:CGPoint(x:12,y:0))
            b.addLine(to:CGPoint(x:12,y:-33))
            b.addCurve(to:CGPoint(x:6,y:-47),control1:CGPoint(x:12,y:-41),control2:CGPoint(x:6,y:-41))
            b.addLine(to:CGPoint(x:5.5,y:-67))
            b.closeSubpath()
        }
        g.stroke(glass,with:.color(deep.opacity(0.85)),lineWidth:2)
        g.fill(glass,with:wash(p,-12,12))
        g.fill(box(-4,-62,2.6,17,1.3),with:.color(.white.opacity(0.65)))
        g.fill(box(-10,-37,3,28,1.5),with:.color(.white.opacity(0.4)))
        let foil: [UInt32] = kind == 1 ? [0x872D34,0xFF8664,0xCA3540] : [0xBD7A2B,0xFFF6B3,0xF2B338]
        g.fill(box(-7.3,-70,14.6,kind == 1 ? 11:6,2),with:wash(foil,-7,7))
        g.fill(box(-6,-70,12,1.7,0.8),with:.color(cream))
        g.fill(box(-6,-54,12,4,1),with:.color(cream))
        g.fill(box(-12,-30,24,19,2),with:wash([0xD9B58A,0xFFFFEA,0xFFEAC2,0xC69C6B],-12,12))
        g.fill(oval(-5,-26,10,10),with:.color(ink(p[3])))
        if !small {
            for x in stride(from:-5.0,through:5.0,by:2.5) {
                g.fill(box(x,-68,1,3,0.4),with:.color(.black.opacity(0.24)))
            }
            g.fill(oval(-7,-41,4,4),with:.color(.white.opacity(0.8)))
        }
    }
    static func cube(_ g: inout GraphicsContext) {
        g.fill(box(-9,-8,18,17,3.5),with:.color(ink(0x79BED7)))
        g.fill(shape([(-8,-6),(2,-8),(8,-5),(5,1),(-5,2)]),with:.color(ink(0xE3FEFF)))
        g.fill(shape([(-8,-5),(-5,2),(5,1),(4,8),(-7,6)]),with:.color(ink(0xA1E8F8)))
        g.stroke(box(-9,-8,18,17,3.5),with:.color(.white.opacity(0.84)),lineWidth:1.4)
        g.fill(box(-6,-5,7,2,1),with:.color(.white))
    }
    static func ice(_ g: inout GraphicsContext,y:Double,front:Bool,small:Bool) {
        var layer = g
        layer.clip(to:box(18,18,124,63,15))
        let count = small ? 5 : (front ? 8:10)
        for i in 0..<count {
            let x = (Double(i)+0.5)/Double(count)-0.5
            var shard = layer
            let dy = Double((i*7)%5)*1.7 - abs(x)*14
            shard.translateBy(x:80 + x*118,y:y + dy)
            shard.rotate(by:.degrees(Double(i*43%75)-35))
            if small { shard.scaleBy(x:1.35,y:1.35) }
            cube(&shard)
        }
    }
    static func front(_ g: inout GraphicsContext,small:Bool) {
        func arc(_ x:Double,_ y:Double,_ rise:Double) -> Path {
            Path { b in
                b.move(to:CGPoint(x:x,y:y))
                b.addCurve(to:CGPoint(x:160-x,y:y),control1:CGPoint(x:x+3,y:y+rise*1.33),control2:CGPoint(x:157-x,y:y+rise*1.33))
            }
        }
        let shell = Path { b in
            b.move(to:CGPoint(x:14,y:59))
            b.addCurve(to:CGPoint(x:146,y:59),control1:CGPoint(x:17,y:83),control2:CGPoint(x:143,y:83))
            b.addLine(to:CGPoint(x:134,y:100))
            b.addCurve(to:CGPoint(x:26,y:100),control1:CGPoint(x:131,y:117),control2:CGPoint(x:29,y:117))
            b.closeSubpath()
        }
        let zinc = wash([0x425F72,0x9ABCCB,0xEBF7F8,0x9AB2C2,0xBED4DA,0xE2F5F5,0x7794A9,0x3B5D76,0xB2CAD0],14,146)
        g.fill(shell,with:zinc)
        var texture = g
        texture.clip(to:shell)
        if !small {
            for i in 0..<145 {
                let x = Double((i*71)%129)+15
                let y = Double((i*i*33+i*7)%52)+61
                let r = 1.0+Double(i%5)
                texture.fill(shape([(x-r,y),(x,y-r),(x+r,y+1),(x+1,y+r*0.5)]),
                             with:.color((i%3 == 0 ? deep : Color.white).opacity(0.105)))
            }
            for a in [arc(19,71,14),arc(25,95,12)] {
                texture.stroke(a,with:.color(deep.opacity(0.28)),lineWidth:3.4)
                texture.stroke(a,with:.color(.white.opacity(0.69)),lineWidth:1.6)
            }
        }
        let lip = arc(14,59,18)
        g.stroke(lip,with:.color(ink(0x456477)),style:StrokeStyle(lineWidth:small ? 10:8,lineCap:.round))
        g.stroke(lip,with:zinc,style:StrokeStyle(lineWidth:small ? 7:5,lineCap:.round))
        g.stroke(lip,with:.color(.white.opacity(0.9)),lineWidth:2)
        g.stroke(arc(26,100,13),with:.color(ink(0x7296A7)),lineWidth:4)
        g.stroke(arc(26,99,13),with:.color(.white.opacity(0.8)),lineWidth:1.5)
        for x in [25.0,135.0] {
            g.fill(oval(x-4,71,8,9),with:.color(ink(0x405B70)))
            g.fill(oval(x-3,71,6,6),with:.color(ink(0xE1F1F5)))
        }
    }
}
