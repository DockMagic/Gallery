import DockMagicKit
import SwiftUI

let ink = Color(red:0.12,green:0.16,blue:0.085)
let moss = Color(red:0.32,green:0.39,blue:0.18)
let lime = Color(red:0.82,green:0.91,blue:0.49)
let rust = Color(red:0.73,green:0.21,blue:0.08)
struct RiverGauge: DockWidget {
    let id = "river-gauge"
    let name = "River Gauge"
    let symbol = "water.waves"
    var handlesGlyphTier:Bool {true}
    var tileChrome:TileChrome {.fullBleed}
    var refreshInterval:TimeInterval? {21600}
    var previewStates:[PreviewState] {[.empty,.loading,.failed]}
    var previewExamples:[String] {["Warning"]}
    var popupSizing:PopupSizing {
        let size = CGSize(width:426,height:454)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    func tile(_ c:TileContext) -> some View {GaugeFace(c:c)}
    func popup(_ c:PopupContext) -> some View {Panel(c:c)}
}
struct WaterLevel: Equatable {
    let target: Double
    let moving: Bool
}

struct WaterSettle {
    let start: Double
    let end: Double
    let began: TimeInterval

    func height(at time: TimeInterval) -> Double {
        let elapsed = time - began
        guard elapsed > 0 else { return start }
        guard elapsed < 2 else { return end }
        // Underdamped step response with zero initial speed and a 4.3% overshoot.
        let phase = 4 * elapsed
        let residual = exp(-phase) * (cos(phase) + sin(phase))
        return end + (start - end) * residual
    }

    static func change(from old: WaterLevel, to new: WaterLevel,
                       current: WaterSettle?, at time: TimeInterval) -> WaterSettle? {
        guard old.moving, new.moving, old.target != new.target else { return nil }
        return WaterSettle(start: current?.height(at: time) ?? old.target,
                           end: new.target, began: time)
    }
}

struct GaugeFace:View {
    let c:TileContext
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var settle: WaterSettle?
    @State private var lastTarget: Double?
    @ObservedObject var model = Station.shared
    var body:some View {
        TimelineView(.periodic(from:.now,by:60)) { clock in
            let r = model.snapshot(c.isPreview,c.previewState,c.previewExample,clock.date)
            let data = Window(r,clock.date)
            let level = WaterLevel(target: (data.today ?? 0) / data.top,
                                   moving: !reduceMotion && c.dockVisible && !c.isPreview)
            let old = (r.fetched != nil && data.today == nil) || (c.isPreview ? c.previewState == .failed : model.failed) || (r.fetched.map{clock.date.timeIntervalSince($0)>21660} ?? false)
            let s = min(c.size.width,c.size.height)
            let icon = r.site == nil ? "plus" : old ? "exclamationmark.circle" : data.today == nil ? "ellipsis" : data.warning ? "exclamationmark.triangle.fill" : data.arrow
            let shape = RoundedRectangle(cornerRadius:s*0.21,style:.continuous)
            ZStack {
                LinearGradient(colors:data.warning ? [rust,Color(red:0.46,green:0.08,blue:0.02)] : [moss,ink],startPoint:.topLeading,endPoint:.bottomTrailing)
                DMAnimation(c,fps:8) { t in
                    // Hold the previous mark until onChange starts the new transition.
                    let resting = lastTarget ?? level.target
                    let height = level.moving
                        ? (settle?.height(at: Date.timeIntervalSinceReferenceDate) ?? resting)
                        : level.target
                    Canvas { ctx,size in
                        let w = size.width, h = size.height
                        let x = w*0.17, pw = s*0.28
                        ctx.fill(Path(roundedRect:CGRect(x:x,y:h*0.08,width:pw,height:h),cornerRadius:s*0.035),with:.color(.white))
                        for i in 0..<12 {
                            let length = pw * (i%2 == 0 ? 0.74:0.38)
                            ctx.fill(Path(CGRect(x:x+pw-length,y:h*(0.14+Double(i)*0.07),width:length+0.2,height:h*0.034)),with:.color(i%4 == 0 ? rust:ink))
                        }
                        let y = h*(0.88-0.61*height)
                        for j in 0...1 {
                            var path = Path()
                            for i in 0...36 {
                                let f = Double(i)/36
                                let a = f*8 + (j == 0 ? t*1.18 : -t*1.54)
                                let p = CGPoint(x:w*f,y:y+h*(0.027*sin(a)+0.012*sin(a*2.1)+Double(j)*0.055))
                                if i == 0 {path.move(to:p)} else {path.addLine(to:p)}
                            }
                            ctx.stroke(path,with:.color(.white.opacity(j == 0 ? 0.95:0.45)),lineWidth:s*0.047)
                            path.addLine(to:CGPoint(x:w,y:h+2)); path.addLine(to:CGPoint(x:0,y:h+2))
                            let wave = data.warning ? rust : j == 0 ? lime:moss
                            ctx.fill(path,with:.linearGradient(Gradient(colors:[wave.opacity(0.81),ink.opacity(j == 0 ? 0.25:0.76)]),startPoint:CGPoint(x:0,y:y),endPoint:CGPoint(x:0,y:h)))
                        }
                    }
                }
                .onChange(of: level, initial: true) { previous, next in
                    lastTarget = next.target
                    settle = WaterSettle.change(from: previous, to: next, current: settle,
                                                at: Date.timeIntervalSinceReferenceDate)
                }
                Image(systemName:icon).font(.system(size:s*0.34,weight:.black)).foregroundStyle(.white)
                    .shadow(color:ink,radius:1.4,y:1)
                    .offset(x:c.size.width*0.2,y:-c.size.height*0.11)
            }.clipShape(shape).brightness(c.isPressed ? -0.16:c.isHovered ? 0.12:0)
            .overlay(shape.strokeBorder(.white.opacity(c.isPopupOpen ? 1:0.28),lineWidth:c.isPopupOpen ? 2:1))
            .scaleEffect(c.isPressed ? 0.9:0.96)
            .tileValue(r.site == nil ? "Choose a place" : "\(old ? "Stale " : "")\(number(data.today)) cubic metres per second\(data.warning ? ", alert" : "")")
        }.dmRefresh {if !c.isPreview {await model.refresh()}}
    }
}
