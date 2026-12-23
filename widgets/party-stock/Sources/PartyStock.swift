import DockMagicKit
import SwiftUI

struct PartyStock: DockWidget {
    let id = "party-stock"
    let name = "Party Stock"
    let symbol = "wineglass"
    var tileWidth: TileWidth { .extraWide }
    var tileChrome: TileChrome { .fullBleed }
    var handlesGlyphTier: Bool { true }
    var previewStates: [PreviewState] { [.empty,.loading,.failed] }
    var previewExamples: [String] { ["Party","Rules","Leftovers","Calendar","Large party","Overdue"] }
    var popupSizing: PopupSizing {
        let size = CGSize(width:480,height:576)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    func tile(_ c: TileContext) -> some View { PartyStockTile(c:c) }
    func popup(_ c: PopupContext) -> some View { PartyStockPopup(c:c) }
}

struct Status {
    var phase: PartyStore.Phase
    var plan: Party?
    var today: PartyDay
    var error = false
    @MainActor init(_ store: PartyStore, _ preview: Bool, _ state: PreviewState?, _ sample: String?) {
        phase = store.phase
        today = store.today
        plan = store.book.active
        error = store.errorText != nil
        if preview {
            phase = state == .loading ? .reading : state == .failed ? .failed : .ready
            error = false
            today = PartyDay(year:2027,month:6,day:10)
            plan = nil
            if phase == .ready && state != .empty {
                var p = Party(day:PartyDay(year:2027,month:6,day:sample == "Overdue" ? 8:19))
                p[.adults] = "12"
                p[.children] = "4"
                p.hot = true
                if sample == "Leftovers" { p.notes = "Two bags of ice left. Try a smaller hot-day allowance next time." }
                for row in p.rows where sample == "All bought" || row.item == .food || row.item == .wine { p.tick(row) }
                if sample == "Draft" { p = Party(day:p.day) }
                if sample == "Small party" {
                    p = Party(day:p.day)
                    p[.children] = "2"
                    p[.hours] = "1"
                }
                if sample == "Ice only" {
                    for row in p.rows where !row.done && row.item != .ice { p.tick(row) }
                }
                if sample == "Large party" {
                    p.bought = [Supply.food.rawValue: 25]
                    p[.adults] = "99999"
                    p[.children] = "99999"
                    p[.hours] = "168"
                    p[.first] = "99"
                    p[.next] = "99"
                    p[.bites] = "99"
                }
                plan = p
            }
        }
    }
    var urgent: Bool { (plan?.day ?? today) <= today && (plan?.left ?? 0) > 0 }
    var past: Bool { (plan?.day ?? today) < today }
    var value: String {
        if phase == .reading { return "Loading" }
        if phase == .failed { return "Retry" }
        if error { return "Unsaved" }
        guard let p = plan else { return "Plan party" }
        if p.issue != nil { return p.guests == 0 && p.invalid == nil ? "Add guests" : "Edit plan" }
        if p.rows.isEmpty { return "No items" }
        return p.left == 0 ? "All bought" : "\(p.left) to buy"
    }
    var tiny: String {
        if phase == .failed { return "Retry" }
        if phase == .reading { return "Wait" }
        if error { return "Error" }
        guard let p = plan else { return "Plan" }
        if p.issue != nil { return "Edit" }
        if p.rows.isEmpty { return "None" }
        if urgent { return "\(p.left) due" }
        return p.left == 0 ? "Done" : "Buy \(p.left)"
    }
    var date: String {
        guard let p = plan else { return "" }
        return (urgent ? (past ? "Late · " : "Today · ") : "") + p.day.short
    }
    var color: Color { urgent || error || phase == .failed ? coral : plan?.left == 0 && plan?.issue == nil ? mint : gold }
}

struct Sea: View {
    var body: some View {
        LinearGradient(colors:[ink(0x18586A),ink(0x0A3344),ink(0x071F2D)],startPoint:.topTrailing,endPoint:.bottomLeading)
    }
}
struct PartyStockTile: View {
    let c: TileContext
    @ObservedObject private var store = PartyStore.shared
    @Environment(\.accessibilityReduceMotion) private var reduced
    var body: some View {
        let s = Status(store,c.isPreview,c.previewState,c.previewExample)
        let w = c.size.width, h = c.size.height
        let bottom = c.edge == .bottom
        let full = c.tier == .full
        let glyph = c.tier == .glyph
        let quiet = s.phase != .ready || s.error
        let border = RoundedRectangle(cornerRadius:min(16,h*0.21),style:.continuous)
        ZStack {
            Sea().clipShape(border)
            border.fill(c.isPressed ? deep.opacity(0.6) : c.isHovered ? Color.white.opacity(0.14) : .clear)
            border.strokeBorder(c.isPopupOpen ? gold : s.urgent ? coral : foam.opacity(c.isHovered ? 0.94:0.35),lineWidth:c.isPopupOpen || s.urgent ? 2:1)
            if bottom {
                HStack(spacing:1) {
                    Tub(stock:StockArt(s.plan)).frame(width:min(w*0.48,h*1.38),height:h-3)
                    VStack(alignment:.leading,spacing:0) {
                        if full || (h >= 41 && s.plan == nil) {
                            Text("PARTY STOCK").font(face(max(10,h*0.165),.heavy)).foregroundStyle(cream)
                        }
                        Text(glyph || (!full && (s.plan == nil || s.urgent || s.value.count > 8)) ? s.tiny : s.value)
                            .font(face(quiet ? max(10,min(17,h*0.23)) : min(h*(full ? 0.35:0.41), w*(s.value.count > 8 ? 0.102:0.12)),.heavy)).foregroundStyle(s.color)
                            .minimumScaleFactor(0.72)
                        if s.plan != nil && !glyph {
                            Text(s.urgent && !full ? s.plan?.day.short ?? "" : s.date).font(face(max(10,h*0.205))).foregroundStyle(cream).minimumScaleFactor(0.8)
                        }
                    }.frame(maxWidth:.infinity,alignment:.leading)
                }.padding(.horizontal,4)
            } else {
                VStack(spacing:0) {
                    Tub(stock:StockArt(s.plan)).frame(height:h - (full && s.plan != nil ? 33 : glyph ? 12:15) - 1)
                    Text(full ? s.value : s.tiny).font(face(full && !quiet ? 17:glyph ? 11:13,.heavy))
                        .foregroundStyle(s.color).minimumScaleFactor(0.78)
                        .frame(height:full ? 18:glyph ? 12:15)
                    if full && s.plan != nil {
                        Text(s.date).font(face(11)).foregroundStyle(cream).minimumScaleFactor(0.88).frame(height:13)
                    }
                }.padding(.horizontal,3)
            }
        }
        .frame(width:w,height:h)
        .lineLimit(1)
        .animation(reduced ? nil : .easeOut(duration:0.15),value:c.isHovered)
        .tileValue(s.value + " " + s.date + (s.plan == nil ? "" : ", \(StockArt(s.plan).total) bottles left"))
        .task { if !c.isPreview { await store.load() } }
    }
}
