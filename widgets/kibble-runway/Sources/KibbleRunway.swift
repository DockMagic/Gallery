import DockMagicKit
import SwiftUI

struct KibbleRunway: DockWidget {
    let id = "kibble-runway"
    let name = "Kibble Runway"
    let symbol = "pawprint.fill"
    var handlesGlyphTier: Bool { true }
    var tileWidth: TileWidth { .extraWide }
    var tileChrome: TileChrome { .fullBleed }
    var previewStates: [PreviewState] { [.empty,.loading,.failed] }
    var previewExamples:[String] { ["Low supply","Order soon","Edit bag","Prices","Calendar","Weigh-in"] }
    var popupSizing: PopupSizing {
        let size = CGSize(width:548,height:456)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    func tile(_ c: TileContext) -> some View { RunTile(c:c) }
    func popup(_ c: PopupContext) -> some View { Journal(c:c) }
}
func previewBook(_ state:PreviewState?,_ example:String?,_ day:Int) -> Pantry {
    if state == .empty || state == .failed || state == .loading { return Pantry() }
    var p = Pantry.sample(day)
    if example == "Order soon" { p.delivery = "10" }
    if example == "Low supply" { p.current?.readings = [Reading(day:day,kg:"1")] }
    if ["Edit bag","Calendar","Weigh-in"].contains(example ?? "") { p.draft = p.current }
    if example == "Weigh-in" { p.draft?.readings?.insert(Reading(day:day,kg:"5"),at:0) }
    return p
}
struct RunTile: View {
    let c:TileContext
    @ObservedObject var store = Store.shared
    var body: some View {
        let p = c.isPreview ? previewBook(c.previewState,c.previewExample,store.today) : store.book
        let state = c.isPreview ? (c.previewState == .loading ? "Loading" : c.previewState == .failed ? "Retry" : "") : store.state
        let f = p.current?.forecast(store.today,lead:Int(p.delivery) ?? 0)
        // A Dock transition can offer a transient empty layout.
        let w = c.size.width.isFinite ? max(0,c.size.width) : 0
        let h = c.size.height.isFinite ? max(0,c.size.height) : 0
        let side = c.edge != .bottom
        let stack = side && c.tier == .full
        let tiny = side && !stack
        let urgency = f?.urgency(on:store.today) ?? .normal
        let due = urgency == .due
        let soon = urgency == .soon
        let alert = due ? "Order now" : soon ? "Order soon" : ""
        let face = due ? rust : soon ? Color(red:0.44,green:0.31,blue:0.10) : pine
        let accent = due || soon ? Color(red:1,green:0.88,blue:0.52) : wheat
        let artH = stack ? h*0.56 : h*0.94
        let value = f?.caption ?? (state.isEmpty ? "Add bag" : state)
        let font = f == nil ? min(14,h*0.36) : min(44,h*(stack ? 0.31 : 0.46))
        let art = SackArt(level:f?.level ?? 0,day:store.today,event:store.dip).frame(width:artH*0.70,height:artH)
        let title = Text("Kibble").font(.system(size:max(10,min(18,h*0.235)),weight:.bold,design:.rounded)).foregroundStyle(accent)
        let main = Text(value).font(.system(size:max(11,font),weight:.heavy,design:.rounded)).monospacedDigit().minimumScaleFactor(0.55).lineLimit(1)
        ZStack {
            RoundedRectangle(cornerRadius:min(h*0.22,17))
                .fill(face)
                .overlay(RoundedRectangle(cornerRadius:min(h*0.22,17))
                    .fill(c.isPressed ? Color.black.opacity(0.3) : c.isPopupOpen ? .black.opacity(0.17) : c.isHovered ? .white.opacity(0.09) : .clear))
                .overlay(RoundedRectangle(cornerRadius:min(h*0.22,17)).strokeBorder(accent.opacity(c.isHovered || c.isPopupOpen ? 1 : due || soon ? 0.8 : 0.36),lineWidth:c.isHovered ? 2 : 1))
            if stack {
                VStack(spacing:0) {
                    HStack(spacing:1) {
                        art
                        VStack(spacing:0) {
                            title.minimumScaleFactor(0.8)
                            if !alert.isEmpty {
                                Text(alert).font(.system(size:max(1,h*0.17),weight:.heavy).width(.condensed)).minimumScaleFactor(0.8)
                            }
                        }
                    }
                    main
                }.padding(.horizontal,4)
            } else if tiny {
                let glyph = w < 45
                let bagWidth = min(h*0.65,w*0.36)
                let textWidth = max(1,w - bagWidth - (glyph ? 4 : 6))
                let squeeze = glyph ? 0.63 : 0.79
                let label = due ? (glyph ? "Order" : "Order now") : soon ? (glyph ? "Soon" : "Order soon") : glyph ? "Food" : "Kibble"
                HStack(spacing:1) {
                    SackArt(level:f?.level ?? 0,day:store.today,event:store.dip,simplified:true)
                        .frame(width:bagWidth,height:max(0,h-2))
                    VStack(spacing:0) {
                        Text(label).font(.system(size:max(10,h*0.32),weight:.bold).width(.compressed))
                            .foregroundStyle(accent)
                        Text(value).font(.system(size:max(1,h*0.45),weight:.heavy).width(.compressed))
                            .frame(width:textWidth/squeeze)
                            .scaleEffect(x:squeeze,y:1)
                            .frame(width:textWidth)
                    }.lineLimit(1).minimumScaleFactor(0.55)
                }.padding(.horizontal,glyph ? 1.5 : 2.5)
            } else {
                HStack(spacing:w*0.04) {
                    art
                    VStack(alignment:.leading,spacing:0) {
                        if alert.isEmpty { title.minimumScaleFactor(0.85) }
                        else {
                            Text(h < 43 ? alert : "Kibble · "+alert)
                                .font(.system(size:max(10,min(24,h*0.23)),weight:.heavy,design:.rounded))
                                .foregroundStyle(accent).minimumScaleFactor(0.78)
                        }
                        main
                    }
                }.padding(.horizontal,4)
            }
        }.frame(width:w,height:h).foregroundStyle(paper)
        .tileValue("Kibble, "+value+(alert.isEmpty ? "" : ", "+alert))
        .task { if !c.isPreview { await store.load() } }
    }
}
