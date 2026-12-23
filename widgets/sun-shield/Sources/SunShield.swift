import DockMagicKit
import SwiftUI

struct SunShield: DockWidget {
    let id = "sun-shield"
    let name = "Sun Shield"
    let symbol = "sun.max.fill"
    var handlesGlyphTier: Bool { true }
    var tileChrome: TileChrome { .fullBleed }
    var refreshInterval: TimeInterval? { 1800 }
    var previewStates: [PreviewState] { [.empty,.loading,.failed] }
    var previewExamples: [String] { ["Extreme","Night","Drawing","Before application"] }
    var popupSizing: PopupSizing {
        let s=CGSize(width:368,height:516)
        return PopupSizing(preferred:s,min:s,max:s)
    }
    func tile(_ c:TileContext) -> some View { Badge(c:c) }
    func popup(_ c:PopupContext) -> some View { Poster(c:c) }
}
func ink(_ hex:Int) -> Color {
    Color(red:Double(hex>>16)/255,green:Double(hex>>8 & 255)/255,blue:Double(hex & 255)/255)
}
let navy=ink(0x103746), paper=ink(0xfff2d2), sea=ink(0x086968)
let tones=[0x65ce97,0xffd14c,0xff933f,0xf75641,0xad73ef].map(ink)
func level(_ n:Int)->Int { [3,6,8,11].filter{n >= $0}.count }
let words=["Low","Moderate","High","Very high","Extreme"]
struct Rays: Shape {
    let strength:Double
    func path(in rect:CGRect)->Path {
        var path=Path()
        for i in 0..<32 {
            let angle=Double(i)*Double.pi/16
            let r=rect.width*0.49*(i%2==0 ? 1 : 0.85-0.19*strength)
            let p=CGPoint(x:rect.midX+cos(angle)*r,y:rect.midY+sin(angle)*r)
            if i==0 {path.move(to:p)} else {path.addLine(to:p)}
        }
        path.closeSubpath()
        return path
    }
}
struct Sun:View {
    let n:Int?
    let size:CGFloat
    var label:String?
    var context:TileContext?
    var color:Color { n.map{tones[level($0)]} ?? ink(0xffb535) }
    var rays: some View {
        Rays(strength:min(1,Double(n ?? 0)/11)).fill(color)
            .overlay(Rays(strength:min(1,Double(n ?? 0)/11)).stroke(navy,lineWidth:size*0.018))
    }
    var body:some View {
        ZStack {
            if let c=context, (n ?? 0)>0 {
                DMAnimation(c,fps:6){ seconds in rays.rotationEffect(.degrees(seconds*3)) }
            } else { rays }
            Circle().fill(color).overlay(Circle().stroke(navy,lineWidth:size*0.026))
                .overlay(Circle().inset(by:size*0.04).stroke(paper.opacity(0.85),lineWidth:size*0.019))
                .frame(width:size*0.735,height:size*0.735)
            if let n {
                Text(String(n)).font(.system(size:size*(n>=10 ? 0.39:0.49),weight:.black,design:.rounded))
                    .tracking(-size*0.025).minimumScaleFactor(0.6).frame(width:size*0.57)
                    .offset(y:label == nil ? 0 : -size*0.055)
            } else {
                Image(systemName:"mappin.and.ellipse").font(.system(size:size*0.34,weight:.bold))
                    .offset(y:label == nil ? 0 : -size*0.05)
            }
            if let label {
                Text(label.uppercased()).font(.system(size:size*0.17,weight:.black,design:.rounded))
                    .minimumScaleFactor(0.65).lineLimit(1).foregroundStyle(paper)
                    .frame(width:size*0.755,height:size*0.235).padding(.horizontal,size*0.06).background(navy,in:Capsule())
                    .offset(y:size*0.282)
            }
        }.foregroundStyle(navy).frame(width:size,height:size)
    }
}
struct Badge:View {
    let c:TileContext
    @ObservedObject var model=ShieldModel.shared
    var body:some View {
        TimelineView(.periodic(from:.now,by:60)){ tick in
            let s=min(c.size.width,c.size.height)
            let day=model.state.forecast?.day(tick.date)
            let sample:Int? = c.previewState == .empty || c.previewState == .loading ? nil : c.previewExample == "Extreme" ? 12 : c.previewExample == "Night" ? 0 : 9
            let n=c.isPreview ? sample : day.map{Int($0.uv(tick.date.timeIntervalSince1970).rounded())}
            let old=c.isPreview ? c.previewState == .failed : model.failed || tick.date.timeIntervalSince(model.state.fetched ?? tick.date)>3600
            let title=old ? (n == nil ? "Retry" : "Old") : n.map{words[level($0)]} ?? "City"
            Sun(n:n,size:s,label:c.tier == .full ? title:nil,context:c)
                .overlay { if c.isPopupOpen { Circle().stroke(paper,lineWidth:2) } }
                .overlay(alignment:.topTrailing){ if old {Image(systemName:"exclamationmark.circle.fill").foregroundStyle(paper,navy).font(.system(size:s*0.31))} }
                .brightness(c.isHovered ? 0.12:0).scaleEffect(c.isPressed ? 0.82:c.isHovered ? 1:0.96)
                .tileValue(n.map{"UV \($0), \(title)"} ?? "Choose city")
        }.dmRefresh { if !c.isPreview { await model.refresh() } }
    }
}
