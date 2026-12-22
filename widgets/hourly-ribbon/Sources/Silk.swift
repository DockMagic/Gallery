import SwiftUI

let cream = Color(red:1,green:0.977,blue:0.925)
let ink = Color(red:0.22,green:0.21,blue:0.30)
let plum = Color(red:0.43,green:0.37,blue:0.46)
let rose = Color(red:0.69,green:0.29,blue:0.29)

func silkColor(_ temp: Double, low: Double, high: Double) -> Color {
    let relative = (temp-low+max(0,6-high+low)/2)/max(6,high-low)
    let v = relative*0.68 + min(1,max(0,(temp+5)/40))*0.32
    return Color(red:0.27+0.73*sin(v*1.57),green:0.66-0.17*v,blue:0.98-0.57*v*v)
}

struct FabricMotion {
    let phase, lift, center: Double
    let skipOpening, reduced: Bool
    var progress: Double { reduced || skipOpening ? 1 : min(1,max(0,phase)) }
    var reveal: Double { min(1,progress*1.32) }
    func ripple(at u: Double) -> Double {
        guard !reduced else { return 0 }
        let opening = progress == 1 ? 0 : sin(progress * .pi)*sin(13*u-8*progress)
        guard lift > 0 else { return opening }
        // A moving fold and two smaller crests travel with the pointer.
        let d = u-center
        return opening - lift*exp(-48*d*d)*cos(31*d-0.65*sin(12*center))
    }
}

struct Silk: View, Animatable {
    let rows: [Reading]
    var cursor: Double? = nil
    var phase: Double = 1
    var lift: Double = 0
    var skipOpening = false
    var reduced = false
    var animatableData: AnimatablePair<Double,AnimatablePair<Double,Double>> {
        get { .init(phase,.init(lift,cursor ?? 0)) }
        set {
            phase = newValue.first
            lift = newValue.second.first
            if cursor != nil { cursor = newValue.second.second }
        }
    }
    var body: some View {
        Canvas { g,size in
            let tile = cursor == nil
            let inset = tile ? 0.0 : 10.0
            let w = Double(size.width)-2*inset, h = Double(size.height)
            let t = rows.map(\.temp)
            guard let lo = t.min(), let hi = t.max(), t.count > 1 else { return }
            let last = Double(t.count-1)
            let motion = FabricMotion(phase:phase,lift:lift,center:(cursor ?? 0)/last,
                                      skipOpening:skipOpening,reduced:reduced)
            let grad = Gradient(colors:t.map{silkColor($0,low:lo,high:hi)})
            let paint = GraphicsContext.Shading.linearGradient(grad,startPoint:CGPoint(x:inset,y:0),endPoint:CGPoint(x:w+inset,y:0))
            func sample(_ u: Double) -> (Double,Double) {
                let p = min(last,max(0,u*last))
                let i = min(t.count-2,Int(p)), f = p-Double(i)
                let a = t[max(0,i-1)], b = t[i], c = t[i+1], d = t[min(t.count-1,i+2)]
                let value = b+0.5*f*((c-a)+f*((2*a-5*b+4*c-d)+f*(3*(b-c)+d-a)))
                let ripple = motion.ripple(at:u)
                let y = 0.5 + ((lo+hi)/2-value)/max(3,hi-lo)*(tile ? 0.48 : 0.57)
                let wave = sin(u*(tile ? 7 : 12)+0.4)
                return (h*(y+wave*0.035+ripple*0.05), h*(tile ? 0.17 : 0.118)*(1+0.26*wave+0.15*ripple))
            }
            if !tile {
                for i in 0...24 {
                    let x = inset+w*Double(i)/24
                    let major = i%6 == 0
                    g.fill(Path(CGRect(x:x,y:major ? 4 : h-6,width:1,height:major ? h-4 : 6)),with:.color(plum.opacity(major ? 0.14 : 0.32)))
                }
            }
            let count = max(2,Int(max(24,w/2)*motion.reveal))
            let points = (0...count).map { i -> (Double,Double,Double) in
                let u = motion.reveal*Double(i)/Double(count)
                let (y,r) = sample(u)
                return (inset+w*u,y,r)
            }
            func band(_ upper:Double,_ lower:Double,_ bend:Double = 0) -> Path {
                var p = Path()
                for (x,y,r) in points {
                    let v = CGPoint(x:x,y:y+r*(upper+bend*sin(x/w*14)))
                    if p.isEmpty { p.move(to:v) } else { p.addLine(to:v) }
                }
                for (x,y,r) in points.reversed() { p.addLine(to:CGPoint(x:x,y:y+r*(lower+bend*sin(x/w*14)))) }
                p.closeSubpath()
                return p
            }
            g.fill(band(-1,1),with:paint)
            g.fill(band(0.47,1),with:.color(ink.opacity(0.12)))
            g.fill(band(-1,-0.74),with:.color(.white.opacity(0.36)))
            g.fill(band(-0.54,-0.12,0.39),with:.color(.white.opacity(0.28)))
            g.fill(band(-0.15,-0.08,0.39),with:.color(.white.opacity(0.55)))
            if let cursor, cursor/last <= motion.reveal {
                let x = inset+w*cursor/last, y = sample(cursor/last).0
                g.fill(Path(CGRect(x:x-0.75,y:3,width:1.5,height:h-3)),with:.color(ink.opacity(0.52)))
                for (radius,color) in [(9.0,ink),(7.5,cream),(4.5,ink)] {
                    g.fill(Path(ellipseIn:CGRect(x:x-radius,y:y-radius,width:2*radius,height:2*radius)),with:.color(color))
                }
            }
        }
    }
}
