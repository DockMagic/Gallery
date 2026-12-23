import DockMagicKit
import SwiftUI

struct UmbrellaVerdict: DockWidget {
    let id = "umbrella-verdict"
    let name = "Umbrella Verdict"
    let symbol = "umbrella.fill"
    var handlesGlyphTier: Bool { true }
    var tileChrome: TileChrome { .fullBleed }
    var refreshInterval: TimeInterval? { 1800 }
    var previewStates: [PreviewState] { [.empty,.loading,.failed] }
    var previewExamples: [String] { ["Dry","Cached","Bounce"] }
    var popupSizing: PopupSizing {
        let s = CGSize(width:432,height:300)
        return PopupSizing(preferred:s,min:s,max:s)
    }
    func tile(_ c: TileContext) -> some View { VerdictTile(c:c) }
    func popup(_ c: PopupContext) -> some View { VerdictPopup(c:c) }
}
let paper = Color(red:1,green:0.93,blue:0.76)
let ink = Color(red:0.055,green:0.12,blue:0.19)
let tomato = Color(red:1,green:0.31,blue:0.21)
let mint = Color(red:0.36,green:0.86,blue:0.79)

func example(_ state: PreviewState?, _ kind: String?) -> Saved {
    if state == .empty { return Saved() }
    let city = City(id:1,name:"Portland",latitude:45.52,longitude:-122.68,timezone:"America/Los_Angeles",admin1:"Oregon",country:"United States")
    if state == .failed || state == .loading { return Saved(city:city) }
    let start = Date(timeIntervalSince1970:1797951600)
    let values = kind == "Dry" ? [0,0,5,10,12,24,30,24,11,4,0,0] : [5,8,19,42,71,94,83,62,35,22,10,0]
    return Saved(city:city,forecast:Forecast(start:start,values:values,fetched:start.addingTimeInterval(600)))
}

struct Opening {
    let phase: Double
    var spread: Double {
        guard phase > 0 && phase < 1 else { return phase >= 1 ? 1 : 0 }
        return 1 - exp(-9*phase)*(cos(13*phase) + 9.0/13*sin(13*phase))
    }

    // Parameter along the same cubic used for the canopy, and impact time.
    static let impacts = [(0.20,0.28),(0.83,0.40),(0.29,0.55)]
    func drop(_ u: Double, hit: Double) -> (point: CGPoint, opacity: Double)? {
        let t = phase-hit
        guard t > -0.25 && t < 0.40 else { return nil }
        let w = 28+19*spread
        let edge = 69-13*spread
        let v = 1-u
        let x = 50+w*(u*u*u-v*v*v+3*(0.52+0.46*spread)*u*v*(u-v))
        let y = edge-3*u*v*(edge+8)
        let bounce = max(0,t/0.40)
        let fall = max(0,-t/0.25)
        let rise = 32*fall*(2-fall) + 4*12*bounce*(1-bounce)
        let angle = (27-40*spread)*Double.pi/180
        let drift = (u < 0.5 ? -1.0 : 1.0)*bounce*18
        let point = CGPoint(x:x+drift*cos(angle)-rise*sin(angle),y:y-4-drift*sin(angle)-rise*cos(angle))
        return (point,min(1,(1-bounce)*2))
    }
}
struct PrintUmbrella: View, Animatable {
    var spread: Double
    var animatableData: Double {
        get { spread }
        set { spread = newValue }
    }
    var body: some View {
        let opening = Opening(phase:spread)
        let spread = opening.spread
        Canvas { ctx, size in
            let scale = min(size.width,size.height)/100
            ctx.translateBy(x:size.width/2+8*scale*(1-spread),y:size.height/2+3*scale*(1-spread))
            ctx.scaleBy(x:scale,y:scale)
            ctx.rotate(by:.degrees(27 - 40*spread))
            ctx.translateBy(x:-50,y:-50)
            var handle = Path()
            handle.move(to:CGPoint(x:50,y:6))
            handle.addLine(to:CGPoint(x:50,y:80))
            let hook = 15+9*spread
            handle.addCurve(to:CGPoint(x:hook,y:79),control1:CGPoint(x:50,y:98),control2:CGPoint(x:hook,y:98))
            ctx.stroke(handle,with:.color(ink),style:StrokeStyle(lineWidth:14-4*spread,lineCap:.round))
            let w = 28+19*spread
            let y = 69-13*spread
            var cloth = Path()
            cloth.move(to:CGPoint(x:50-w,y:y))
            let shoulder = w*(0.52+0.46*spread)
            cloth.addCurve(to:CGPoint(x:50+w,y:y),control1:CGPoint(x:50-shoulder,y:-8),control2:CGPoint(x:50+shoulder,y:-8))
            for i in 0..<3 {
                let x = 50+w-Double(i)*2*w/3
                cloth.addQuadCurve(to:CGPoint(x:x-2*w/3,y:y),control:CGPoint(x:x-w/3,y:y-8-9*spread))
            }
            cloth.closeSubpath()
            ctx.fill(cloth,with:.color(spread > 0.2 ? tomato : Color(red:0,green:0.64,blue:0.58)))
            var panel = Path()
            panel.move(to:CGPoint(x:50,y:(y-24)/4))
            panel.addQuadCurve(to:CGPoint(x:50+w/3,y:y),control:CGPoint(x:50+w/3,y:22))
            panel.addQuadCurve(to:CGPoint(x:50-w/3,y:y),control:CGPoint(x:50,y:y-8-9*spread))
            panel.addQuadCurve(to:CGPoint(x:50,y:(y-24)/4),control:CGPoint(x:50-w/3,y:22))
            ctx.fill(panel,with:.color(spread > 0.2 ? Color(red:0.79,green:0.12,blue:0.09) : Color(red:0,green:0.31,blue:0.35)))
            if opening.phase > 0 && opening.phase < 1 {
                for (u,hit) in Opening.impacts {
                    guard let drop = opening.drop(u,hit:hit) else { continue }
                    var rain = ctx
                    rain.translateBy(x:drop.point.x,y:drop.point.y)
                    rain.rotate(by:.degrees(40*spread-27))
                    var path = Path()
                    path.move(to:CGPoint(x:0,y:-9))
                    path.addCurve(to:CGPoint(x:0,y:4),control1:CGPoint(x:-2,y:-5),control2:CGPoint(x:-9,y:4))
                    path.addCurve(to:CGPoint(x:0,y:-9),control1:CGPoint(x:9,y:4),control2:CGPoint(x:2,y:-5))
                    rain.fill(path,with:.color(Color(red:0,green:0.41,blue:0.66).opacity(drop.opacity)))
                }
            }
            if spread < 0.25 {
                ctx.fill(Path(roundedRect:CGRect(x:25,y:38,width:50,height:13),cornerRadius:4),with:.color(ink))
                ctx.fill(Path(ellipseIn:CGRect(x:55,y:41,width:7,height:7)),with:.color(paper))
            }
        }
    }
}
struct VerdictTile: View {
    let c: TileContext
    @ObservedObject var model = Rain.shared
    @Environment(\.accessibilityReduceMotion) var reduce
    var body: some View {
        let s = c.isPreview ? example(c.previewState,c.previewExample) : model.saved
        let yes = s.forecast?.onset != nil
        let stale = c.isPreview ? c.previewState == .failed || c.previewExample == "Cached" : model.failed || (s.forecast.map{Date().timeIntervalSince($0.fetched)>=3600} ?? false)
        let word = s.forecast == nil ? (s.city == nil ? "+" : (stale ? "?" : "…")) : (yes ? "YES" : "NO")
        let h = c.size.height
        let d = min(h,c.size.width)
        let tiny = c.tier == .glyph
        let shape = RoundedRectangle(cornerRadius:d*0.22,style:.continuous)
        let animate = model.ready && !reduce && c.dockVisible && !c.isPreview
        VStack(spacing:0) {
            PrintUmbrella(spread:c.previewExample == "Bounce" ? 0.40 : (yes ? 1 : 0))
                .frame(height:h*(tiny ? 0.93 : (yes ? 0.55 : 0.63)))
                .animation(animate && yes ? .linear(duration:0.92) : nil,value:yes)
                .id(animate)
            if !tiny {
                Text(word).font(.system(size:h*0.32,weight:.black,design:.rounded))
                    .foregroundStyle(ink).frame(height:h*0.34)
            }
        }
        .frame(width:c.size.width,height:h)
        .opacity(stale && s.forecast != nil ? 0.46 : 1)
        .clipShape(shape)
        .background(shape.fill(c.isPressed ? mint : c.isHovered ? .white : paper))
        .overlay(shape.strokeBorder(c.isPopupOpen ? tomato : .clear,lineWidth:d*0.065))
        .overlay(alignment:.topTrailing) {
            if stale && s.forecast != nil {
                Image(systemName:"clock.fill")
                    .resizable().scaledToFit().foregroundStyle(ink,paper)
                    .frame(width:d*0.36,height:d*0.36)
                    .background(paper,in:Circle()).padding(d*0.04)
            }
        }
        .scaleEffect(c.isPressed ? 0.91 : 0.98)
        .tileValue(s.forecast == nil ? "Open for setup or forecast status" : word + (stale ? ", old forecast" : ""))
        .dmRefresh { if !c.isPreview { await model.refresh() } }
    }
}
