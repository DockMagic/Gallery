import DockMagicKit
import SwiftUI

let ink = Color(red:0.065,green:0.13,blue:0.18)
let signal = Color(red:1,green:0.42,blue:0.13)
let paper = Color(red:1,green:0.98,blue:0.92)
let mist = Color(red:0.69,green:0.78,blue:0.81)

struct WindSock: DockWidget {
    let id = "wind-sock"
    let name = "Wind Sock"
    let symbol = "wind"
    var handlesGlyphTier:Bool { true }
    var tileWidth:TileWidth { .wide }
    var tileChrome:TileChrome { .fullBleed }
    var refreshInterval:TimeInterval? { 900 }
    var previewStates:[PreviewState] { [.empty,.failed,.loading] }
    var previewExamples:[String] { ["Calm","Search","Too windy"] }
    var popupSizing:PopupSizing {
        let size = CGSize(width:380,height:462)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    func tile(_ c:TileContext) -> some View { WindSockTile(c:c) }
    func popup(_ c:PopupContext) -> some View { WindSockPopup(c:c) }
}

struct Sleeve:View {
    let wind:Report.Now?
    let seconds:Double
    var body:some View {
        Canvas { ctx,s in
            let speed = wind?.speed ?? 0
            let strength = min(1,speed/26)
            let flutter = min(1,max(0,(wind?.gust ?? 0)-speed)/24)
            let angle = (wind?.to ?? 115) * Double.pi/180
            let dx = sin(angle), dy = -cos(angle)
            // Project the cloth along the airflow, letting gravity pull the tail down.
            let reach = 23+strength*49
            let sag = 48*pow(1-strength,2)*abs(dx)
            let arm = max(0,dy-abs(dx))*25
            let phase = seconds*(2.3+flutter*2)
            func point(_ u:Double,_ v:Double) -> CGPoint {
                let wave = u*(1.4+3.5*flutter)*sin(phase-5*u)
                let y = v*(17-9*u)+wave
                let x = 15+reach*u
                return CGPoint(x:arm+dx*x-dy*y,y:dy*x+dx*y+sag*u*u)
            }
            var bounds = CGRect(x:-10,y:-8,width:20,height:63)
            for i in 0...10 {
                for v in [-1.0,1.0] {
                    let p = point(Double(i)/10,v)
                    bounds = bounds.union(CGRect(x:p.x-2,y:p.y-2,width:4,height:4))
                }
            }
            let scale = min(s.width/max(74,bounds.width),s.height/max(74,bounds.height))
            ctx.translateBy(x:s.width/2-bounds.midX*scale,y:s.height/2-bounds.midY*scale)
            ctx.scaleBy(x:scale,y:scale)
            func line(_ a:CGPoint,_ b:CGPoint,_ w:Double,_ color:Color) {
                var path = Path()
                path.move(to:a); path.addLine(to:b)
                ctx.stroke(path,with:.color(color),style:StrokeStyle(lineWidth:w,lineCap:.round))
            }
            let joint = CGPoint(x:arm,y:0)
            line(.zero,joint,4,paper)
            line(.zero,CGPoint(x:0,y:51),5,paper)
            line(CGPoint(x:-8,y:52),CGPoint(x:8,y:52),5,paper)
            for v in [-0.9,0.9] { line(joint,point(0,v),2.6,paper) }
            ctx.fill(Path(ellipseIn:CGRect(x:arm-5,y:-5,width:10,height:10)),with:.color(signal))
            for i in 0..<5 {
                var band = Path()
                let a = Double(i)/5, b = min(1,a+0.21)
                band.move(to:point(a,-1))
                band.addQuadCurve(to:point(b,-1),control:point((a+b)/2,-1))
                band.addLine(to:point(b,1))
                band.addQuadCurve(to:point(a,1),control:point((a+b)/2,1))
                band.closeSubpath()
                ctx.fill(band,with:.color(i%2 == 0 ? signal : paper))
            }
        }
    }
}

struct WindSockTile:View {
    let c:TileContext
    @ObservedObject var model = Station.shared
    var body:some View {
        let demo = c.isPreview && c.previewState != .empty && c.previewState != .loading
        let data = c.isPreview ? (demo ? Settings.demo(c.previewExample) : Settings()) : model.settings
        let wind = data.report?.current
        let h = c.size.height, w = c.size.width
        let wide = w/h > 1.48
        let tiny = c.tier == .glyph
        let failed = c.isPreview ? c.previewState == .failed : model.failed
        let frame = RoundedRectangle(cornerRadius:min(w,h)*0.21,style:.continuous)
        TimelineView(.periodic(from:.now,by:60)) { time in
            let old = failed || (!c.isPreview && time.date.timeIntervalSince1970 - (wind?.time ?? time.date.timeIntervalSince1970) >= 1800)
            let layout = wide || tiny ? AnyLayout(HStackLayout(spacing:1)) : AnyLayout(VStackLayout(spacing:0))
            layout {
                Group {
                    if let wind, !old && wind.speed >= 1 {
                        DMAnimation(c,fps:10) { t in Sleeve(wind:wind,seconds:t) }
                    } else {
                        Sleeve(wind:wind,seconds:0)
                    }
                }.frame(maxWidth:.infinity,maxHeight:.infinity)
                if let wind {
                    let labelLayout = wide ? AnyLayout(VStackLayout(spacing:-1)) : AnyLayout(HStackLayout(alignment:.firstTextBaseline,spacing:2))
                    labelLayout {
                        Text(data.unit.number(wind.speed)).font(.system(size:h*(wide ? 0.45 : tiny ? 0.43 : 0.32),weight:.bold,design:.rounded))
                        if !tiny {
                            Text(old ? "OLD" : data.unit.rawValue).font(.system(size:h*(wide ? 0.21 : 0.17),weight:.bold)).foregroundStyle(old ? signal : mist)
                        }
                    }.foregroundStyle(old ? signal : paper).lineLimit(1).minimumScaleFactor(0.55)
                    .frame(width:wide ? w*0.4 : tiny ? w*0.42 : w-8)
                } else if !tiny {
                    Text(failed ? "Retry" : (data.city != nil || c.previewState == .loading ? "…" : "City +"))
                        .font(.system(size:h*0.23,weight:.bold)).foregroundStyle(paper).minimumScaleFactor(0.65)
                }
            }
            .padding(4).frame(width:w,height:h)
            .background(frame.fill(c.isPressed ? Color(red:0.03,green:0.07,blue:0.1) : c.isHovered ? Color(red:0.14,green:0.25,blue:0.32) : ink))
            .overlay(frame.strokeBorder(c.isPopupOpen ? signal : paper.opacity(c.isHovered ? 0.8 : 0.22),lineWidth:c.isPopupOpen ? 2 : 1))
            .scaleEffect(c.isPressed ? 0.93 : 1)
            .tileValue(wind.map{"\(old ? "Old reading" : "Wind") \(data.unit.number($0.speed)) \(data.unit.rawValue) from \($0.from)"} ?? "Choose city")
        }.dmRefresh { if !c.isPreview { await model.refresh() } }
    }
}
