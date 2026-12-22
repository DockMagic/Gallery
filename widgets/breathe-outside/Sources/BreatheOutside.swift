import DockMagicKit
import SwiftUI

struct BreatheOutside: DockWidget {
    let id = "breathe-outside"
    let name = "Breathe Outside"
    let symbol = "wind"
    var handlesGlyphTier:Bool {true}
    var refreshInterval:TimeInterval? {1800}
    var tileChrome:TileChrome {.fullBleed}
    var previewStates:[PreviewState] {[.empty,.loading,.failed]}
    var previewExamples:[String] {["Haze"]}
    var popupSizing:PopupSizing {
        let s = CGSize(width:410,height:526)
        return PopupSizing(preferred:s,min:s)
    }
    func tile(_ c:TileContext)->some View {AirTile(c:c)}
    func popup(_ c:PopupContext)->some View {Lab(c:c)}
}
let ink = Color(red:0.07,green:0.16,blue:0.17)
let paper = Color(red:1,green:0.93,blue:0.76)
let mint = Color(red:0.48,green:0.95,blue:0.8)
func hue(_ q:Int)->Color { [mint,.yellow,.orange,Color(red:1,green:0.42,blue:0.36),.purple,.pink][band(q)] }
func hand(_ size:Double)->Font {.custom("ChalkboardSE-Regular",size:size)}

struct Glass:View {
    let amount:Double
    let color:Color
    var body:some View {
        GeometryReader { g in
            let w = g.size.width, h = g.size.height
            ZStack(alignment:.top) {
                RoundedRectangle(cornerRadius:w*0.18)
                    .fill(LinearGradient(colors:[ink,color.opacity(0.18+amount*0.76),ink.opacity(0.7)],startPoint:.top,endPoint:.bottom))
                    .background(ink,in:RoundedRectangle(cornerRadius:w*0.18))
                    .overlay {
                        RoundedRectangle(cornerRadius:w*0.18)
                            .fill(LinearGradient(colors:[.white.opacity(0.36),.clear,.clear,.black.opacity(0.19),.white.opacity(0.3)],startPoint:.leading,endPoint:.trailing))
                            .strokeBorder(Color.white.opacity(0.68),lineWidth:max(0.8,w*0.022))
                    }
                    .overlay(alignment:.topLeading) {
                        Capsule().fill(.white.opacity(0.8)).frame(width:w*0.045,height:h*0.19).offset(x:w*0.105,y:h*0.12)
                    }
                    .overlay(alignment:.bottom) {
                        Capsule().fill(color.opacity(0.7)).frame(width:w*0.67,height:h*0.025).padding(.bottom,h*0.045)
                    }
                    .padding(.top,h*0.115)
                RoundedRectangle(cornerRadius:h*0.045)
                    .fill(LinearGradient(colors:[.brown,paper,.orange.opacity(0.85),.brown,paper],startPoint:.leading,endPoint:.trailing))
                    .overlay {HStack(spacing:0){ForEach(0..<12){_ in Rectangle().fill(.black.opacity(0.27)).frame(width:1).frame(maxWidth:.infinity)}}.padding(2)}
                    .frame(width:w*0.83,height:h*0.15)
            }
        }
    }
}
struct Dust:View {
    let amount:Double
    let seconds:Double
    var body:some View {
        Canvas { ctx,size in
            for i in 0..<Int(96*amount) {
                let k = Double(i)
                let p = (seconds/(12+Double(i%13))+k*0.618).truncatingRemainder(dividingBy:1)
                let x = 0.15+0.7*((k*0.373).truncatingRemainder(dividingBy:1))+0.05*sin(k+seconds*0.55)
                let y = 0.17+0.75*min(1,p*1.27)
                let d = max(1,size.width*(0.023+0.009*Double(i%3)))
                ctx.opacity = min(0.88,min(p,1-p)*12)
                ctx.fill(Path(ellipseIn:CGRect(x:x*size.width,y:y*size.height,width:d,height:d)),with:.color(i%3 == 0 ? .black:paper))
            }
        }
    }
}
struct AirTile:View {
    let c:TileContext
    @ObservedObject var m = AirModel.shared
    var body:some View {
        TimelineView(.periodic(from:.now,by:60)) { tick in
            face(tick.date)
        }.dmRefresh {if !c.isPreview {await m.tick()}}
    }
    func face(_ date:Date) -> some View {
        let r = c.isPreview ? Record.demo(c.previewState,c.previewExample == "Haze"):m.data
        let q = r.report?.current.us_aqi
        let failed = c.isPreview ? c.previewState == .failed:m.failed || (r.report.map{date.timeIntervalSince1970 - Double($0.current.time) >= 5400} ?? false)
        let a = min(1,Double(q ?? 0)/210)
        let h = min(c.size.height*0.96,c.size.width*1.18)
        let w = h*0.81
        let full = c.tier == .full
        let tiny = c.tier == .glyph
        let col = q.map(hue) ?? paper
        return ZStack {
            Glass(amount:a,color:col)
            if a > 0 && !tiny { DMAnimation(c,fps:6){ t in Dust(amount:a,seconds:t) } }
            VStack(spacing:full ? -h*0.025 : 0) {
                Text(q.map{String($0)} ?? (failed ? "!" : r.city == nil ? "+" : "…"))
                    .font(.system(size:h*(full ? 0.305:0.42),weight:.heavy,design:.rounded))
                if full {
                    Text(failed ? (q == nil ? "Retry":"Old"):q.map{["Good","Fair","Caution","Poor","Bad","Danger"][band($0)]} ?? (r.city == nil ? "City":"Wait")).font(hand(h*0.18))
                }
            }.fixedSize(horizontal:false,vertical:true).lineLimit(1).minimumScaleFactor(0.6).foregroundStyle(ink)
                .frame(width:w*0.86,height:h*(full ? 0.59:0.51))
                .background(paper,in:RoundedRectangle(cornerRadius:w*0.06))
                .overlay(RoundedRectangle(cornerRadius:w*0.06).strokeBorder(col,lineWidth:1)).rotationEffect(.degrees(-3)).offset(y:h*(full ? 0.085:0.065))
        }.frame(width:w,height:h)
        .overlay(alignment:.topTrailing) { if failed && !full && q != nil {Circle().fill(.orange).frame(width:w*0.26,height:w*0.26)} }
        .brightness(c.isPressed ? -0.19:c.isHovered ? 0.12:0)
        .shadow(color:c.isPopupOpen ? mint:.clear,radius:4)
        .scaleEffect(c.isPressed ? 0.9:c.isHovered ? 1.035:1)
        .tileValue(q.map{"US AQI \($0), \(grades[band($0)])"} ?? "Open air quality")

    }
}
