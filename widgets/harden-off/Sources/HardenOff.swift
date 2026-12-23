import DockMagicKit
import SwiftUI

struct HardenOff:DockWidget {
    let id = "harden-off"
    let name = "Harden Off"
    let symbol = "leaf"
    var handlesGlyphTier:Bool { true }
    var tileWidth:TileWidth { .extraWide }
    var tileChrome:TileChrome { .fullBleed }
    var popupSizing: PopupSizing {
        let size = CGSize(width:420,height:504)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    var previewStates:[PreviewState] { [.empty,.loading,.failed] }
    var previewExamples:[String] { ["Day one","Overdue","Skipped","Finished","Overnight"] }
    func tile(_ c: TileContext) -> some View { Face(c:c) }
    func popup(_ c: PopupContext) -> some View { Panel(c:c) }
}
func example(_ state:PreviewState?,_ label:String?,_ now:Date) -> (Journal,String) {
    if state == .failed { return (Journal(),"Load failed") }
    if state == .loading { return (Journal(),"Loading") }
    if state == .empty { return (Journal(),"") }
    let start = Calendar.current.startOfDay(for:now)
    var t = Tray(name:"Basil",days:14,dates:(1...6).reversed().map { start.addingTimeInterval(-86400*Double($0)) })
    t.out = now.addingTimeInterval(-3600)
    if label == "Day one" { t = Tray(name:"Basil",days:14) }
    if label == "Overnight" {
        t = Tray(name:"Brandywine cherry tomatoes",days:14,dates:(1...12).reversed().map { start.addingTimeInterval(-86400*Double($0)) },out:now)
    }
    if label == "Overdue" { t.out = now.addingTimeInterval(-54000) }
    if label == "Skipped" { t.skip(now) }
    if label == "Finished" { t.days = 7; t.tick(now) }
    return (Journal(trays:label == "Finished" ? [t]:[t,Tray(name:"Tomatoes",days:10),Tray(name:"Peppers",days:8)]),"")
}
struct SceneClock<Content:View>:View {
    var tray: Tray?
    @ViewBuilder var content:(Date)->Content
    @State private var sampled = Date()

    var body: some View {
        let now = max(sampled, Date())
        let deadline = tray?.nextDeadline(after: now)
        content(now)
            .onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged)) { _ in sampled = Date() }
            .onReceive(NotificationCenter.default.publisher(for: .NSSystemClockDidChange)) { _ in sampled = Date() }
            .onReceive(NotificationCenter.default.publisher(for: .NSSystemTimeZoneDidChange)) { _ in sampled = Date() }
            .task(id: [deadline, sampled]) {
                guard let deadline else { return }
                do {
                    try await Task.sleep(for: .seconds(max(0, deadline.timeIntervalSinceNow)))
                    try Task.checkCancellation()
                    sampled = Date()
                } catch { return }
            }
    }
}
struct Face:View {
    let c:TileContext
    @ObservedObject var garden = Garden.shared
    var body: some View {
        let (book,phase) = c.isPreview ? example(c.previewState,c.previewExample,Date()) : (garden.book,garden.phase)
        SceneClock(tray:c.isPreview ? nil : book.active) { now in
            let t = book.active
            let w = c.size.width, h = c.size.height
            let side = c.edge != .bottom
            let late = (t?.due ?? .distantFuture) <= now
            let idle = phase.isEmpty ? (book.trays.isEmpty ? "Add tray":"All done"):(w<50 && phase == "Load failed" ? "Error":phase)
            let next = t.map{$0.skipped(now) || $0.rested(now)} ?? false
            let status = t?.status(now) ?? idle
            let main = late ? (w>120 ? "Bring in!":"In now!") : next ? (t?.skipped(now) == true ? "Skipped":"Done") : t?.hours ?? idle
            let art = Greenhouse(tray:t,lift:garden.lift,scene:.tile(c))
            let name = t?.name ?? "Harden Off"
            let title = Text(name).truncationMode(.tail).foregroundStyle(mint)
                .font(.system(size:side ? 10 : min(15,max(10,h*0.21)),weight:.semibold))
            let value = Text(h<44 && main.hasSuffix("m") ? main.replacingOccurrences(of:" ",with:""):main).font(.system(size:t == nil ? min(15,max(10,h*0.22)):min(30,max(11,h*(side ? 0.24:0.35))),weight:.bold,design:.rounded)).minimumScaleFactor(0.72)
            let detail = Text(next ? "Next " + (t?.hours ?? "") : status.replacingOccurrences(of:"Bring in ",with:w<180 ? "by ":"Bring in ").replacingOccurrences(of:" tomorrow",with:w<200 ? " +1d":" tomorrow")).font(.system(size:min(14,max(10,h*0.19)),weight:.semibold)).foregroundStyle(gold)
            Group {
                if side && h >= 45 {
                    VStack(spacing:0) {
                        HStack(spacing:2) {
                            title.fontWidth(.condensed)
                            if let end = t?.due, !late {
                                Text("by "+clock(end)).font(.system(size:10,weight:.bold)).foregroundStyle(gold).fixedSize()
                            }
                        }
                        art.frame(maxWidth:.infinity).frame(height:max(h*0.5,h-32))
                        value.fontWidth(.condensed)
                    }
                } else if side {
                    VStack(spacing:0) {
                        HStack(spacing:0) {
                            art
                            if t != nil {
                                Text(name).truncationMode(.tail).font(.system(size:10,weight:.semibold)).fontWidth(.compressed).foregroundStyle(mint)
                                    .minimumScaleFactor(0.9).frame(width:w*0.54)
                            }
                        }
                        value.fontWidth(.compressed).tracking(-0.35)
                    }
                } else {
                    HStack(spacing:3) {
                        art.frame(width:w*0.37)
                        VStack(alignment:.leading,spacing:h<43 ? -1:0) {
                            if t != nil || h >= 39 {
                                HStack(spacing:4) {
                                    title.fontWidth(.condensed)
                                    if let t, w>210 {
                                        Spacer()
                                        Text("Day \(t.dates.count+1) of \(t.days)").font(.system(size:12,weight:.medium)).foregroundStyle(cream).fixedSize()
                                    }
                                }
                            }
                            value.fontWidth(h<48 ? .condensed:.standard)
                            if t != nil && !late && h >= 43 { detail.minimumScaleFactor(0.8) }
                            else if let end = t?.due, !late && h >= 36 {
                                Text("by "+clock(end)).font(.system(size:10,weight:.semibold)).foregroundStyle(gold)
                            }
                        }.frame(maxWidth:.infinity,alignment:.leading)
                    }.padding(.trailing,w>185 ? 10:0)
                }
            }
            .lineLimit(1).foregroundStyle(cream)
            .padding(.horizontal,side ? 2:4).padding(.vertical,side || h<40 ? 1:3)
            .frame(width:w,height:h)
            .background(LinearGradient(colors:[late ? Color(0x973e24):pine,ink],startPoint:.topLeading,endPoint:.bottomTrailing),in:RoundedRectangle(cornerRadius:min(14,h/4)))
            .overlay(RoundedRectangle(cornerRadius:min(14,h/4)).strokeBorder(c.isPressed ? cream:c.isPopupOpen ? gold:c.isHovered ? mint:cream.opacity(0.18),lineWidth:c.isPressed ? 3:1.3))
            .tileValue([t?.name,t?.hours,status].compactMap{$0}.joined(separator:", "))
        }.task { if !c.isPreview { await garden.load() } }
    }
}
