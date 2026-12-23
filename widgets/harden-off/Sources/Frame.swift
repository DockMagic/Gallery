import DockMagicKit
import SwiftUI
extension Color {
    init(_ rgb:Int) {
        self.init(red:Double(rgb>>16)/255,green:Double((rgb>>8)&255)/255,blue:Double(rgb&255)/255)
    }
}
let ink = Color(0x102c2b), cream = Color(0xfff2cf), mint = Color(0xbde58e), pine = Color(0x254846), gold = Color(0xffc568)

enum LidScene {
    case tile(TileContext)
    case popup(PopupContext)
}

enum LidMotion {
    static let duration = 0.7

    static func angle(from start: Double, to end: Double, elapsed: Double) -> Double {
        func ease(_ t: Double) -> Double { t*t*(3-2*t) }
        if elapsed <= 0 { return start }
        if elapsed >= duration { return end }
        let peak = start + 22
        if elapsed < 0.4 { return start + 22 * ease(elapsed / 0.4) }
        return peak + (end - peak) * ease((elapsed - 0.4) / 0.3)
    }
}

struct Greenhouse: View {
    var tray:Tray?
    var lift:Int
    var scene: LidScene? = nil
    @Environment(\.accessibilityReduceMotion) var reduce
    @State private var started: TimeInterval?
    private var target: Double { tray?.angle ?? 0 }

    private func art(_ start: TimeInterval? = nil) -> FrameArt {
        let step = 77 / Double(Tray.limit(tray?.days ?? 7))
        let elapsed = start.map { ProcessInfo.processInfo.systemUptime - $0 } ?? LidMotion.duration
        let angle = LidMotion.angle(from: max(5,target-step), to:target, elapsed:elapsed)
        let wide: Bool
        if case .tile(let c) = scene { wide = c.edge != .bottom && c.size.height >= 45 }
        else { wide = false }
        return FrameArt(angle:angle, planted:tray != nil, outside:tray?.out != nil,
                        wide:wide, notch:tray.map { $0.dates.count + 1 } ?? 0)
    }

    var body: some View {
        Group {
            if let started, let scene, !reduce {
                switch scene {
                case .tile(let c):
                    DMAnimation(c, fps:30) { _ in art(started) }
                case .popup(let c):
                    DMAnimation(c, fps:30) { _ in art(started) }
                }
            } else { art() }
        }
        .onChange(of: lift) { _,_ in
            if !reduce { started = ProcessInfo.processInfo.systemUptime }
        }
        .onChange(of: tray?.id) { _,_ in started = nil }
        .onChange(of: reduce) { _,_ in started = nil }
        .task(id: started) {
            guard let started else { return }
            do {
                try await Task.sleep(for: .seconds(LidMotion.duration))
                try Task.checkCancellation()
                if self.started == started { self.started = nil }
            } catch { return }
        }
    }
}
struct FrameArt:View {
    var angle:Double
    var planted:Bool
    var outside:Bool
    var wide:Bool
    var notch:Int
    var body:some View {
        Canvas { g,size in
            let a = angle*Double.pi/180
            let x = 35*cos(a), y = 28*cos(a)-65*sin(a)-10*sin(2*a)
            let tiny = size.height < 46 || size.width < 52
            let top = planted ? -28.0 : 40.0
            let stretch = wide && planted ? 1.65 : 1.0
            let bottom = 47+73*stretch
            let height = bottom-top
            let sy = min(size.height/height, size.width/152)
            let sx = wide ? size.width/166 : min(size.width/166,sy*1.5)
            g.translateBy(x:size.width/2-80*sx,y:size.height/2-(top+bottom)/2*sy)
            g.scaleBy(x:sx,y:sy)
            typealias P = CGPoint
            func p(_ x:Double,_ y:Double)->P { P(x:x,y:y+max(0,y-47)*(stretch-1)) }
            func path(_ pts:[P])->Path {
                var b = Path()
                b.addLines(pts)
                return b
            }
            func poly(_ pts:[P],_ c:Color) { g.fill(path(pts),with:.color(c)) }
            func line(_ pts:[P],_ c:Color,_ w:Double) { g.stroke(path(pts),with:.color(c),style:StrokeStyle(lineWidth:w,lineCap:.round,lineJoin:.round)) }
            func oval(_ x:Double,_ y:Double,_ w:Double,_ h:Double,_ c:Color) {
                g.fill(Path(ellipseIn:CGRect(x:x,y:p(x,y).y,width:w,height:h*(y>47 ? stretch:1))),with:.color(c))
            }
            let wood = Color(0xd47b40), light = Color(0xffbf72), dark = Color(0x813c28)
            oval(6,98,150,21,Color.black.opacity(0.25))
            poly([p(8,47),p(116,47),p(151,75),p(43,75)],dark)
            poly([p(15,51),p(113,51),p(141,73),p(43,73)],Color(0x382623))
            line([p(43,75),p(8,47),p(116,47),p(151,75)],light,5)
            poly([p(8,47),p(43,75),p(43,111),p(8,87)],dark)
            poly([p(43,75),p(151,75),p(151,111),p(43,111)],wood)
            line([p(8,48),p(43,76),p(151,76)],light,5)
            if !tiny {
                line([p(10,68),p(43,94),p(150,94)],dark.opacity(0.65),2)
                line([p(45,96),p(149,96)],light.opacity(0.6),1)
                for u in [48.0,139.0] {
                    poly([p(u,79),p(u+7,79),p(u+7,111),p(u,111)],light)
                    for v in [83.0,104.0] { oval(u+2,v,3,3,dark) }
                }
                for i in 0..<8 {
                    let u = Double((i*31)%57)+60, v = Double(i*7%25)+82
                    line([p(u,v),p(u+13,v)],dark.opacity(0.3),1)
                }
            }
            let l = p(8+x,47+y), r = p(116+x,47+y)
            line([p(43,75),l],dark,6)
            line([p(42,75),l],light,3)

            let rim = [p(8,47),l,r,p(116,47),p(8,47)]
            func drawGlass() {
                poly(rim,Color(outside ? 0x93eaff:0x91dcd6).opacity(y > 0 && planted ? 0.22:0.54))
                for offset in [15.0,64.0] {
                    poly([p(offset,47),p(offset+11,47),p(offset+x+26,47+y),p(offset+x+15,47+y)],Color.white.opacity(y > 0 && planted ? 0.28:0.55))
                }
                line([p(62,47),p(62+x,47+y)],cream,3)
                line(rim.map{ P(x:$0.x,y:$0.y+3) },dark,tiny ? 8:5)
                line(rim,light,tiny ? 7:4.5)
                line([l,r],cream,tiny ? 4:2)
                line([P(x:l.x+44,y:l.y+4),P(x:l.x+63,y:l.y+4)],ink,5)
            }
            if y <= 0 || !planted { drawGlass() }
            if planted {
                let n = tiny ? (wide ? 3:2) : 3
                for i in 0..<n {
                    let u = (tiny ? 51.0:48.0)+Double(i)*(tiny ? 60:63)/Double(n-1)
                    let v = 71.0-Double(i%2)*4
                    let h = tiny ? 21.0:10+angle*0.21
                    let radius = tiny ? (wide ? 14.0:24.0):13.0
                    let depth = tiny ? 16.0:10.0
                    line([p(u,v),p(u,v-h)],ink,tiny ? 11:5)
                    line([p(u,v),p(u,v-h)],mint,tiny ? 6:3)
                    for s in [-1.0,1.0] {
                        var leaf = Path()
                        leaf.move(to:p(u,v-h+6))
                        leaf.addQuadCurve(to:p(u+s*radius,v-h-depth),control:p(u-s*3,v-h-depth-2))
                        leaf.addQuadCurve(to:p(u,v-h+6),control:p(u+s*radius,v-h+9))
                        g.stroke(leaf,with:.color(ink),lineWidth:tiny ? 5:2)
                        g.fill(leaf,with:.color(s>0 ? Color(0xe0ff85):Color(0x8ede43)))
                    }
                }
                if y > 0 { drawGlass() }
                // The stay pivots from the front post. The seated pin marks its upper notch.
                let base = p(146,82)
                let width = tiny ? 13.0:10.0
                line([base,r],dark,width+3)
                line([base,r],gold,width)
                line([P(x:base.x-3,y:base.y),P(x:r.x-3,y:r.y)],cream,2)
                let slots = min(notch,max(1,Int((base.y-r.y)/(tiny ? 13:6))))
                for i in 1..<slots {
                    let f = Double(i)/Double(slots)
                    let u = r.x+(base.x-r.x)*f, v = r.y+(base.y-r.y)*f
                    line([P(x:u+width*0.56,y:v-2),P(x:u,y:v+1)],dark,tiny ? 4:2.8)
                }
                let d = tiny ? 8.0:6.5
                oval(r.x-d,47+y-d,2*d,2*d,ink)
                oval(r.x-d+2,47+y-d+2,2*d-4,2*d-4,gold)
                oval(r.x-2,47+y-3,4,4,cream)
                oval(143,79,6,6,dark)
            }
        }
    }
}
