import DockMagicKit
import SwiftUI

let ink = Color(red:0.08,green:0.16,blue:0.24)
let paper = Color(red:1,green:0.95,blue:0.83)
let gold = Color(red:1,green:0.79,blue:0.41)
let rust = Color(red:0.66,green:0.20,blue:0.09)

struct ScopeBalloon: DockWidget {
    let id = "scope-balloon"
    let name = "Scope Balloon"
    let symbol = "balloon.fill"
    var handlesGlyphTier: Bool { true }
    var tileWidth: TileWidth { .extraWide }
    var tileChrome: TileChrome { .fullBleed }
    var previewStates: [PreviewState] { [.empty,.loading,.failed] }
    var previewExamples: [String] { ["No creep","Full load","Edit extra","Delete project"] }
    var popupSizing: PopupSizing {
        let s = CGSize(width:476,height:568)
        return PopupSizing(preferred:s,min:s,max:s)
    }
    func tile(_ c: TileContext) -> some View { Face(c:c) }
    func popup(_ c: PopupContext) -> some View { Panel(c:c) }
}
func state(_ preview: Bool,_ phase: PreviewState?,_ live: String) -> String {
    if !preview { return live }
    if phase == .failed { return "Read error" }
    if phase == .loading { return "Loading" }
    return ""
}
struct Dusk: View {
    var body: some View {
        Canvas { g,s in
            let w = s.width, h = s.height
            g.fill(Path(CGRect(origin:.zero,size:s)),with:.linearGradient(Gradient(colors:[ink,Color(red:0.16,green:0.32,blue:0.42),Color(red:0.94,green:0.54,blue:0.32)]),startPoint:.zero,endPoint:CGPoint(x:0,y:h*1.27)))
            for i in 1...36 {
                let x = w*CGFloat(i*37%101)/101, y = h*CGFloat(i*i*7%79)/120
                if x < w*0.39 || x > w*0.94 {
                    let r = min(1.6,h/70)
                    g.fill(Path(ellipseIn:CGRect(x:x,y:y,width:r,height:r)),with:.color(paper.opacity(0.8)))
                }
            }
            for j in 0...2 {
                var path = Path()
                path.move(to:CGPoint(x:0,y:h))
                for i in 0...14 {
                    let a = CGFloat((i*13+j*9)%7)/7
                    path.addLine(to:CGPoint(x:w*CGFloat(i)/14,y:h*(0.98+CGFloat(j)*0.025-a*(i < 5 && w > h*1.65 ? 0.17:0.055))))
                }
                path.addLine(to:CGPoint(x:w,y:h))
                g.fill(path,with:.color(ink.opacity(0.45+Double(j)*0.27)))
            }
        }
    }
}
struct BalloonPose {
    let scale: CGFloat
    let center: CGFloat
    init(load: Double, height: CGFloat) {
        // Give the first half of the range more travel for frequent small extras.
        let ratio = CGFloat(min(1,max(0,load)))
        let progress = min(1.4 * ratio, 0.4 + 0.6 * ratio)
        let initial: CGFloat = height < 22 ? 0.72 : height < 45 ? 0.51 : 0.38
        scale = initial + (0.93 - initial) * progress
        center = (initial/2 + 0.01) * (1-progress) + 0.53 * progress
    }
}
struct Flight: View {
    let load: Double
    @Environment(\.accessibilityReduceMotion) var reduced
    var body: some View {
        GeometryReader { geo in
            let h = min(geo.size.height,geo.size.width*1.35)
            let pose = BalloonPose(load:load,height:h)
            Canvas { g,s in
                g.scaleBy(x:s.width/100,y:s.height/134)
                func point(_ x:CGFloat,_ y:CGFloat)->CGPoint { CGPoint(x:x,y:y) }
                for x: CGFloat in [32,44,56,68] {
                    var rope = Path()
                    rope.move(to:point(x,88))
                    rope.addLine(to:point(x < 50 ? 41:59,119))
                    g.stroke(rope,with:.color(paper),lineWidth:h < 60 ? 4:1.6)
                }
                g.fill(Path(roundedRect:CGRect(x:39,y:117,width:22,height:16),cornerRadius:4),with:.color(.orange))
                g.fill(Path(CGRect(x:37,y:115,width:26,height:5)),with:.color(gold))
                if h > 45 && load > 0 {
                    let count = Int(ceil(min(1,load) * 4))
                    for x: CGFloat in [CGFloat(33),67,22,78].prefix(count) {
                        var line = Path()
                        line.move(to:point(x < 50 ? 40:60,105))
                        line.addLine(to:point(x,119))
                        g.stroke(line,with:.color(paper),lineWidth:1.8)
                        g.fill(Path(roundedRect:CGRect(x:x-4.5,y:118,width:9,height:12),cornerRadius:4),with:.color(gold))
                        g.fill(Path(CGRect(x:x-3,y:118,width:6,height:2)),with:.color(rust))
                    }
                }
                let colors:[Color] = [rust,paper,.orange,Color(red:0.95,green:0.24,blue:0.1),gold,paper,rust]
                let ribs:[CGFloat] = [-1,-0.82,-0.54,-0.27,0.27,0.54,0.82,1]
                func rib(_ v:CGFloat)->[CGPoint] {
                    [point(50+v*9,2+v*v*2),point(50+v*58,1),point(50+v*55,59),point(50+v*40,76),point(50+v*33,84),point(50+v*16,96),point(50+v*14,102)]
                }
                for i in colors.indices {
                    let a = rib(ribs[i]), b = rib(ribs[i+1])
                    var p = Path()
                    p.move(to:a[0])
                    p.addCurve(to:a[3],control1:a[1],control2:a[2])
                    p.addCurve(to:a[6],control1:a[4],control2:a[5])
                    p.addLine(to:b[6])
                    p.addCurve(to:b[3],control1:b[5],control2:b[4])
                    p.addCurve(to:b[0],control1:b[2],control2:b[1])
                    p.closeSubpath()
                    g.stroke(p,with:.color(colors[i]),lineWidth:1)
                    g.fill(p,with:.linearGradient(Gradient(colors:[colors[i],colors[i],rust]),startPoint:point(30,6),endPoint:point(56,112)))
                }
                g.fill(Path(roundedRect:CGRect(x:35,y:99,width:30,height:6),cornerRadius:3),with:.color(gold))
                if h > 56 {
                    for i in 0..<5 {
                        let x = CGFloat(i)*16+10
                        let y = 57-abs(CGFloat(i)-2)*3
                        var p = Path()
                        p.move(to:point(x,y))
                        p.addQuadCurve(to:point(x+16,57-abs(CGFloat(i)-1)*3),control:point(x+8,y+14))
                        g.stroke(p,with:.color(paper),lineWidth:1.6)
                        g.fill(Path(ellipseIn:CGRect(x:x-2,y:y-2,width:4,height:5)),with:.color(gold))
                    }
                }
            }
            .frame(width:h*0.73,height:h)
            .scaleEffect(pose.scale)
            .position(x:geo.size.width/2,y:geo.size.height/2+h*(pose.center-0.5))
            .animation(reduced ? nil : .easeInOut(duration:0.72),value:pose.scale)
        }
    }
}
struct Face: View {
    let c: TileContext
    @ObservedObject var store = Store.shared
    var body: some View {
        let status = state(c.isPreview,c.previewState,store.status)
        let p = c.isPreview ? (c.previewState == .empty ? nil : Ledger.example(c.previewExample).worst) : store.book.worst
        let w = c.size.width, h = c.size.height
        let side = w < h*1.65
        let small = h < 53
        let tiny = w < 48
        let label = !status.isEmpty ? status : p?.name ?? "Scope"
        let value = p?.percent ?? (w < 75 ? "Add":"Add project")
        let raw = p?.percent ?? ""
        let shown = raw.count > (w < 60 ? 3:5) ? (w < 60 ? ">99%":">9999%") : raw
        ZStack {
            Dusk()
            if tiny {
                VStack(spacing:-1) {
                    Flight(load:p?.ratio ?? 0)
                    Text(status.isEmpty ? (p == nil ? "Add":shown) : status == "Loading" ? "Wait":"Error")
                        .font(.system(size:11,weight:.heavy,design:.rounded).width(.compressed))
                        .minimumScaleFactor(0.91)
                }
            } else if side && !small {
                VStack(spacing:0) {
                    Flight(load:p?.ratio ?? 0)
                    Text(label).font(.system(size:11,weight:.bold)).foregroundStyle(gold)
                    if status.isEmpty {
                        Text(p == nil ? value : shown+(raw.count <= 4 ? " creep":"")).font(.system(size:p == nil ? 12:min(21,h*0.24),weight:.bold))
                            .minimumScaleFactor(0.68)
                    }
                }.padding(4)
            } else {
                HStack(spacing:1) {
                    Flight(load:p?.ratio ?? 0).frame(width:min(w*0.34,h*0.76))
                        VStack(alignment:.leading,spacing:0) {
                            Text(label).font(.system(size:min(16,max(10,h*0.20)),weight:.bold)).foregroundStyle(gold)
                            if status.isEmpty {
                                Text((p == nil ? value:shown) + (p != nil && w > 109 && raw.count <= 4 ? " creep":""))
                                    .font(.system(size:min(34,max(12,h*(p == nil ? 0.26 : (raw.count == 4 && w > 109 ? 0.30 : 0.37)))),weight:.bold))
                                    .minimumScaleFactor(0.65)
                            }
                        }.frame(maxWidth:.infinity,alignment:.leading)
                }.padding(.horizontal,3).padding(.vertical,1)
            }
        }
        .lineLimit(1).foregroundStyle(paper)
        .clipShape(RoundedRectangle(cornerRadius:9))
        .brightness(c.isPressed ? -0.16:c.isHovered ? 0.1:0)
        .overlay(RoundedRectangle(cornerRadius:9).strokeBorder(gold.opacity(c.isPopupOpen ? 1:0.3),lineWidth:c.isPopupOpen ? 2:0.7))
        .tileValue(status.isEmpty ? "\(label) \(value) scope creep":status)
    }
}
