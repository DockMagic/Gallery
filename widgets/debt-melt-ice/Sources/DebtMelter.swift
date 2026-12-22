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
    var body: some View {
        Canvas { g,size in
            let scale = min(size.width,size.height)/100
            g.translateBy(x:(size.width-scale*100)/2,y:(size.height-scale*100)/2)
            g.scaleBy(x:scale,y:scale)
            func oval(_ x:Double,_ y:Double,_ w:Double,_ h:Double,_ color:Color) {
                g.fill(Path(ellipseIn:CGRect(x:x-w/2,y:y-h/2,width:w,height:h)),with:.color(color))
            }
            let t = (time/4.6+0.74).truncatingRemainder(dividingBy:1)
            let pool = 90-19*fill
            oval(50,89,pool,18,frost.opacity(0.43))
            oval(50,87,pool-7,13,frost.opacity(0.52))
            oval(35,92,23,2,.white.opacity(0.8))
            oval(80,96,9,3,frost)
            if fill <= 0 { return }
            if t > 0.82 {
                let u = (t-0.82)/0.18
                g.stroke(Path(ellipseIn:CGRect(x:50-u*26,y:87-u*6,width:52*u,height:12*u)),with:.color(.white.opacity(1-u)),lineWidth:2)
            } else {
                let y = 59+26*pow(t/0.82,3)
                var drop = Path()
                drop.move(to:CGPoint(x:50,y:y-10))
                drop.addCurve(to:CGPoint(x:50,y:y+4),control1:CGPoint(x:49,y:y-7),control2:CGPoint(x:40,y:y+4))
                drop.addCurve(to:CGPoint(x:50,y:y-10),control1:CGPoint(x:60,y:y+4),control2:CGPoint(x:51,y:y-7))
                g.fill(drop,with:.color(frost))
                oval(48,y,2.4,4,.white)
            }
            let k = 0.29+0.71*sqrt(fill)
            g.translateBy(x:50,y:60)
            g.scaleBy(x:k,y:k)
            g.translateBy(x:-50,y:-60)
            func facet(_ coords:[Double],_ a:Color,_ b:Color) {
                var p = Path()
                for i in stride(from:0,to:coords.count,by:2) {
                    let pt = CGPoint(x:coords[i],y:coords[i+1])
                    if i == 0 { p.move(to:pt) } else { p.addLine(to:pt) }
                }
                p.closeSubpath()
                g.fill(p,with:.linearGradient(Gradient(colors:[a,b]),startPoint:CGPoint(x:30,y:8),endPoint:CGPoint(x:58,y:60)))
                g.stroke(p,with:.color(.white.opacity(0.85)),style:StrokeStyle(lineWidth:1.8,lineJoin:.round))
            }
            facet([16,12,44,2,82,10,52,23],.white,frost)
            facet([16,12,52,23,51,60,17,47],frost,Color(red:0.16,green:0.57,blue:0.98))
            facet([52,23,82,10,81,46,51,60],.cyan,.blue)
            facet([22,21,37,26,22,38],.white,.clear)
            oval(41,42,5,5,.white.opacity(0.8))
            oval(36,36,3,3,.white)
            oval(75,28,3,16,frost)
        }.accessibilityHidden(true)
    }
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
        let art = w >= 96 && h >= 48
        let shape = RoundedRectangle(cornerRadius:min(14,h*0.23))
        let value = shortMoney(b.total)
        let percent = "\(b.melted)%"
        let cube = DMAnimation(c,fps:10) { time in
            Ice(fill:status.isEmpty ? Double(100-b.melted)/100 : 1,time:time)
        }
        let big = min(27,h*0.34)
        let font = Font.system(size:big,weight:.bold,design:.rounded)
        Group {
            if !status.isEmpty {
                if tiny {
                    cube.frame(width:h-9,height:h-9)
                } else if w < 52 {
                    Text(failed ? "Retry" : loading ? "Wait" : "Add").font(.system(size:13,weight:.bold,design:.rounded))
                } else if art {
                    HStack(spacing:3) {
                        cube.frame(width:min(w*0.32,h-12))
                        VStack(spacing:2) {
                            Text(status).font(.system(size:min(w*0.125,23),weight:.bold,design:.rounded))
                            Text("Debt Melter").font(.system(size:min(w*0.103,14),weight:.medium)).foregroundStyle(frost)
                        }
                    }
                } else {
                    VStack(spacing:1) {
                        if h >= 48 { cube.frame(height:h*0.47) }
                        Text(status).font(.system(size:w*0.177,weight:.bold,design:.rounded))
                    }
                }
            } else if tiny {
                Text(side ? percent : value)
                    .font(.system(size:side ? (b.melted == 100 ? 10 : 11) : 14,weight:.bold,design:.rounded))
                    .minimumScaleFactor(0.9)
            } else if art {
                HStack(spacing:3) {
                    cube.frame(width:min(w*0.30,h-10))
                    VStack(spacing:1) {
                        Text(value).font(font).minimumScaleFactor(0.74)
                        Text(percent + (w >= 120 && (b.melted < 100 || w >= 138) ? " melted" : ""))
                            .font(.system(size:min(14,max(10,h*0.185)),weight:.semibold)).foregroundStyle(frost)
                    }
                }
            } else {
                VStack(spacing:0) {
                    Text(value).font(.system(size:min(w*0.27,h*0.42),weight:.bold,design:.rounded)).minimumScaleFactor(0.78)
                    HStack(spacing:2) {
                        if h >= 54 { cube.frame(width:h*0.39,height:h*0.39) }
                        Text(percent).font(.system(size:min(15,max(10,h*0.22)),weight:.semibold)).foregroundStyle(frost)
                    }
                }
            }
        }.lineLimit(1)
        .foregroundStyle(.white)
        .padding(.horizontal,4).padding(.vertical,h < 36 ? 4 : 5).frame(width:w,height:h)
        .background(shape.fill(glass))
        .background(shape.fill(ocean))
        .overlay(shape.fill(.white.opacity(c.isPressed ? 0.24 : c.isHovered ? 0.12 : 0)))
        .overlay(shape.strokeBorder(c.isPopupOpen ? frost : .white.opacity(0.35),lineWidth:c.isPopupOpen ? 2 : 1))
        .scaleEffect(c.isPressed ? 0.93 : 1)
        .tileValue(status.isEmpty ? "\(dollars(b.total)) left, \(b.melted)% melted" : status)
        .task { if !c.isPreview { await store.load() } }
    }
}
