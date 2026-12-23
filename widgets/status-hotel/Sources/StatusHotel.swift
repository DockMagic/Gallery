import DockMagicKit
import SwiftUI

struct StatusHotel: DockWidget {
    let id = "status-hotel"
    let name = "Status Hotel"
    let symbol = "key.fill"
    var handlesGlyphTier: Bool { true }
    var tileWidth: TileWidth { .wide }
    var tileChrome: TileChrome { .fullBleed }
    var previewStates: [PreviewState] { [.empty,.loading,.failed] }
    var popupSizing: PopupSizing {
        let s = CGSize(width:720,height:700)
        return PopupSizing(preferred:s,min:s,max:s)
    }
    func tile(_ c: TileContext) -> some View { HotelTile(c:c) }
    func popup(_ c: PopupContext) -> some View { Rack(c:c) }
}
let ink = Color(red:0.19,green:0.085,blue:0.045)
let ivory = Color(red:1,green:0.94,blue:0.77)
let gold = Color(red:0.96,green:0.73,blue:0.35)
let teal = Color(red:0.035,green:0.28,blue:0.26)
let brass = LinearGradient(colors:[gold,ivory,gold,Color(red:0.74,green:0.41,blue:0.12),gold],startPoint:.topLeading,endPoint:.bottomTrailing)

struct HotelTile: View {
    let c: TileContext
    @ObservedObject var desk = Desk.shared
    var body: some View {
        let w = c.size.width, h = c.size.height
        let vertical = c.tier == .full && c.edge != .bottom
        let loading = c.isPreview ? c.previewState == .loading : !desk.ready && !desk.failed
        let failed = c.isPreview ? c.previewState == .failed : desk.failed
        let id = c.isPreview ? (c.previewState == .empty || loading || failed ? nil : 401) : desk.book.last
        let status = failed ? "Retry" : loading ? "Loading" : "Pick a key"
        let value = id.map(String.init) ?? (failed ? "?" : "–")
        let bw = vertical ? w*0.77 : w*(w < 40 ? 0.69 : 0.61)
        let bh = vertical ? h*0.54 : h*0.76
        let x = vertical ? w/2 : 1+bw/2
        let y = h*0.18+bh/2
        let full = c.tier == .full
        ZStack(alignment:.topLeading) {
            Canvas { g,_ in
                let metal = GraphicsContext.Shading.linearGradient(Gradient(colors:[gold,ivory,gold,.brown,gold]),startPoint:.zero,endPoint:CGPoint(x:0,y:h))
                let start = vertical ? y : x
                let length = (vertical ? h : w)-start-1
                let thick = h*(vertical ? 0.081 : 0.135)
                let teeth = length*(vertical ? 0.27 : 0.285)
                var shaft = Path()
                func point(_ a:CGFloat,_ b:CGFloat) -> CGPoint {
                    vertical ? CGPoint(x:x-b*thick,y:y+a) : CGPoint(x:x+a,y:y+b*thick)
                }
                shaft.move(to:point(0,-0.5))
                shaft.addLine(to:point(length,-0.5))
                for (t,b) in [(0.0,1.9),(0.32,1.9),(0.32,0.85),(0.55,0.85),(0.55,1.6),(1,1.6),(1,0.5)] {
                    shaft.addLine(to:point(length-t*teeth,b))
                }
                shaft.addLine(to:point(0,0.5))
                shaft.closeSubpath()
                g.fill(shaft,with:metal)
                g.stroke(shaft,with:.color(ink),lineWidth:0.85)
                var shine = Path()
                shine.move(to:point(0,-0.21))
                shine.addLine(to:point(length-1,-0.21))
                g.stroke(shine,with:.color(ivory),lineWidth:max(0.6,thick*0.2))
                let ring = Path(ellipseIn:CGRect(x:x-h*0.12,y:h*0.055,width:h*0.24,height:h*0.24))
                g.stroke(ring,with:.color(ink),lineWidth:h*0.08)
                g.stroke(ring,with:metal,lineWidth:h*0.048)
                var hook = Path()
                hook.move(to:CGPoint(x:x,y:h*0.05))
                hook.addCurve(to:CGPoint(x:x+h*0.066,y:h*0.055),
                              control1:CGPoint(x:x,y:h*0.19),control2:CGPoint(x:x+h*0.075,y:h*0.16))
                g.stroke(hook,with:.color(ink),lineWidth:h*0.056)
                g.stroke(hook,with:.color(gold),lineWidth:h*0.034)
                let pin = Path(ellipseIn:CGRect(x:x-h*0.046,y:0.6,width:h*0.092,height:h*0.092))
                g.fill(pin,with:metal)
                g.stroke(pin,with:.color(ink),lineWidth:0.65)
            }
            Capsule().fill(brass)
                .overlay(Capsule().stroke(ink,lineWidth:1))
                .overlay(Capsule().inset(by:bh*0.065).stroke(ink.opacity(0.45),lineWidth:0.65))
                .frame(width:bw,height:bh)
                .overlay {
                    VStack(spacing:-1) {
                        if full {
                            Text(id == nil ? status : failed ? "Unsaved" : "HTTP")
                                .font(.system(size:max(10,bh*0.23),weight:.bold))
                        }
                        Text(value).font(.system(size:id == nil ? min(15,bh*0.55) : min(bw*0.44,bh*(full ? 0.54 : 0.74)),weight:.heavy,design:.serif)).monospacedDigit()
                    }.lineLimit(1).minimumScaleFactor(0.88).foregroundStyle(ink).frame(width:bw-4)
                }.position(x:x,y:y)
        }.frame(width:w,height:h)
        .shadow(color:.black.opacity(0.5),radius:0.8,y:0.5)
        .brightness(c.isHovered ? 0.12 : 0)
        .scaleEffect(c.isPressed ? 0.87 : c.isPopupOpen ? 0.93 : 1)
        .rotationEffect(.degrees(c.isPopupOpen ? -3 : 0))
        .tileValue(id.map { "HTTP \($0)" } ?? status)
        .task { if !c.isPreview { await desk.load() } }
    }
}
