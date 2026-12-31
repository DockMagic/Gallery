import SwiftUI

let wine = Color(red:0.47,green:0.055,blue:0.14)
let ink = Color(red:0.19,green:0.13,blue:0.10)
let blue = Color(red:0.11,green:0.29,blue:0.44)
let cream = Color(red:1,green:0.964,blue:0.86)
let gold = Color(red:0.76,green:0.55,blue:0.26)

struct Leaves: View {
    var body: some View {
        Canvas { g,s in
            g.scaleBy(x:s.width/100,y:s.height/100)
            var stem = Path()
            stem.move(to:.init(x:8,y:94))
            stem.addQuadCurve(to:.init(x:88,y:7),control:.init(x:61,y:65))
            g.stroke(stem,with:.color(blue),lineWidth:2)
            for (x,y,a,l) in [(28.0,81.0,-104.0,40.0),(29,80,12,39),(46,65,-89,47),(49,62,-3,46),(62,47,-76,39),(65,43,-14,33),(75,28,-52,34)] {
                var h = g
                h.translateBy(x:x,y:y)
                h.rotate(by:.degrees(a))
                var leaf = Path()
                leaf.move(to:.zero)
                leaf.addQuadCurve(to:.init(x:l,y:0),control:.init(x:l*0.52,y:-15))
                leaf.addQuadCurve(to:.zero,control:.init(x:l*0.56,y:11))
                h.fill(leaf,with:.color(blue.opacity(0.9)))
                var vein = Path()
                vein.move(to:.zero); vein.addLine(to:.init(x:l*0.8,y:-1))
                h.stroke(vein,with:.color(cream),lineWidth:0.9)
            }
            for (x,y) in [(9,62),(12,51),(86,49),(76,75)] {
                g.fill(Path(ellipseIn:CGRect(x:x,y:y,width:7,height:7)),with:.color(wine))
            }
        }
    }
}
struct Spread: View {
    var bookmark = true
    var body: some View {
        Canvas { g,s in
            let w = s.width, h = s.height, m = w/2
            let b = min(h*0.07,w*0.04)
            let rect = CGRect(origin:.zero,size:s)
            let cover = Path(roundedRect:rect,cornerRadius:b*0.8)
            g.fill(cover,with:.linearGradient(.init(colors:[wine,ink,wine]),startPoint:.zero,endPoint:.init(x:w,y:h)))
            g.stroke(Path(roundedRect:rect.insetBy(dx:b*0.32,dy:b*0.32),cornerRadius:b*0.5),with:.color(gold),lineWidth:0.8)
            for side in [-1.0,1.0] {
                var f = g
                f.translateBy(x:m,y:0); f.scaleBy(x:side,y:1)
                for i in (0...4).reversed() {
                    let t = CGFloat(i)/4
                    let x = m-b*(0.94-0.38*t), y = b*(1.12+0.54*t)
                    let low = h-b*(1.24-0.68*t)
                    var p = Path()
                    p.move(to:.init(x:0,y:y+0.42*b))
                    p.addQuadCurve(to:.init(x:x,y:y),control:.init(x:x*0.37,y:y-b*0.76))
                    p.addLine(to:.init(x:x,y:low))
                    p.addQuadCurve(to:.init(x:0,y:low+0.24*b),control:.init(x:x*0.45,y:low-b*0.65))
                    p.closeSubpath()
                    let shade = Gradient(stops:[.init(color:ink.opacity(0.86),location:0),.init(color:Color(red:0.9,green:0.81,blue:0.65),location:0.034),.init(color:cream,location:0.14),.init(color:Color(red:1,green:0.98,blue:0.91),location:0.6),.init(color:cream,location:0.96),.init(color:gold.opacity(0.6),location:1)])
                    f.fill(p,with:i == 0 ? .linearGradient(shade,startPoint:.zero,endPoint:.init(x:x,y:0)) : .color(cream))
                    f.stroke(p,with:.color(ink.opacity(0.46)),lineWidth:0.65)
                }
            }
            let x = w*0.84, d = b*0.48
            guard bookmark else { return }
            var ribbon = Path()
            ribbon.addLines([.init(x:x-d,y:0),.init(x:x+d,y:0),.init(x:x+d,y:b*2.75),.init(x:x,y:b*2.32),.init(x:x-d,y:b*2.75)])
            g.fill(ribbon,with:.linearGradient(.init(colors:[wine,Color.red.opacity(0.8),wine]),startPoint:.init(x:x-d,y:0),endPoint:.init(x:x+d,y:0)))
        }.allowsHitTesting(false)
    }
}

// Keep the previous passage through the update that starts a turn.
struct TurningBook<Page:View>: View {
    let passage: Passage?
    let phase: Double?
    @ViewBuilder var page: (Passage?,Bool) -> Page
    @Environment(\.accessibilityReduceMotion) var reduce
    @State private var retained: Passage?
    @State private var progress = 0.0
    @State private var running = false
    var body: some View {
        let old = phase == nil ? retained : Passage.sample
        let changing = old != nil && passage != nil && old?.id != passage?.id
        page(passage,false)
            .overlay {
                if let old, phase != nil || (!reduce && changing) {
                    PaperTurn(front:page(old,true),back:page(passage,true),animatableData:phase ?? progress)
                        .allowsHitTesting(false)
                }
            }
            .allowsHitTesting(!running)
            .onAppear { retained = passage }
            .onChange(of:passage?.id) { _,target in
                guard !reduce, retained != nil, target != nil, phase == nil else {
                    retained = passage; running = false; progress = 0; return
                }
                running = true
                withAnimation(.easeInOut(duration:0.8),completionCriteria:.removed) {
                    progress = 1
                } completion: {
                    retained = passage
                    running = false
                    progress = 0
                }
            }
            .onChange(of:passage) { _,_ in
                if retained?.id == passage?.id { retained = passage }
            }
    }
}
struct LeafPosition {
    let progress: CGFloat
    var verso: Bool { progress >= 0.5 }
    var side: CGFloat { verso ? -1 : 1 }
    var extent: CGFloat { abs(cos(.pi * progress)) }
    var lift: CGFloat { sin(.pi * progress) }
}
struct PaperTurn<Page:View>: View, Animatable {
    let front: Page
    let back: Page
    var animatableData: Double
    var body: some View {
        Canvas { context,size in
            guard let old = context.resolveSymbol(id:0), let new = context.resolveSymbol(id:1) else { return }
            let t = CGFloat(max(0,min(1,animatableData)))
            let w = size.width, h = size.height, spine = w/2
            let large = w > 400
            let count = large ? 84 : 20
            let rect = CGRect(origin:.zero,size:size)
            // The next spread is underneath. Keep the outgoing left page
            // fixed until the reverse of the right leaf covers it.
            var left = context
            left.clip(to:Path(CGRect(x:0,y:0,width:spine,height:h)))
            left.draw(old,in:rect)

            let leaf = LeafPosition(progress:t)
            let face = leaf.verso ? new : old
            let side = leaf.side
            let lift = leaf.lift
            let extent = leaf.extent
            func point(_ u:CGFloat) -> CGPoint {
                let bend = 0.36 * lift * u * (1-u)
                return CGPoint(x:spine + side*spine*extent*(u+bend),
                               y:-h*lift*(0.061*u+0.063*sin(.pi*u)))
            }
            let edge = point(large ? 0.923 : 1).x
            let shadow = min(w*0.085,36)*lift
            if shadow > 0.1 {
                let end = edge+side*shadow
                context.fill(Path(CGRect(x:min(edge,end),y:h*0.06,width:shadow,height:h*0.87)),
                             with:.linearGradient(.init(colors:[ink.opacity(0.38*lift),.clear]),startPoint:.init(x:edge,y:0),endPoint:.init(x:end,y:0)))
            }
            guard extent > 0.001 else { return }
            for i in 0..<count {
                let u = CGFloat(i)/CGFloat(count)
                let a = point(u), b = point(CGFloat(i+1)/CGFloat(count))
                let dx = side*spine/CGFloat(count)
                let sx = (b.x-a.x)/dx, slope = (b.y-a.y)/dx
                let origin = spine + side*spine*u
                var g = context
                g.clip(to:Path(CGRect(x:min(a.x,b.x)-0.35,y:0,width:abs(a.x-b.x)+0.7,height:h)))
                g.concatenate(CGAffineTransform(a:sx,b:slope,c:0,d:1+0.07*lift,tx:a.x-sx*origin,ty:a.y-slope*origin))
                if large {
                    g.clip(to:Path(rect.insetBy(dx:26,dy:39)))
                }
                g.draw(face,in:rect)
                let shade = (leaf.verso ? 0.32 : 0.21) + 0.18*cos(u*5)
                g.fill(Path(rect),with:.color(ink.opacity(shade*lift)))
            }
        } symbols: {
            ForEach([0,1],id:\.self) { $0 == 0 ? front : back }
        }.clipped()
    }
}
extension Passage {
    static let next = Passage(quote:"I dwell in Possibility —",book:"Poems",author:"Emily Dickinson",thought:"I like the idea of a poem as a house with room for another window.")
    static func phase(_ example:String?) -> Double? {
        example == "Lift" ? 0.29 : example == "Settle" ? 0.74 : nil
    }
}
