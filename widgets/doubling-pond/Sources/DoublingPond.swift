import DockMagicKit
import SwiftUI

struct DoublingPond: DockWidget {
    let id = "doubling-pond"
    let name = "Doubling Pond"
    let symbol = "leaf.fill"
    var tileWidth:TileWidth { .extraWide }
    var tileChrome:TileChrome { .fullBleed }
    var handlesGlyphTier:Bool { true }
    var previewStates:[PreviewState] { [.empty,.loading,.failed] }
    var previewExamples:[String] { ["Inflation","Slow growth"] }
    var popupSizing: PopupSizing {
        let s = CGSize(width:536,height:552)
        return PopupSizing(preferred:s,min:s,max:s)
    }
    func tile(_ c: TileContext) -> some View { PondTile(c:c) }
    func popup(_ c: PopupContext) -> some View { PondPopup(c:c) }
}

struct Lilies: View, Animatable {
    var step:Int
    var bloom: CGFloat = 1
    var animatableData: CGFloat {
        get { bloom }
        set { bloom = newValue }
    }
    @Environment(\.dmTheme) var t
    var body:some View {
        Canvas { g,s in
            let w = s.width, h = s.height
            let mark = t.hue(.teal,.mark), light = t.hue(.teal,.text)
            let n = 1 << min(5,max(0,step))
            let scale = min(w,h*1.18)
            for i in 0..<3 {
                let r = scale*(0.34+CGFloat(i)*0.075)
                g.stroke(Path(ellipseIn:CGRect(x:w/2-r,y:h*0.55-r*0.63,width:r*2,height:r*1.26)),with:.color(mark.opacity(0.36-Double(i)*0.09)),lineWidth:1)
            }
            let pair = [CGPoint(x:0.15,y:-0.15), CGPoint(x:-0.15,y:0.18)]
            let quartet = [CGPoint(x:-0.23,y:-0.17), CGPoint(x:0.19,y:-0.26),
                           CGPoint(x:-0.18,y:0.25), CGPoint(x:0.24,y:0.16)]
            let radius = scale * (n == 1 ? 0.39 : n == 2 ? 0.27 : n == 4 ? 0.20 : 0.38/sqrt(CGFloat(n)))
            for i in (0..<n).reversed() {
                let a = CGFloat(i)*2.4+0.6
                let d = 0.39*sqrt(CGFloat(i)/CGFloat(n))
                let pos = n == 2 ? pair[i] : n == 4 ? quartet[i] : CGPoint(x:cos(a)*d,y:sin(a)*d*1.32)
                let x = w/2+pos.x*scale, y = h/2+pos.y*scale
                let r = radius
                guard bloom > 0 else { continue }
                var ctx = g
                ctx.translateBy(x:x,y:y)
                ctx.scaleBy(x:bloom,y:0.77*bloom)
                ctx.rotate(by:.radians(a-1.2-(1-bloom)*0.95))
                var leaf = Path()
                leaf.move(to:.zero)
                leaf.addArc(center:.zero,radius:r,startAngle:.degrees(16),endAngle:.degrees(344),clockwise:false)
                leaf.closeSubpath()
                ctx.stroke(leaf,with:.color(t.surface),lineWidth:1.4)
                ctx.fill(leaf,with:.linearGradient(Gradient(colors:[i%3 == 0 ? light : mark,mark.opacity(0.65)]),startPoint:CGPoint(x:-r,y:-r),endPoint:CGPoint(x:r,y:r)))
                if r > 7 {
                    for j in 1...5 {
                        let b = Double(j)*1.04
                        var vein = Path()
                        vein.move(to:.zero)
                        vein.addLine(to:CGPoint(x:cos(b)*r*0.83,y:sin(b)*r*0.83))
                        ctx.stroke(vein,with:.color(t.surface.opacity(0.28)),lineWidth:0.7)
                    }
                }
            }
            if step <= 1 && scale > 19 && bloom > 0 {
                let anchor = n == 2 ? pair[0] : CGPoint.zero
                g.translateBy(x:w/2+anchor.x*scale,y:h/2+anchor.y*scale)
                g.rotate(by:.radians(-0.95*(1-bloom)))
                g.scaleBy(x:bloom,y:bloom)
                g.translateBy(x:-radius*0.42,y:-radius*0.18)
                let r = radius*0.64
                for j in [0,-1,1,-2,2] {
                    var petal = g
                    petal.rotate(by:.degrees(Double(j)*33))
                    let tip = CGPoint(x:0,y:-r*(1-0.12*CGFloat(abs(j))))
                    var blade = Path()
                    blade.move(to:.zero)
                    blade.addQuadCurve(to:tip,control:CGPoint(x:-r*0.41,y:-r*0.45))
                    blade.addQuadCurve(to:.zero,control:CGPoint(x:r*0.41,y:-r*0.45))
                    petal.stroke(blade,with:.color(t.hue(.teal,.dim)),lineWidth:0.6)
                    petal.fill(blade,with:.linearGradient(Gradient(colors:[.white,t.hue(.pink,.text)]),startPoint:tip,endPoint:.zero))
                }
                g.fill(Path(ellipseIn:CGRect(x:-r*0.25,y:-r*0.27,width:r*0.5,height:r*0.37)),with:.color(Color(red:1,green:0.74,blue:0.1)))
            }
        }.accessibilityHidden(true)
    }
}

struct PondTile: View {
    let c:TileContext
    @ObservedObject var store = PondStore.shared
    @Environment(\.dmTheme) var t
    var body:some View {
        let (s,status) = store.display(c.isPreview,c.previewState,c.previewExample)
        let side = c.edge != .bottom
        let full = c.tier == .full
        let h = c.size.height
        let small = c.tier == .glyph
        let message = status == .failed ? "Retry" : status == .loading ? "Loading" : "Set rate"
        let years = Scenario.number(s.period ?? 0)
        let label = Scenario.number(s.rate ?? 0)+"% · "+s.verb.capitalized
        let tiny = side && h < 47
        let stack = side && !tiny
        let layout = stack ? AnyLayout(VStackLayout(spacing:0)) : AnyLayout(HStackLayout(spacing:2))
        Group {
        if tiny {
            VStack(spacing:-2) {
                if s.rate != nil {
                    Text(years).font(.system(size:small ? 11 : 13,weight:.bold).width(.condensed))
                    HStack(spacing:1) {
                        Lilies(step:0).frame(width:10,height:9)
                        Text("yrs").font(.system(size:10,weight:.medium).width(.condensed))
                    }
                } else {
                    Lilies(step:0).frame(width:16,height:9)
                    Text(status == .loading ? "Wait" : status == .failed ? "Retry" : "Rate").font(.system(size:10))
                }
            }.minimumScaleFactor(0.91).lineLimit(1)
        } else {
        layout {
            Lilies(step:0).frame(width:stack ? nil : min(h,c.size.width*(side ? 0.25 : 0.32)),height:stack ? h*0.32 : h-6)
            VStack(spacing:0) {
                if s.rate != nil {
                    Text(years+(" yrs"))
                        .font(.system(size:full ? min(26,h*0.32) : small ? 12 : 15,weight:.bold).monospacedDigit())
                    if !small {
                        Text(!full ? Scenario.number(s.rate ?? 0)+"%" : label)
                            .font(.system(size:full ? min(15,h*0.18) : 11,weight:.semibold).width(side ? .condensed : .standard))
                            .foregroundStyle(t.hue(.teal,.text))
                    }
                } else {
                    Text(small && side ? "Rate" : message).font(.system(size:full ? 13 : 11,weight:.medium))
                }
            }.minimumScaleFactor(0.77).lineLimit(1)
        }
        }
        }.foregroundStyle(t.primaryText)
        .padding(.horizontal,4)
        .frame(width:c.size.width,height:h)
        .background(RoundedRectangle(cornerRadius:min(14,h*0.3)).fill(c.isPressed ? t.hue(.teal,.mark).opacity(0.32) : c.isPopupOpen ? t.hue(.teal,.track) : c.isHovered ? t.raised : t.surface))
        .overlay(RoundedRectangle(cornerRadius:min(14,h*0.3)).strokeBorder(t.hue(.teal,.mark).opacity(c.isPopupOpen ? 1 : c.isHovered ? 0.7 : 0.25),lineWidth:1))
        .tileValue(s.rate == nil ? message : "\(label) in \(years) years")
    }
}
