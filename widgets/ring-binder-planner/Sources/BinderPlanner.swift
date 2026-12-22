import DockMagicKit
import SwiftUI

struct BinderPlanner: DockWidget {
    let id = "binder-planner"
    let name = "Binder Planner"
    let symbol = "book.closed"
    var tileWidth: TileWidth { .extraWide }
    var handlesGlyphTier: Bool { true }
    var tileChrome: TileChrome { .fullBleed }
    var previewStates: [PreviewState] { [.empty,.loading,.failed] }
    var previewExamples: [String] { ["Page turn","Week","Month","Lists","Search","Export"] }
    var popupSizing: PopupSizing {
        let size = CGSize(width:720,height:604)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    func tile(_ c: TileContext) -> some View { BinderPlannerTile(c:c) }
    func popup(_ c: PopupContext) -> some View { PlannerPopup(c:c) }
}
struct BinderPlannerTile: View {
    let c: TileContext
    @ObservedObject var store = BinderStore.shared
    @Environment(\.accessibilityReduceMotion) var reduce
    var body: some View {
        TimelineView(.periodic(from:.now,by:60)) { tick in
            face(c.isPreview ? Dates.demo : tick.date)
        }
    }
    func face(_ date: Date) -> some View {
        let h = c.size.height
        let w = c.size.width
        let wide = w >= h*2
        let small = h < 37 || w < 52
        let stacked = !wide && h >= 55 && w >= 66
        let loading = c.isPreview ? c.previewState == .loading : !store.ready
        let failed = c.isPreview ? c.previewState == .failed : store.loadFailed || store.saveFailed
        let next = c.isPreview ? (c.previewState == .empty ? nil : Book.sample.next(date)) : store.book.next(date)
        let status = failed ? "Retry" : loading ? "Loading" : next?.0 ?? "Today"
        let title = failed ? "Open planner" : loading ? "Opening pages" : next?.1 ?? "Plan your day"
        let inset:CGFloat = small ? 2 : 3.5
        let binding:CGFloat = small ? 6 : wide ? 13 : 8
        let number = Dates.label(date,"d")
        let dateSize = min(h*(wide ? 0.46 : 0.34),w*(wide ? 0.22 : 0.28))
        let shortStatus = String(status.split(separator:"·")[0]).clean
        return ZStack {
            Leather(small:true)
            RoundedRectangle(cornerRadius:4).fill(Color.linen)
                .overlay(Grain().opacity(0.055))
                .padding(inset).padding(.leading,binding*0.35)
            HStack(spacing:0) {
                VStack(spacing:0) {
                    ForEach(0..<3) { i in
                        if i > 0 { Spacer(minLength:0) }
                        Ring().frame(width:binding+3,height: min(7,h*0.15))
                    }
                }.padding(.vertical,h*0.19)
                Spacer(minLength:0)
            }.padding(.leading,1)
            Group {
                if wide {
                    HStack(spacing: max(4,w*0.05)) {
                        VStack(spacing:-1) {
                            if h >= 50 { Text(Dates.label(date,"MMM").uppercased()).font(.system(size:max(10,h*0.18),weight:.bold)).tracking(0.7) }
                            Text(number).font(.system(size:dateSize,weight:.bold,design:.serif)).fixedSize()
                        }.foregroundStyle(Color.brick).frame(minWidth:w*0.21)
                        VStack(alignment:.leading,spacing:1) {
                            if h >= 45 {
                                Text(status).font(.system(size:max(10,h*0.205),weight:.bold)).foregroundStyle(Color.pine)
                            }
                            Text(h < 45 ? shortStatus : title)
                                .font(.system(size:max(11,h*0.233),weight:.semibold))
                        }.frame(maxWidth:.infinity,alignment:.leading)
                    }
                } else if stacked {
                    VStack(spacing:1) {
                        HStack(spacing:3) {
                            Text(number).font(.system(size:dateSize,weight:.bold,design:.serif)).fixedSize().foregroundStyle(Color.brick)
                            if w >= 80 { Text(Dates.label(date,"MMM")).font(.system(size:10,weight:.bold)) }
                        }
                        Text(shortStatus).font(.system(size:max(10,h*0.16),weight:.semibold)).foregroundStyle(Color.pine)
                        if h >= 65 && !loading && !failed { Text(next?.1 ?? "Plan day").font(.system(size:10,weight:.medium)) }
                    }
                } else {
                    VStack(spacing:0) {
                        Text(number).font(.system(size:max(11,min(w*0.33,h*0.49)),weight:.bold,design:.serif)).foregroundStyle(Color.brick)
                        if h >= 44 && w >= 55 { Text(shortStatus).font(.system(size:10,weight:.bold)) }
                    }
                }
            }.lineLimit(1).foregroundStyle(Color.ink).padding(.leading,binding+(small ? 6 : 8)).padding(.trailing,inset+(wide ? 4 : 2))
        }
        .frame(width:w,height:h)
        .overlay(RoundedRectangle(cornerRadius:7).strokeBorder(Color(0xf4ba60).opacity(c.isPopupOpen ? 1 : c.isHovered ? 0.85 : 0),lineWidth:c.isPopupOpen ? 2.5 : 1.5))
        .brightness(c.isPressed ? -0.12 : c.isHovered ? 0.04 : 0)
        .scaleEffect(c.isPressed ? 0.95 : 1)
        .animation(reduce ? nil : .easeOut(duration:0.14),value:c.isPressed)
        .tileValue(Dates.label(date,"MMMM d") + ", " + status + " " + title)
    }
}
