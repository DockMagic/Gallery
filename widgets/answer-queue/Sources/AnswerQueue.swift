import SwiftUI
import DockMagicKit

struct AnswerQueue: DockWidget {
    let id = "answer-queue"
    let name = "Answer Queue"
    let symbol = "ticket.fill"
    var handlesGlyphTier:Bool { true }
    var tileChrome:TileChrome { .fullBleed }
    var refreshInterval:TimeInterval? { 1200 }
    var previewStates:[PreviewState] { [.empty,.loading,.failed] }
    var previewExamples:[String] { ["Caught up"] }
    var popupSizing: PopupSizing {
        let size = CGSize(width:424,height:536)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    func tile(_ c:TileContext) -> some View { Dispenser(c:c) }
    func popup(_ c:PopupContext) -> some View { Counter(c:c) }
}
let cream = Color(red:1,green:0.945,blue:0.78)
let ink = Color(red:0.16,green:0.115,blue:0.105)
let cherry = Color(red:0.81,green:0.103,blue:0.115)
struct Paper:Shape {
    func path(in r:CGRect) -> Path {
        var p = Path()
        p.move(to:.zero)
        p.addLine(to:CGPoint(x:r.width,y:0))
        let n = max(4,Int(r.width/5))
        for i in 0...n*2 {
            p.addLine(to:CGPoint(x:r.width*(1-CGFloat(i)/CGFloat(n*2)),y:r.height-(i%2 == 0 ? 0:2)))
        }
        p.closeSubpath()
        return p
    }
}
struct Dispenser:View {
    let c:TileContext
    @ObservedObject var model = QueueModel.shared
    var body:some View {
        TimelineView(.periodic(from:.now,by:60)) { time in
            let d = c.isPreview ? QueueData.sample(c.previewState,c.previewExample) : model.data
            let waiting = c.isPreview ? c.previewState == .loading : (!model.ready && model.warning.isEmpty) || model.busy
            let w = c.size.width-4
            let h = c.size.height-5
            let big = h >= 47 && w >= 46
            let slot = h * (big ? 0.38 : 0.24)
            let count = d.fresh(time.date.timeIntervalSince1970).count
            let failed = d.failed || (!c.isPreview && !model.ready && !model.warning.isEmpty)
            let setup = d.tags.isEmpty && !waiting && !failed
            let mark = setup ? "tag.fill" : failed ? "exclamationmark.triangle.fill" : "clock.fill"
            let label = setup ? "Tags" : failed ? "Offline" : waiting ? "Loading" : d.updated == 0 ? "Waiting" : "New"
            let show = d.updated > 0
            ZStack(alignment:.top) {
                RoundedRectangle(cornerRadius:h*0.26).fill(LinearGradient(colors:[Color(red:1,green:0.37,blue:0.28),cherry,Color(red:0.54,green:0.025,blue:0.04)],startPoint:.top,endPoint:.bottom))
                    .overlay(RoundedRectangle(cornerRadius:h*0.26).strokeBorder(.white.opacity(c.isPopupOpen ? 0.95:0.32),lineWidth:c.isPopupOpen ? 2:1))
                    .frame(width:w,height:h*0.86)
                if big {
                    Text(label).font(.system(size:max(10,min(14,h*0.19)),weight:.heavy,design:.rounded)).foregroundStyle(.white).frame(height:slot)
                }
                Capsule().fill(ink).frame(width:w*0.9,height:max(3,h*0.105)).offset(y:slot-1)
                ZStack {
                    Paper().fill(cream.gradient)
                    if show {
                        Text(String(count)).font(.system(size:max(11,min(h*(big ? 0.46:0.56),w*(count == 100 ? 0.37:0.55))),weight:.black,design:.rounded)).foregroundStyle(failed ? cherry:ink)
                            .fontWidth(.condensed).minimumScaleFactor(0.93).offset(y:-1)
                    } else {
                        Image(systemName:mark).font(.system(size:min(max(10,h*0.40),w*0.51),weight:.bold)).foregroundStyle(ink).offset(y:-1)
                    }
                }.frame(width:w*0.76,height:h-slot-2).offset(y:slot+1+(c.isHovered ? 1:0))
            }.frame(width:w,height:h,alignment:.top).brightness(c.isHovered ? 0.11:0).scaleEffect(c.isPressed ? 0.95:1)
            .frame(width:c.size.width,height:c.size.height).tileValue(show ? "\(count) new questions" : label)
        }
    }
}
