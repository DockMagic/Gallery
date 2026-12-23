import DockMagicKit
import SwiftUI

struct FreezerMap: DockWidget {
    let id = "freezer-map"
    let name = "Freezer Map"
    let symbol = "snowflake"
    var tileWidth: TileWidth { .extraWide }
    var tileChrome: TileChrome { .fullBleed }
    var handlesGlyphTier: Bool { true }
    var popupSizing: PopupSizing {
        let s = CGSize(width:640,height:556)
        return PopupSizing(preferred:s,min:s,max:s)
    }
    var previewStates: [PreviewState] { [.empty,.loading,.failed] }
    var previewExamples: [String] { ["Open drawer","Baskets","Take 1","Edit item","Quality limits","Shopping list","One item","Edit drawer"] }
    func tile(_ c: TileContext) -> some View { FreezerMapTile(c:c) }
    func popup(_ c: PopupContext) -> some View { FreezerMapPopup(c:c) }
}

struct Display {
    var previewTake: TakenPortion?
    var book: Inventory
    var phase: ColdStore.Phase
    var today: Day
    static let sample: Inventory = {
        var data = Inventory()
        data.drawers = ["Top drawer","Middle drawer","Bottom drawer"].map { Drawer(name:$0) }
        data.categories[2].days = 60
        for (name,portions,days,bin,category) in [
            ("Salmon",2,87,0,2),("Peas",1,48,1,3),("Sourdough",4,36,0,6),
            ("Chicken thighs",3,23,2,1),("Mango",1,15,1,4),("Tomato soup",5,12,0,5),
            ("Pork chops",2,7,2,1),("Spinach",3,3,1,3),("Blueberries",2,1,1,4)
        ] {
            data.items.append(Frozen(name:name,portions:portions,frozen:Day(2026,12,24).adding(-days),drawer:data.drawers[bin].id,category:data.categories[category].id))
        }
        return data
    }()
    @MainActor init(_ store: ColdStore, _ preview: Bool, _ state: PreviewState?, _ example: String?) {
        today = preview ? Day(2026,12,24) : store.today
        phase = preview ? .ready : store.phase
        book = preview ? Self.sample : store.state
        guard preview else { return }
        if state == .loading { phase = .loading }
        if state == .failed { phase = .failed }
        if state == .empty || phase != .ready { book = Inventory(); return }
        if example == "Take 1", let food = book.oldest { previewTake = book.take(food.id) }
        if example == "Baskets" {
            book.basketMode = true
            book.drawers[0].name = "Left basket"
            book.drawers[1].name = "Center basket"
            book.drawers[2].name = "Right basket"
            for i in 0..<5 {
                book.items.append(Frozen(name:"Soup",portions:i+2,frozen:today,drawer:book.drawers[0].id,category:book.categories[0].id))
            }
        }
        if example == "One item" { book.items = Array(book.items.suffix(1)) }
        if example == "Edit drawer", let drawer = book.drawers.first { book.draft = EntryForm(drawer) }
        if example == "Edit item", let item = book.oldest { book.draft = EntryForm(item) }
    }
    var message: String {
        switch phase {
        case .failed: return "Can’t read"
        case .initial,.loading: return "Loading"
        case .ready: return "Empty"
        }
    }
}

struct FreezerMapTile: View {
    let c: TileContext
    @ObservedObject private var store = ColdStore.shared
    @Environment(\.accessibilityReduceMotion) var still
    var view: Display { Display(store,c.isPreview,c.previewState,c.previewExample) }
    var open: Bool { c.isHovered || c.isPopupOpen || c.isPressed || c.previewExample == "Open drawer" }
    var body: some View {
        let d = view
        let size = c.size
        let h = size.height
        let w = size.width
        let food = d.book.oldest
        let flagged = food.map { d.book.flagged($0,today:d.today) } ?? false
        let side = w < h*1.85
        let full = c.tier == .full
        let tight = side && h<45
        let radius = min(14,h*0.22)
        let frame = RoundedRectangle(cornerRadius:radius)
        let count = units(d.book.items.count,"item")
        let description = food.map { count + " frozen. Oldest is " + $0.name + ", frozen " + $0.frozen.relative(d.today) + (flagged ? ". Quality reminder" : "") } ?? "Freezer " + d.message.lowercased()
        let list = d.book.items.filter { $0.drawer == food?.drawer }
        ZStack {
            frame.fill(LinearGradient(colors:[c.isPressed ? Color(ice:0x83c5e4) : .white,Color(ice:0xccefff),Color(ice:0x98cce7)],startPoint:.topLeading,endPoint:.bottomTrailing))
            if tight {
                HStack(spacing:0) {
                    PocketDrawer(open:open, filled:food != nil).frame(width:w >= 46 ? 14 : 10)
                    let available = w - (w >= 46 ? 16 : 11)
                    VStack(spacing:-1) {
                        Text(food == nil ? "Freezer" : count)
                            .font(.system(size:w >= 46 ? 12:11,weight:.heavy).width(.compressed))
                            .fixedSize().visualEffect { content,proxy in
                                content.scaleEffect(x:min(1,available/max(1,proxy.size.width)),y:1)
                            }.frame(width:available)
                        Text(food?.name ?? (d.phase == .failed ? "Error" : d.message))
                            .font(.system(size:10,weight:.bold).width(.compressed))
                            .foregroundStyle(flagged ? Color.amber : .ink)
                            .frame(width:available+4).scaleEffect(x:available/(available+4),y:1)
                            .frame(width:available)
                            .background(flagged ? Color(ice:0xffd8a4) : Color(ice:0xfff6df),in:RoundedRectangle(cornerRadius:2))
                    }
                }
            } else if side {
                VStack(spacing:0) {
                    bin(list)
                        .frame(maxWidth:min(w-6,h*1.1),maxHeight:h*0.45)
                    if let food {
                        value(count, size:min(22,h*0.27))
                        HStack(spacing:2) {
                            if flagged { Image(systemName:"flag.fill").foregroundStyle(Color.amber) }
                            Text(food.name).minimumScaleFactor(0.93)
                        }.font(face(max(10,min(14,h*0.17)),.bold))
                        .padding(.horizontal,4).background(Paper())
                        if h >= 85 { Text("Oldest · "+food.frozen.relative(d.today)).font(face(10)) }
                    } else {
                        Text("Freezer").font(face(13,.heavy))
                        Text(d.message).font(face(11))
                    }
                }.padding(.horizontal,4).padding(.vertical,3)
            } else {
                HStack(spacing:full ? 6:3) {
                    bin(list).frame(width:w*(full ? 0.395:0.35))
                    if let food {
                        VStack(alignment:.leading,spacing:full ? 2:0) {
                            value(count,size:full ? min(h*0.33,32) : (h>33 ? 14:11))
                            if full {
                                Text("Oldest · "+food.frozen.relative(d.today))
                                    .font(face(max(10,min(14,h*0.17)),.bold)).foregroundStyle(Color.slate)
                            }
                            HStack(spacing:3) {
                                if flagged { Image(systemName:"flag.fill").foregroundStyle(Color.amber) }
                                Text(food.name)
                            }
                            .font(face(full ? min(18,h*0.22):10,.bold)).imageScale(.small)
                            .padding(.horizontal,full ? 6:3).padding(.vertical,full ? 1:0)
                            .background(Paper())
                            if h >= 92 {
                                Text(d.book.drawerName(food.drawer)+" · "+units(food.portions,"portion"))
                                    .font(face(12,.bold)).foregroundStyle(Color.slate).padding(.top,2)
                            }
                        }.frame(maxWidth:.infinity,alignment:.leading)
                    } else {
                        VStack(alignment:.leading,spacing:1) {
                            Text("Freezer").font(face(full ? 17:11,.bold))
                            Text(d.message).font(face(full ? 13:10))
                            if full && d.phase == .ready { Text(d.book.drawers.isEmpty ? "Add a drawer" : "Add an item").font(face(11,.bold)).foregroundStyle(Color.sea) }
                        }.frame(maxWidth:.infinity,alignment:.leading)
                    }
                }.padding(.leading,3).padding(.trailing,5).padding(.vertical,2)
            }
            frame.strokeBorder(c.isPopupOpen ? Color.sea : c.isHovered ? .white : .white.opacity(0.75),lineWidth:c.isPopupOpen || c.isHovered ? 2.3:1)
        }
        .lineLimit(1).foregroundStyle(Color.ink)
        .frame(width:w,height:h)
        .scaleEffect(c.isPressed && !still ? 0.95 : 1)
        .help(description)
        .tileValue(description)
        .task { if !c.isPreview { await store.load() } }
        .onChange(of:c.dockVisible) { _,visible in if visible { store.updateDay() } }
    }
    func value(_ text: String,size: CGFloat) -> some View {
        Text(text).font(face(size,.heavy).width(text.count > 8 ? .compressed : .standard))
            .monospacedDigit().minimumScaleFactor(max(0.55,10/size))
    }
    func bin(_ items: [Frozen]) -> some View {
        IceBin(foods:items,opening:open ? 1:0,mini:true,focus:open,basket:view.book.basketMode == true)
            .animation(still ? nil : .easeInOut(duration:0.4),value:open)
            .overlay(ColdBreath(open:open,mini:true))
    }
}

