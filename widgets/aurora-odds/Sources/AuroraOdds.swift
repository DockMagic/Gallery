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

struct CurtainLight {
    let strength: Double
    let opacity: Double
    init(kp: Double) {
        strength = min(1,max(0,(kp-1)/4))
        opacity = min(1,0.065 + 0.12*kp + 0.22*strength)
    }
}

struct Horizon: View {
    let kp: Double
    let time: Double
    var body: some View {
        Canvas { ctx,size in
            let w = size.width, h = size.height
            guard w > 0, h > 0 else { return }
            let sky = Gradient(colors:[midnight,Color(red:0.04,green:0.06,blue:0.17),Color(red:0.18,green:0.21,blue:0.41)])
            ctx.fill(Path(CGRect(origin:.zero,size:size)),with:.linearGradient(sky,startPoint:.zero,endPoint:CGPoint(x:0,y:h)))
            for i in 0..<Int(w*0.52) {
                let d = i%7 == 0 ? 1.35 : 0.75
                let x = (Double(i)*37.41).truncatingRemainder(dividingBy:w)
                let y = (Double(i*i)*13.17).truncatingRemainder(dividingBy:h*0.84)
                ctx.fill(Path(ellipseIn:CGRect(x:x,y:y,width:d,height:d)),with:.color(.white.opacity(0.7)))
            }
            curtains(&ctx,w,h)
            forest(&ctx,w,h)
        }.clipped()
    }

    private func curtains(_ ctx: inout GraphicsContext, _ w: Double, _ h: Double) {
        let light = CurtainLight(kp:kp)
        let activity = light.strength
        let phase = time*0.21
        let green = Color(red:0.02,green:1,blue:0.43)
        let pink = Color(red:1,green:0.24,blue:0.74)
        let glow = Gradient(stops:[
            .init(color:.clear,location:0),
            .init(color:pink.opacity(0.72*activity),location:0.23),
            .init(color:Color.purple.opacity(0.8*activity),location:0.37),
            .init(color:green.opacity(0.52),location:0.57),
            .init(color:green,location:0.85),
            .init(color:ice,location:0.96),
            .init(color:green.opacity(0.05),location:1)])
        let spans: [(Double,Double,Double)] = [(-0.09,0.38,0.52),(0.33,0.74,0.65),(0.715,1.09,0.51)]
        for (index,span) in spans.enumerated() {
            let (left,right,depth) = span
            let drift = 0.34*sin(phase+Double(index))
            let samples = Int(ceil(min(200,w*(right-left)*1.45)))
            let step = w*(right-left)/Double(samples)
            var hem = Path()
            for i in 0...samples {
                let t = Double(i)/Double(samples)
                let x = left*w + Double(i)*step
                let taper = min(1, min(t,1-t)*5)
                let fold = 0.078*sin(7*t+drift) + 0.043*sin(14*t+2*drift)
                let base = h*(0.78 + activity*(depth-0.78) + (0.22+0.78*activity)*fold)
                let ray = 0.78 + 0.14*sin(39*t+phase) + 0.08*sin(115*t-phase)
                let height = h*(0.14+activity*(depth+0.04))*(0.59+0.41*ray)*(0.65+0.35*taper)
                let top = base-height
                var column = ctx
                column.opacity = light.opacity*taper*pow(ray,1.4)
                let rect = CGRect(x:x,y:top,width:step+0.08,height:height)
                column.fill(Path(rect),with:.linearGradient(glow,startPoint:CGPoint(x:x,y:top),endPoint:CGPoint(x:x,y:base)))
                let point = CGPoint(x:x,y:base-height*0.04)
                if i == 0 { hem.move(to:point) } else { hem.addLine(to:point) }
            }
            let rim = Gradient(colors:[.clear,ice,green,ice,.clear])
            var edge = ctx
            edge.opacity = activity*light.opacity
            edge.stroke(hem,with:.linearGradient(rim,startPoint:CGPoint(x:w*left,y:0),endPoint:CGPoint(x:w*right,y:0)),lineWidth:max(0.65,h*0.012))
        }
    }

    private func forest(_ ctx: inout GraphicsContext, _ w: Double, _ h: Double) {
        let ink = Color(red:0.009,green:0.016,blue:0.052)
        var ground = Path()
        ground.move(to:CGPoint(x:0,y:h*0.85))
        ground.addQuadCurve(to:CGPoint(x:w,y:h*0.81),control:CGPoint(x:w*0.53,y:h*1.05))
        ground.addLine(to:CGPoint(x:w,y:h))
        ground.addLine(to:CGPoint(x:0,y:h))
        ground.closeSubpath()
        ctx.fill(ground,with:.color(ink))
        let trees: [(Double,Double)] = [(0.02,0.44),(0.10,0.28),(0.17,0.21),(0.25,0.14),
                                       (0.61,0.16),(0.68,0.27),(0.76,0.21),(0.84,0.61),(0.94,0.36),(1,0.58)]
        for (u,scale) in trees {
            let x = w*u, height = h*scale
            let y = h-height
            var pine = Path()
            pine.move(to:CGPoint(x:x,y:y))
            for side in [1.0,-1.0] {
                let tiers = [(0.14,0.34),(0.055,0.31),(0.21,0.58),(0.085,0.54),(0.26,0.83),(0.035,0.79),(0.035,1.0)]
                for (r,v) in side > 0 ? tiers : Array(tiers.reversed()) {
                    pine.addLine(to:CGPoint(x:x+side*r*height,y:y+v*height))
                }
            }
            pine.closeSubpath()
            ctx.fill(pine,with:.color(ink))
        }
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
                .shadow(color:midnight,radius:1.4)
                .shadow(color:midnight,radius:h*0.055)
                .padding(.leading,max(5,w*0.105)).padding(.trailing,4)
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
