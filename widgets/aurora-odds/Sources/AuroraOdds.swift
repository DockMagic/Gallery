import DockMagicKit
import SwiftUI

struct AuroraOdds: DockWidget {
    let id = "aurora-odds"
    let name = "Aurora Odds"
    let symbol = "sparkles"
    var tileWidth: TileWidth { .wide }
    var tileChrome: TileChrome { .fullBleed }
    var handlesGlyphTier: Bool { true }
    var refreshInterval: TimeInterval? { 900 }
    var previewStates: [PreviewState] { [.loading,.failed] }
    var popupSizing: PopupSizing {
        let size = CGSize(width:400,height:500)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    func tile(_ c: TileContext) -> some View { AuroraTile(c:c) }
    func popup(_ c: PopupContext) -> some View { AuroraPanel(c:c) }
}

let ice = Color(red:0.47,green:1,blue:0.83)
let lilac = Color(red:0.76,green:0.66,blue:1)
let midnight = Color(red:0.025,green:0.04,blue:0.105)

struct Horizon: View {
    let kp: Double
    let time: Double
    var body: some View {
        Canvas { ctx,size in
            let w = size.width, h = size.height
            let rect = CGRect(origin:.zero,size:size)
            ctx.fill(Path(rect),with:.linearGradient(Gradient(colors:[midnight,Color(red:0.09,green:0.12,blue:0.32),Color(red:0.45,green:0.31,blue:0.61)]),startPoint:.zero,endPoint:CGPoint(x:0,y:h)))
            for i in 1...Int(w*0.5) {
                let d = i%7 == 0 ? 1.5 : 0.8
                let x = (Double(i)*37.41).truncatingRemainder(dividingBy:w)
                let y = (Double(i*i)*13.17).truncatingRemainder(dividingBy:h*0.74)
                ctx.fill(Path(ellipseIn:CGRect(x:x,y:y,width:d,height:d)),with:.color(.white.opacity(0.7)))
            }
            let phase = time*0.24
            let step = w / ceil(min(230,w))
            for i in 0..<Int(ceil(min(230,w))) {
                let x = Double(i)*step
                let u = x/w
                let wave = sin(8*u+0.44*sin(phase))
                let fold = sin(17*u+0.7*cos(phase))
                let base = h*(0.49+0.17*wave+0.064*fold)
                let ray = 0.83+0.10*sin(u*94+phase)+0.07*cos(u*151-phase)
                let alpha = (0.34+0.073*kp)*ray*(0.95+0.05*sin(phase+u*11))
                let ribbon = Gradient(stops:[
                    .init(color:.clear,location:0),
                    .init(color:lilac.opacity(alpha*0.58),location:0.37),
                    .init(color:.cyan.opacity(alpha*0.65),location:0.62),
                    .init(color:ice.opacity(alpha),location:0.85),
                    .init(color:.clear,location:1)])
                ctx.fill(Path(CGRect(x:x,y:0,width:step+0.01,height:h)),with:.linearGradient(ribbon,startPoint:CGPoint(x:x,y:base-h*0.69*ray),endPoint:CGPoint(x:x,y:base+h*0.12)))
            }
            for layer in 0...1 {
                let count = Int(w/h*14)+1
                var forest = Path()
                for i in 0...count {
                    let u = Double(i)/Double(count)
                    let x = w*u
                    let y = h*(0.83+0.08*Double(layer)+0.045*sin(u*9+Double(layer)*4))
                    let height = h*(0.06+0.14*abs(sin(Double(i)*12.197+Double(layer)*5.1))+0.21*pow(u,4))
                    forest.addRect(CGRect(x:x-h*0.052,y:y-0.5,width:h*0.104,height:h-y))
                    for j in 0...2 {
                        let r = height*(0.14+0.06*Double(j))
                        let top = y-height+height*0.24*Double(j)
                        forest.move(to:CGPoint(x:x,y:top))
                        forest.addLine(to:CGPoint(x:x+r,y:top+height*0.6))
                        forest.addLine(to:CGPoint(x:x-r,y:top+height*0.6))
                        forest.closeSubpath()
                    }
                }
                ctx.fill(forest,with:.color(layer == 0 ? Color(red:0.09,green:0.11,blue:0.24) : midnight))
            }
        }
        .overlay(LinearGradient(colors:[midnight.opacity(0.78),midnight.opacity(0.24),.clear],startPoint:.leading,endPoint:.trailing))
        .clipped()
    }
}

struct AuroraTile: View {
    let c: TileContext
    @ObservedObject var model = SkyModel.shared
    var body: some View {
        let w = c.size.width, h = c.size.height
        let shape = RoundedRectangle(cornerRadius:h*0.21,style:.continuous)
        let p = c.isPreview ? (c.previewState == .failed || c.previewState == .loading ? nil : Reading(date:Date(),kp:5.3)) : model.state.current
        let tiny = c.tier == .glyph
        let wide = w/h > 1.45
        TimelineView(.periodic(from:.now,by:60)) { clock in
            let stale = !c.isPreview && (p.map{!$0.fresh(Date())} ?? false || !model.error.isEmpty)
            ZStack(alignment:.leading) {
                DMAnimation(c,fps:6) { t in Horizon(kp:p?.kp ?? 0,time:t) }
                VStack(alignment:.leading,spacing:0) {
                    if !tiny {
                        Text(stale ? "OLD" : "Kp").font(.system(size:max(10,h*0.21),weight:.bold)).foregroundStyle(ice)
                    }
                    Text(p?.value ?? "–")
                        .font(.system(size:h*(tiny ? 0.47 : 0.43),weight:.bold,design:.rounded))
                        .foregroundStyle(stale ? Color.orange : .white)
                        .minimumScaleFactor(0.72).lineLimit(1)
                }
                .shadow(radius:2).padding(.leading,max(5,w*0.105)).padding(.trailing,4)
                .offset(y:wide ? -h*0.04 : 0)
            }
            .frame(width:w,height:h)
            .brightness(c.isPressed ? -0.16 : c.isHovered ? 0.09 : 0)
            .clipShape(shape)
            .overlay(shape.strokeBorder(c.isPopupOpen ? ice : .white.opacity(c.isHovered ? 0.8 : 0.22),lineWidth:c.isPopupOpen ? 2 : 1))
            .tileValue("Kp "+(p?.value ?? "unavailable")+(stale ? ", old reading" : ""))
        }
        .dmRefresh { if !c.isPreview { await model.load() } }
    }
}
