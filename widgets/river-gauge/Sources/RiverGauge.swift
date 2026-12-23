import DockMagicKit
import SwiftUI

let ink = Color(red:0.12,green:0.16,blue:0.085)
let moss = Color(red:0.32,green:0.39,blue:0.18)
let paper = Color(red:0.97,green:0.965,blue:0.90)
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
        let size = CGSize(width:438,height:474)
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
                        drawGauge(&ctx,size,height,data.limit.map { $0 / data.top },data.warning,t)
                    }
                }
                .onChange(of: level, initial: true) { previous, next in
                    lastTarget = next.target
                    settle = WaterSettle.change(from: previous, to: next, current: settle,
                                                at: Date.timeIntervalSinceReferenceDate)
                }
                Image(systemName:icon).font(.system(size:s*0.19,weight:.heavy)).foregroundStyle(data.warning ? rust:ink)
                    .frame(width:s*0.34,height:s*0.34)
                    .background(paper,in:Circle())
                    .overlay(Circle().inset(by:s*0.024).stroke(data.warning ? rust:moss,lineWidth:s*0.013))
                    .compositingGroup().shadow(color:ink.opacity(0.6),radius:s*0.018,y:s*0.012)
                    .offset(x:c.size.width*0.245,y:-c.size.height*0.245)
            }.clipShape(shape).brightness(c.isPressed ? -0.16:c.isHovered ? 0.12:0)
            .overlay(shape.strokeBorder(.white.opacity(c.isPopupOpen ? 1:0.28),lineWidth:c.isPopupOpen ? 2:1))
            .scaleEffect(c.isPressed ? 0.9:0.96)
            .tileValue(r.site == nil ? "Choose a place" : "\(old ? "Stale " : "")\(number(data.today)) cubic metres per second\(data.warning ? ", alert" : "")")
        }.dmRefresh {if !c.isPreview {await model.refresh()}}
    }
}


func gaugeY(_ fraction: Double) -> Double { 0.89 - 0.67 * fraction }

func drawGauge(_ g: inout GraphicsContext, _ size: CGSize, _ level: Double,
                       _ limit: Double?, _ warning: Bool, _ time: Double) {
    let w = size.width, h = size.height, s = min(w,h)
    let x = w*0.33, r = s*0.156, y = h*gaugeY(level)
    func bar(_ left: Double,_ top: Double,_ width: Double,_ height: Double,_ color: Color) {
        g.fill(Path(CGRect(x:left,y:top,width:width,height:height)),with:.color(color))
    }
    func wave(_ front: Bool) {
        var p = Path()
        for i in 0...40 {
            let u = Double(i)/40
            let a = u*9 + (front ? time*1.35 : -time*1.05)
            let swell = 0.021*sin(a) + 0.008*sin(2*a)
            let bend = 0.035*max(0,1-pow((u*w-x)/(r*1.45),2))
            let point = CGPoint(x:u*w,y:y+h*(swell + (front ? bend-0.017 : -0.06)))
            if i == 0 { p.move(to:point) } else { p.addLine(to:point) }
        }
        g.stroke(p,with:.color(paper.opacity(front ? 1:0.6)),lineWidth:s*(front ? 0.036:0.018))
        p.addLine(to:CGPoint(x:w,y:h)); p.addLine(to:CGPoint(x:0,y:h))
        let light = warning ? Color.orange:Color(red:0.58,green:0.78,blue:0.66)
        let deep = warning ? Color(red:0.37,green:0.07,blue:0.025):Color(red:0.055,green:0.22,blue:0.21)
        let colors = front ? [light.opacity(0.59),deep.opacity(0.91)]:[light,deep]
        g.fill(p,with:.linearGradient(Gradient(colors:colors),startPoint:CGPoint(x:0,y:y),endPoint:CGPoint(x:0,y:h)))
    }
    wave(false)
    bar(x-r*0.84,h*0.12,2.18*r,h,.black.opacity(0.32))
    bar(x-r,h*0.11,2*r,h,paper)
    let step = h*0.67/8
    for i in 0..<9 {
        let row = h*0.22 + Double(i)*step
        if i%2 == 0 { bar(x-r,row,r*0.83,step,moss) }
        bar(x+r*0.1,row-0.012*s,r*0.9,s*0.024,ink)
        if s >= 45 { bar(x+r*0.54,row+step/2,r*0.46,s*0.014,ink) }
    }
    bar(x+r*0.76,h*0.12,r*0.24,h,ink.opacity(0.26))
    bar(x-r,h*0.13,2*r,h*0.04,ink.opacity(0.35))
    let cap = Path(roundedRect:CGRect(x:x-r*1.17,y:h*0.06,width:r*2.34,height:h*0.08),cornerRadius:s*0.024)
    g.fill(cap,with:.color(paper))
    bar(x-r*1.17,h*0.11,r*2.34,h*0.03,ink.opacity(0.36))
    wave(true)
    for i in 0..<3 {
        let dx = 0.035*sin(time*1.2+Double(i))
        let left = [0.56,0.08,0.45][i]
        bar(w*(left+dx),y+h*(0.1+Double(i)*0.11),s*(i == 1 ? 0.16:0.26),s*0.016,paper.opacity(0.6))
    }
    if let limit {
        let mark = h*gaugeY(limit)
        bar(x-r*1.19,mark-s*0.038,r*2.38,s*0.076,paper)
        bar(x-r*1.19,mark-s*0.021,r*2.38,s*0.042,warning ? ink:rust)
    }
}
