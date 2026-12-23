import SwiftUI
import DockMagicKit

struct PotluckTable: DockWidget {
    let id = "potluck-table"
    let name = "Potluck Table"
    let symbol = "fork.knife"
    var tileWidth: TileWidth { .extraWide }
    var tileChrome: TileChrome { .fullBleed }
    var handlesGlyphTier: Bool { true }
    var popupSizing: PopupSizing {
        let size = CGSize(width:700,height:620)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    var previewStates: [PreviewState] { [.empty,.loading,.failed] }
    var previewExamples: [String] { ["Guests set","All covered","Allergen search","Edit dish","Large lunch"] }
    func tile(_ c: TileContext) -> some View { TableTile(c:c) }
    func popup(_ c: PopupContext) -> some View { TablePopup(c:c) }
}

enum Example {
    static func phase(_ state: PreviewState?) -> Phase {
        state == .loading ? .loading : state == .failed ? .failed : .ready
    }
    static func book(_ state: PreviewState?, _ example: String?) -> Book {
        guard state != .empty && state != .failed && state != .loading else { return Book() }
        var p = Lunch(guests:18, dishes:[
            Dish(name:"Margherita pizza",who:"Jo",course:.main,portions:8,allergens:"Gluten, milk"),
            Dish(name:"Tomato bruschetta",who:"Rae",course:.starter,portions:10,allergens:"Gluten"),
            Dish(name:"Garden salad",who:"Sam",course:.side,portions:14),
            Dish(name:"Berry pie",who:"Kit",course:.dessert,portions:16,allergens:"Nuts, gluten"),
            Dish(name:"Lemonade",who:"Lee",course:.drinks,portions:20),
            Dish(name:"Plates & forks",who:"Kai",course:.supplies,portions:12),
            Dish(name:"Apple tart",who:"Pat",course:.dessert,portions:6,allergens:"Milk, gluten")
        ],updated:.now)
        if example == "Guests set" { p.dishes = [] }
        if example == "All covered" { p.guests = 8 }
        if example == "Large lunch" {
            p.guests = 9999
            p.shares["supplies"] = 500
            for i in 1...6 { p.dishes.append(Dish(name:"Salad \(i)",who:"Alex",course:.side,portions:2)) }
        }
        return Book(lunch:p,ticket:example == "Edit dish" ? Ticket(p.dishes.first) : nil)
    }
}

struct TableTile: View {
    let c: TileContext
    @ObservedObject var model = TableModel.shared
    @Environment(\.accessibilityReduceMotion) var reduce
    var body: some View {
        let p = c.isPreview ? Example.book(c.previewState,c.previewExample).lunch : model.book.lunch
        let state = c.isPreview ? Example.phase(c.previewState) : model.phase
        let event = c.isPreview || reduce ? nil : model.landing
        let empty = p.dishes.isEmpty
        let short = empty ? nil : p.shortage
        let title = state == .failed ? "Read error" : state == .loading ? "Loading" :
            empty ? (p.guests == 0 ? "Set guests" : "Add a dish") : short?.course.title ?? "All set"
        let note = short?.status ?? (empty ? "Potluck" : quantity(p.guests,"guest"))
        let h = c.size.height, w = c.size.width
        let across = w > h*1.72
        let tiny = !across && h < 36
        let detail = across && h >= 68 && w > 155
        let roomy = across && h >= 84 && w > 218
        let tall = !across && h >= 58
        let band = across ? min(w*0.35,h*1.3) : (tiny ? h-13 : tall ? h-33 : h-24)
        let plate = across ? min(h*0.82,band*0.9) : min(w*0.84,band*0.87)
        let showGap = !empty && short?.dishes.isEmpty == false && event == nil && (tall || detail)
        let amount = CGFloat(short?.gap ?? 0) / CGFloat(max(1,short?.target ?? 1))
        let miniPlate = plate * (0.40 + 0.26*amount)
        let illustrated = showGap && across ? plate*0.81 : plate
        let shift = showGap ? (across ? plate*0.145 : plate*0.34) : 0
        let picture = event?.dish ?? (short == nil ? p.dishes.first : short?.dishes.first)
        let name = tiny && empty ? (state == .failed ? "Error" : state == .loading ? "Loading" : "Potluck") : title
        let travel = across ? 0 : tiny && w >= 45 && short != nil ? 0 : -w*0.23
        let shape = RoundedRectangle(cornerRadius:min(14,h*0.21),style:.continuous)
        ZStack(alignment:across ? .leading : .top) {
            Color.paper
            Gingham(pitch:max(3,min(9,plate*0.16)))
                .frame(width:across ? band : w,height:across ? h : band)
                .overlay {
                    if showGap {
                        Placed(dish:nil)
                            .frame(width:miniPlate,height:miniPlate)
                            .offset(x:across ? plate*0.35 : plate*0.53,y:across ? plate*0.21 : 0)
                    }
                    Placed(dish:picture,flight:event == nil ? 0 : plate*0.34,drift:event == nil ? 0 : travel)
                        .frame(width:illustrated,height:illustrated)
                        .id(event?.id)
                        .offset(x:tiny && w >= 45 && short != nil ? -14 : -shift,y:showGap && across ? -plate*0.10 : 0)
                    if tiny && w >= 45 && short != nil {
                        Text("Need").font(type(10,.heavy)).fontWidth(.condensed)
                            .foregroundStyle(Color.redInk).padding(.horizontal,2)
                            .background(Color.paper,in:RoundedRectangle(cornerRadius:3))
                            .offset(x:8)
                    }
                }
            VStack(alignment:across ? .leading : .center, spacing:detail ? 1 : 0) {
                if detail {
                    Text("POTLUCK TABLE").font(type(roomy ? 12 : 10,.heavy)).tracking(0.65).foregroundStyle(Color.umber)
                } else if empty && !tiny {
                    Text("Potluck").font(type(min(13,max(10,h*0.22)),.bold)).foregroundStyle(Color.umber)
                }
                Text(name)
                    .font(type(empty ? min(14,max(10,h*0.26)) : across ? min(28,max(12,h*0.37)) : tall ? 15 : 11,.heavy))
                    .fontWidth(.condensed)
                    .foregroundStyle(short == nil && !empty ? Color.basil : tiny && short != nil ? Color.redInk : Color.ink)
                if roomy, let short {
                    Text(String(short.total) + " of " + String(short.target) + " portions")
                        .font(type(min(15,h*0.143))).foregroundStyle(Color.umber)
                }
                if !tiny && !empty {
                    Text(!c.isPreview && model.saveError != nil ? "Unsaved" : note)
                        .font(type(across ? min(18,max(10,h*0.25)) : tall ? 12 : 10,.bold))
                        .foregroundStyle(short != nil ? Color.redInk : Color.umber)
                }
            }
            .lineLimit(1).minimumScaleFactor(0.65)
            .padding(.horizontal,across ? max(4,w*0.045) : 3)
            .frame(width:across ? w-band : w,height:across ? h : h-band,alignment:across ? .leading : .center)
            .offset(x:across ? band : 0,y:across ? 0 : band)
        }
        .frame(width:w,height:h)
        .clipShape(shape)
        .overlay(shape.strokeBorder(c.isPopupOpen ? Color.basil : c.isHovered ? Color.redInk : Color.ink.opacity(0.25),lineWidth:c.isPopupOpen ? (tiny ? 1.5 : 2.5) : c.isHovered ? (tiny ? 1 : 2) : 1))
        .scaleEffect(c.isPressed ? 0.94 : 1)
        .tileValue(title + (empty ? "" : ", " + note))
        .task { if !c.isPreview { await model.load() } }
    }
}
