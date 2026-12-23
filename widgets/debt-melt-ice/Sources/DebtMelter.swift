import DockMagicKit
import SwiftUI

let frost = Color(red:0.56,green:0.94,blue:1)
let ocean = Color(red:0.04,green:0.12,blue:0.23)
let glass = LinearGradient(colors:[Color(red:0.12,green:0.36,blue:0.5),ocean,Color(red:0.09,green:0.19,blue:0.34)],startPoint:.topLeading,endPoint:.bottomTrailing)

struct DebtMelter: DockWidget {
    let id = "debt-melter"
    let name = "Debt Melter"
    let symbol = "cube.fill"
    var handlesGlyphTier: Bool { true }
    var tileChrome: TileChrome { .fullBleed }
    var tileWidth: TileWidth { .wide }
    var popupSizing: PopupSizing {
        let size = CGSize(width:484,height:590)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    var previewStates: [PreviewState] { [.empty,.loading,.failed] }
    var previewExamples: [String] { ["Payment","Paid off"] }
    func tile(_ c: TileContext) -> some View { Face(c:c) }
    func popup(_ c: PopupContext) -> some View { Panel(c:c) }
}
func demo(_ state:PreviewState?, _ example:String?) -> Ledger {
    if state == .empty { return Ledger() }
    var b = Ledger.sample
    if example == "Paid off" { for i in b.debts.indices { b.debts[i].left = 0 } }
    if example == "Payment" { b.selected = b.debts[0].id; b.amount = "240" }
    return b
}

struct Ice: View {
    let fill: Double
    let time: Double
    var event: Melt? = nil
    var tile = false
    @Environment(\.accessibilityReduceMotion) var reduced
    var body: some View {
        Canvas { g,size in
            let scale = min(size.width,size.height)/100
            g.translateBy(x:(size.width-scale*100)/2,y:(size.height-scale*100)/2)
            if tile && size.height < 18 {
                let stretch = min(1.65,size.width/size.height)
                g.translateBy(x:scale*50*(1-stretch),y:0)
                g.scaleBy(x:stretch,y:1)
            }
            g.scaleBy(x:scale,y:scale)
            func oval(_ x:Double,_ y:Double,_ w:Double,_ h:Double,_ color:Color) {
                g.fill(Path(ellipseIn:CGRect(x:x-w/2,y:y-h/2,width:w,height:h)),with:.color(color))
            }
            let t = (time/4.6+0.74).truncatingRemainder(dividingBy:1)
            let progress = reduced ? 1 : event?.progress(at:.now) ?? 1
            let before = (tile ? event?.tileStart : event?.rowStart) ?? self.fill
            let frame = MeltFrame(from:before,to:self.fill,progress:progress)
            let fill = frame.fill
            let pool = frame.pool
            let depth = 12+13*(1-fill)
            oval(50,85,pool,depth,.cyan.opacity(0.65))
            oval(50,83,pool-4,depth*0.78,frost.opacity(0.78))
            oval(50,82,pool-13,depth*0.52,.blue.opacity(0.5))
            oval(36,86,19,2,.white.opacity(0.9))
            oval(68,81,11,2,.white)
            oval(81,96,9,3,frost)
            func drop(_ x:Double,_ y:Double,_ r:Double) {
                oval(x,y,r*1.7,r*2.4,frost)
                oval(x-r*0.25,y-r*0.4,r*0.6,r,.white)
            }
            if progress < 1 {
                for i in 0..<8 {
                    let u = (progress-Double(i%4)*0.07)/0.72
                    if u > 0 && u < 1 {
                        let dx = Double(15+i*3)*(i%2 == 0 ? -1 : 1)
                        drop(50+dx*u,61-18*sin(.pi*u)+22*u*u,3.8-1.5*u)
                    }
                }
            } else if fill > 0 && t < 0.8 {
                drop(50,62+21*pow(t/0.8,4),4.4)
            }
            let ripple = progress < 1 ? (progress-0.59)/0.41 : (t-0.8)/0.2
            if ripple > 0 && (fill > 0 || progress < 1) {
                g.stroke(Path(ellipseIn:CGRect(x:50-ripple*26,y:83-ripple*6,width:52*ripple,height:12*ripple)),with:.color(.white.opacity(1-ripple)),lineWidth:2)
            }
            if fill <= 0 { return }
            let k = (tile ? frame.tileScale : frame.scale) * 0.93
            g.translateBy(x:50,y:65)
            g.scaleBy(x:k,y:k)
            g.translateBy(x:-50,y:-65)
            func facet(_ coords:[Double],_ a:Color,_ b:Color) {
                var p = Path()
                let points = stride(from:0,to:coords.count,by:2).map { CGPoint(x:coords[$0],y:coords[$0+1]) }
                let rounding = 0.045+0.38*(1-fill)
                for i in points.indices {
                    let v = points[i]
                    func towards(_ q:CGPoint) -> CGPoint {
                        CGPoint(x:v.x+(q.x-v.x)*rounding,y:v.y+(q.y-v.y)*rounding)
                    }
                    let entry = towards(points[(i+points.count-1)%points.count])
                    if i == 0 { p.move(to:entry) } else { p.addLine(to:entry) }
                    p.addQuadCurve(to:towards(points[(i+1)%points.count]),control:v)
                }
                p.closeSubpath()
                g.fill(p,with:.linearGradient(Gradient(colors:[a,b]),startPoint:CGPoint(x:30,y:8),endPoint:CGPoint(x:58,y:60)))
                g.stroke(p,with:.color(.white.opacity(0.85)),style:StrokeStyle(lineWidth:1.8,lineJoin:.round))
            }
            facet([6,14,43,1,94,12,52,25],.white,frost)
            facet([6,14,52,25,51,65,8,52],frost,Color(red:0.16,green:0.57,blue:0.98))
            facet([52,25,94,12,92,51,51,65],.cyan,.blue)
            facet([22,21,37,26,22,38],.white,.clear)
            oval(41,42,5,5,.white.opacity(0.8))
            oval(36,36,3,3,.white)
            oval(85,31,4,18,frost)
            drop(20,52,1+5*(1-fill))
            drop(73,55,1+4*(1-fill))
        }.accessibilityHidden(true)
    }
}

// Side tiles need the full width for the balance, even at their largest size.
func usesHorizontalIce(size: CGSize, side: Bool) -> Bool {
    !side && size.width >= 56
}

struct Face: View {
    let c:TileContext
    @ObservedObject var store = Store.shared
    var body: some View {
        let b = c.isPreview ? demo(c.previewState,c.previewExample) : store.book
        let failed = c.isPreview ? c.previewState == .failed : store.failed
        let loading = c.isPreview ? c.previewState == .loading : !store.ready
        let status = failed ? "Retry" : loading ? "Loading" : b.debts.isEmpty ? "Add debt" : ""
        let w = c.size.width, h = c.size.height
        let tiny = c.tier == .glyph || h < 30
        let side = c.edge != .bottom
        let art = usesHorizontalIce(size:c.size, side:side)
        let shape = RoundedRectangle(cornerRadius:min(14,h*0.23))
        let value = shortMoney(b.total)
        let percent = "\(b.melted)%"
        let event = c.isPreview || !status.isEmpty ? nil : store.melt
        let cube = DMAnimation(c,fps:event == nil ? 10 : 24) { time in
            Ice(fill:status.isEmpty ? b.fraction : 1,time:time,event:event,tile:true)
        }
        let big = tiny ? 11 : min(31,max(13,h*0.34))
        let font = Font.system(size:big,weight:.bold,design:.rounded)
        Group {
            if !status.isEmpty {
                if tiny {
                    cube.frame(width:h-9,height:h-9)
                } else if art && w >= 96 {
                    HStack(spacing:3) {
                        cube.frame(width:min(w*0.34,h-8))
                        VStack(spacing:2) {
                            Text(status).font(.system(size:min(w*0.125,23),weight:.bold,design:.rounded))
                            Text("Debt Melter").font(.system(size:min(w*0.103,14),weight:.medium)).foregroundStyle(frost)
                        }
                    }
                } else if h >= 44 {
                    VStack(spacing:1) {
                        cube.frame(height:h*0.52)
                        Text(status).font(.system(size:max(10,w*0.17),weight:.bold,design:.rounded))
                    }
                } else {
                    HStack(spacing:1) {
                        cube.frame(width:min(h-8,w*0.31))
                        Text(failed ? "Try" : loading ? "Wait" : "Add").font(.system(size:11,weight:.bold,design:.rounded)).minimumScaleFactor(0.9)
                    }
                }
            } else if tiny && side {
                VStack(spacing:0) {
                    cube.frame(height:max(8,h-16))
                    Text(percent).font(.system(size:b.melted == 100 ? 10 : 11,weight:.bold,design:.rounded)).minimumScaleFactor(0.9)
                }
            } else if art {
                HStack(spacing:1) {
                    cube.frame(width:tiny ? 15 : min(w*0.39,h-7))
                    VStack(spacing:0) {
                        Text(value).font(font).minimumScaleFactor(0.75)
                        if !tiny {
                            Text(percent + (w >= 138 ? " melted" : ""))
                                .font(.system(size:min(16,max(10,h*0.19)),weight:.semibold)).foregroundStyle(frost)
                        }
                    }
                }
            } else {
                VStack(spacing:0) {
                    Text(value).font(.system(size:min(w*0.26,h*0.41),weight:.bold,design:.rounded)).minimumScaleFactor(0.78)
                    HStack(spacing:2) {
                        cube.frame(width:min(w*0.44,h*0.5),height:min(h*0.51,h-4-min(w*0.26,h*0.41)*1.2))
                        Text(percent).font(.system(size:min(15,max(10,h*0.22)),weight:.semibold)).foregroundStyle(frost).minimumScaleFactor(0.9)
                    }
                }
            }
        }.lineLimit(1)
        .foregroundStyle(.white)
        .padding(.horizontal,4).padding(.vertical,h < 36 ? 2 : 4).frame(width:w,height:h)
        .background(Frosted(radius:min(14,h*0.23),base:true))
        .overlay(shape.fill(.white.opacity(c.isPressed ? 0.24 : c.isHovered ? 0.12 : 0)))
        .overlay(shape.strokeBorder(c.isPopupOpen ? frost : .white.opacity(0.35),lineWidth:c.isPopupOpen ? 2 : 1))
        .scaleEffect(c.isPressed ? 0.93 : 1)
        .tileValue(status.isEmpty ? "\(dollars(b.total)) left, \(b.melted)% melted" : status)
        .task { if !c.isPreview { await store.load() } }
    }
}
