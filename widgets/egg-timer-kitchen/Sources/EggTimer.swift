import DockMagicKit
import SwiftUI

struct EggTimer: DockWidget {
    let id = "egg-timer"
    let name = "Egg Timer"
    let symbol = "timer"
    var handlesGlyphTier: Bool { true }
    var tileChrome: TileChrome { .fullBleed }
    var previewExamples: [String] { ["Cooking","Ready","Named","Paused"] }
    var popupSizing: PopupSizing {
        let s = CGSize(width:380,height:552)
        return PopupSizing(preferred:s,min:s,max:s)
    }
    func tile(_ c: TileContext) -> some View { EggTimerTile(c:c) }
    func popup(_ c: PopupContext) -> some View { EggTimerPopup(c:c) }
}

let ink = Color(red:0.045,green:0.21,blue:0.20)
let mint = Color(red:0.45,green:0.86,blue:0.73)
let coral = Color(red:0.91,green:0.28,blue:0.15)
let paper = Color(red:1,green:0.975,blue:0.91)

struct Shell: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        p.move(to:CGPoint(x:50,y:1))
        p.addCurve(to:CGPoint(x:99,y:72),control1:CGPoint(x:78,y:1),control2:CGPoint(x:99,y:47))
        p.addCurve(to:CGPoint(x:50,y:119),control1:CGPoint(x:99,y:102),control2:CGPoint(x:83,y:119))
        p.addCurve(to:CGPoint(x:1,y:72),control1:CGPoint(x:17,y:119),control2:CGPoint(x:1,y:102))
        p.addCurve(to:CGPoint(x:50,y:1),control1:CGPoint(x:1,y:47),control2:CGPoint(x:22,y:1))
        return p.applying(.init(scaleX:r.width/100,y:r.height/120))
    }
}

struct Enamel: View {
    let k: Kitchen
    let left: Int
    var large = false
    var body: some View {
        GeometryReader { g in
            let u = g.size.width/100
            ZStack {
                Shell().fill(RadialGradient(colors:[Color(red:0.89,green:1,blue:0.95),mint,Color(red:0.18,green:0.65,blue:0.56),ink],center:UnitPoint(x:0.35,y:0.29),startRadius:0,endRadius:95*u))
                Canvas { ctx,size in
                    ctx.scaleBy(x:u,y:u)
                    let offset = Double(k.selected.seconds-left) * 2 * .pi / 600
                    for i in 0..<60 {
                        let a = Double(i) * .pi/30 + offset
                        if cos(a) <= 0 { continue }
                        let major = i%5 == 0
                        if !large && !major { continue }
                        let x = 50+48*sin(a)
                        let y = 49+5*cos(a)
                        var line = Path()
                        line.move(to:.init(x:x,y:y))
                        line.addLine(to:.init(x:x-3*sin(a),y:y-(major ? 10 : 5)))
                        ctx.stroke(line,with:.color(ink.opacity(0.8)),lineWidth:large ? (major ? 1.6:0.8):3)
                        if large && major && cos(a) > 0.55 {
                            ctx.draw(Text(String(i)).font(.system(size:7,weight:.heavy,design:.rounded)).foregroundColor(ink),at:.init(x:50+41*sin(a),y:y-16))
                        }
                    }
                    var seam = Path()
                    seam.move(to:.init(x:0,y:51))
                    seam.addQuadCurve(to:.init(x:100,y:51),control:.init(x:50,y:63))
                    seam.addLine(to:.init(x:100,y:59))
                    seam.addQuadCurve(to:.init(x:0,y:59),control:.init(x:50,y:71))
                    seam.closeSubpath()
                    ctx.fill(seam,with:.linearGradient(Gradient(colors:[.gray,.white,.gray,.white,ink,.white,.gray]),startPoint:.init(x:0,y:0),endPoint:.init(x:100,y:0)))
                    ctx.stroke(seam,with:.color(ink.opacity(0.65)),lineWidth:1)
                    var arrow = Path()
                    arrow.addLines([.init(x:50,y:55),.init(x:44,y:65),.init(x:56,y:65)])
                    ctx.fill(arrow,with:.color(coral))
                    var shine = Path()
                    shine.move(to:.init(x:24,y:25))
                    shine.addQuadCurve(to:.init(x:41,y:10),control:.init(x:33,y:11))
                    ctx.stroke(shine,with:.color(.white.opacity(0.74)),style:StrokeStyle(lineWidth:5,lineCap:.round))
                }
                Text(k.done ? "Ready" : Recipe.time(left))
                    .font(.system(size:u*34,weight:.black,design:.rounded)).monospacedDigit()
                    .foregroundStyle(ink).minimumScaleFactor(0.5).lineLimit(1)
                    .frame(width:89*u,height:38*u).position(x:50*u,y:82*u)
                if large {
                    Capsule().fill(ink.opacity(0.6)).frame(width:18*u,height:2*u).position(x:50*u,y:105*u)
                }
            }.clipShape(Shell()).overlay(Shell().stroke(.white.opacity(0.65),lineWidth:u*1.6))
        }
    }
}

struct EggTimerTile: View {
    let c: TileContext
    @ObservedObject var clock = EggClock.shared
    var k: Kitchen { c.isPreview ? Kitchen.preview(c.previewExample) : clock.state }
    var body: some View {
        let w = min(c.size.width,c.size.height/1.2)
        let b = max(12,w*0.34)
        let inset = min(4, max(2, (w * 0.05).rounded()))
        ZStack(alignment:.topTrailing) {
            Group {
                if clock.ringing && !c.isPreview {
                    DMAnimation(c,fps:20) { t in Enamel(k:k,left:0).rotationEffect(.degrees(6*sin(t*18))) }
                } else if k.running && !c.isPreview && c.dockVisible {
                    TimelineView(.periodic(from:.now,by:1)) { tick in Enamel(k:k,left:k.remaining(tick.date)) }
                } else { Enamel(k:k,left:k.remaining(.now)) }
            }.frame(width:w,height:w*1.2)
             .brightness(c.isHovered ? 0.08:0)
             .shadow(color:c.isPopupOpen ? mint:.black.opacity(0.3),radius:c.isPopupOpen ? 4:1)
             .overlay(Shell().stroke(c.isPopupOpen ? .white:.clear,lineWidth:2))
             .frame(width:c.size.width,height:c.size.height)
            if c.tier != .glyph {
                Image(systemName:k.done ? "checkmark":k.running ? "pause.fill":"play.fill")
                    .font(.system(size:b*0.46,weight:.black)).foregroundStyle(.white)
                    .frame(width:b,height:b).background(coral.gradient,in:Circle())
                    .overlay(Circle().strokeBorder(.white,lineWidth:1.2))
                    .frame(width:max(20,b),height:max(20,b),alignment:.topTrailing)
                    .tileAction("start",label:k.done ? "Dismiss":k.running ? "Pause":k.paused != nil ? "Resume":"Start "+k.last.name)
                    .padding([.top, .trailing], inset)
            }
        }.scaleEffect(c.isPressed ? 0.89:1)
        .frame(width:c.size.width,height:c.size.height)
        .tileValue(k.done ? "Ready":Recipe.time(k.remaining(.now)))
        .task { if !c.isPreview { await clock.load() } }
    }
}
