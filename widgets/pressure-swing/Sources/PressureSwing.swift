import DockMagicKit
import SwiftUI

let gold=Color(red:1,green:0.81,blue:0.51)
let sea=Color(red:0.23,green:0.94,blue:0.84)
let ink=Color(red:0.018,green:0.066,blue:0.104)
let slate=Color(red:0.09,green:0.22,blue:0.27)
let mist=Color(red:0.71,green:0.83,blue:0.84)
let panel=LinearGradient(colors:[slate,ink,Color(red:0.03,green:0.13,blue:0.17)],startPoint:.topLeading,endPoint:.bottomTrailing)
struct PressureSwing:DockWidget {
    let id="pressure-swing", name="Pressure Swing", symbol="barometer"
    var tileWidth:TileWidth{.extraWide}
    var handlesGlyphTier:Bool{true}
    var tileChrome:TileChrome{.fullBleed}
    var refreshInterval:TimeInterval?{3600}
    var previewStates:[PreviewState]{[.empty,.loading,.failed]}
    var popupSizing:PopupSizing {
        let s=CGSize(width:490,height:546)
        return PopupSizing(preferred:s,min:s,max:s)
    }
    func tile(_ c:TileContext)->some View {Face(c:c)}
    func popup(_ c:PopupContext)->some View {Journal(c:c)}
}
enum TubeContext {
    case tile(TileContext), popup(PopupContext)
    var active:Bool {
        switch self {
        case .tile(let c): return c.dockVisible && !c.isPreview
        case .popup(let c): return !c.isPreview
        }
    }
}
struct LiquidShift {
    let start:Date
    let from,to:Double
    func wobble(at date:Date)->(bounce:Double,tilt:Double) {
        let t=(date.timeIntervalSince(start)-0.4)/0.7
        guard t>0,t<1,from != to else{return (0,0)}
        let amplitude=(from<to ? 1.0 : -1.0)*exp(-2*t)*(1-t)
        return (3.4*amplitude*sin(5*Double.pi*t),0.54*amplitude*sin(6*Double.pi*t))
    }
    func level(at date:Date)->Double {
        let remaining = 1 - min(1,max(0,date.timeIntervalSince(start)/0.4))
        return to + (from-to)*remaining*remaining
    }
}
struct Tube:View {
    let context:TubeContext
    @State private var shift:LiquidShift?
    init(_ context:TubeContext,series:Series?) {
        self.context=context
        self.series=series
    }
    let series:Series?
    @Environment(\.accessibilityReduceMotion) var reduce
    var body:some View {
        let target=series?.level ?? 0
        let animate=context.active && !reduce
        Group {
            if animate, let shift {
                switch context {
                case .tile(let c):
                    DMAnimation(c,fps:24){ _ in moving(shift,at:Date()) }
                case .popup(let c):
                    DMAnimation(c,fps:24){ _ in moving(shift,at:Date()) }
                }
            } else {
                StormGlass(level:target,bounce:0,tilt:0)
            }
        }
        .onChange(of:target){ old,new in
            let now=Date()
            shift=animate ? LiquidShift(start:now,from:shift?.level(at:now) ?? old,to:new) : nil
        }
        .onChange(of:animate){ _,enabled in if !enabled {shift=nil} }
        .task(id:shift?.start){
            guard shift != nil else{return}
            do {try await Task.sleep(for:.milliseconds(1100))} catch {return}
            if !Task.isCancelled {shift=nil}
        }
    }
    func moving(_ shift:LiquidShift,at now:Date)->some View {
        let motion=shift.wobble(at:now)
        return StormGlass(level:shift.level(at:now),bounce:motion.bounce,tilt:motion.tilt)
    }
}
struct Face:View {
    let c:TileContext
    @ObservedObject var m=Station.shared
    var body:some View {
        let b=c.isPreview ? Book.example(c.previewState):m.book
        let s=b.series
        let h=c.size.height,w=c.size.width
        let full=c.tier == .full, narrow=w<1.6*h
        let empty=c.isPreview ? c.previewState == .empty : m.ready && b.town==nil
        let loading=c.isPreview ? c.previewState == .loading : m.busy || (!m.ready && m.message.isEmpty)
        let status=empty ? "Set town":loading ? "Loading":m.message=="Offline" ? "Offline":"Retry"
        Group {
            let old = !c.isPreview && (s?.stale(Date())==true || (!m.message.isEmpty && !m.choosing))
            let tiny=narrow && !full
            let glyph=tiny && c.tier == .glyph
            let numbered = !narrow && h>=74 && w>=180
            HStack(spacing:tiny ? 1:narrow ? 2:5){
                if !glyph {
                    Tube(.tile(c),series:s)
                        .frame(width:numbered ? min(74,w*0.29):tiny ? w*0.20:min(w*0.22,h*0.4),height:h-5).padding(.leading,numbered ? 6:0)
                }
                VStack(spacing:0){
                    if let s, tiny || c.tier == .glyph {
                        if !old {
                            Text(direction(s.delta)).font(.system(size:glyph ? 10:12,weight:.heavy)).foregroundStyle(sea)
                                .frame(height:glyph ? 9:12)
                        }
                    }
                    if full {Text(narrow ? "hPa":"Sea level · hPa").foregroundStyle(gold).font(.system(size:max(10,h*0.17),weight:.semibold))}
                    if let s {
                        if tiny || c.tier == .glyph {
                            Text(old ? "Saved":s.reading).font(.system(size:glyph ? 11:tiny ? w*0.245:h*0.52,weight:.bold).width(.compressed)).fixedSize().scaleEffect(x:glyph ? 0.9:1,y:1)
                        }else{
                        Text(s.reading).font(.system(size:h*(full ? 0.4:0.53),weight:.bold,design:.rounded)).monospacedDigit().minimumScaleFactor(0.45)
                        }
                        if full || c.tier == .compact && !narrow {
                            Text(old ? "Saved":trend(s.delta)+(full && !narrow ? "  "+s.change+" / 3h":"")).font(.system(size:max(10,h*0.18),weight:.semibold)).foregroundStyle(sea).minimumScaleFactor(0.8)
                        }
                    }else{
                        Text(tiny && empty ? "Town":tiny && loading ? "Wait":status).font(.system(size:max(10,min(15,h*0.24)),weight:.medium).width(tiny ? .compressed:.standard)).minimumScaleFactor(0.8)
                    }
                }.lineLimit(1).frame(maxWidth:.infinity)
            }.foregroundStyle(.white).padding(.horizontal,4).frame(width:w,height:h)
            .background(panel).overlay(Color.white.opacity(c.isPressed ? 0.22:c.isHovered ? 0.1:0))
            .clipShape(RoundedRectangle(cornerRadius:h*0.2))
            .overlay(RoundedRectangle(cornerRadius:h*0.2).strokeBorder(c.isPopupOpen ? sea:c.isHovered ? gold:gold.opacity(0.53),lineWidth:c.isPopupOpen ? 2:1))
            .tileValue(s.map{"\($0.reading) hPa, "+(old ? "saved":trend($0.delta))} ?? status)
        }.task{if !c.isPreview{await m.start()}}
        .dmRefresh{if !c.isPreview && m.ready && (!m.choosing || m.book.town != nil) {await m.request()}}
    }
}
