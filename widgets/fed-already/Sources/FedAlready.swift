import SwiftUI
import DockMagicKit

let ink = Color(red:0.12,green:0.23,blue:0.22)
let oat = Color(red:1,green:0.95,blue:0.83)
let rust = Color(red:0.68,green:0.24,blue:0.12)
let mint = Color(red:0.62,green:0.85,blue:0.76)
func roundFont(_ size:CGFloat,_ weight:Font.Weight = .bold) -> Font {
    .system(size:size,weight:weight,design:.rounded)
}
enum BowlSurface {
    case tile(TileContext)
    case popup(PopupContext)
}
struct Bowl: View {
    var surface:BowlSurface? = nil
    @State private var pouring = false
    private let duration = 0.68
    private func grains(_ fed:Date) -> GrainPile {
        GrainPile(amount:min(1,max(0,Date().timeIntervalSince(fed)/duration)))
    }
    let item:Serving
    let size:CGFloat
    @Environment(\.accessibilityReduceMotion) var reduce
    var body:some View {
        ZStack {
            Ceramic(name:item.pet,full:item.at != nil)
            Group {
                if pouring, !reduce, let fed = item.at, let surface {
                    switch surface {
                    case .tile(let c):
                        DMAnimation(c, fps: 24) { _ in grains(fed) }
                    case .popup(let c):
                        DMAnimation(c, fps: 24) { _ in grains(fed) }
                    }
                } else {
                    GrainPile(amount:item.at == nil ? 0 : 1)
                }
            }
            .task(id:item.at) {
                pouring = false
                guard !reduce, let fed = item.at else { return }
                let elapsed = Date().timeIntervalSince(fed)
                guard elapsed >= 0, elapsed < duration else { return }
                pouring = true
                try? await Task.sleep(for:.seconds(duration - elapsed))
                if !Task.isCancelled { pouring = false }
            }
        }.frame(width:size,height:size).accessibilityLabel(item.pet)
    }
}

struct FedAlready: DockWidget {
    let id = "fed-already"
    let name = "Fed Already"
    let symbol = "pawprint.fill"
    var tileWidth:TileWidth { .extraWide }
    var tileChrome:TileChrome { .fullBleed }
    var handlesGlyphTier:Bool { true }
    var previewStates:[PreviewState] { [.empty,.loading,.failed] }
    var previewExamples:[String] { ["Week","Setup"] }
    var popupSizing:PopupSizing {
        let size = CGSize(width:440,height:510)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    func tile(_ c:TileContext) -> some View {
        MealClock(preview:c.isPreview,state:c.previewState) { k,now,error in
            Face(c:c,k:k,now:now,error:error)
        }
    }
    func popup(_ c:PopupContext) -> some View {
        MealClock(preview:c.isPreview,state:c.previewState) { k,now,error in
            Panel(context:c,k:k,now:now,error:error,example:c.previewExample)
        }
    }
}

struct MealClock<Content:View>:View {
    let preview:Bool
    let state:PreviewState?
    let content:(Kitchen,Date,String?)->Content
    @ObservedObject private var store = Pantry.shared
    @State private var anchor = Date()
    var body:some View {
        if preview {
            content(state == .empty ? Kitchen() : .sample,Kitchen.exampleDate,state == .failed ? "Read error" : state == .loading ? "Loading" : nil)
        } else if store.ready {
            let now = max(anchor,Date())
            let deadline = store.data.nextWake(now)
            content(store.data,now,store.unsaved ? "Unsaved" : nil)
                .task(id:deadline) {
                    store.check()
                    guard let deadline else { return }
                    do {
                        try await Task.sleep(for:.seconds(max(0,deadline.timeIntervalSinceNow)))
                        try Task.checkCancellation()
                        anchor = Date()
                    } catch { return }
                }
                .onChange(of:store.data.reminders) { store.check() }
                .onReceive(NotificationCenter.default.publisher(for:.NSSystemClockDidChange)) { _ in anchor = Date() }
                .onReceive(NotificationCenter.default.publisher(for:.NSSystemTimeZoneDidChange)) { _ in anchor = Date() }
        } else { content(Kitchen(),Date(),store.failed ? "Read error" : "Loading") }
    }
}
struct Face:View {
    let c:TileContext
    let k:Kitchen
    let now:Date
    let error:String?
    var body:some View {
        let w = c.size.width
        let h = c.size.height
        let slot = k.start(now)
        let items = k.pets.map { k.serving($0,slot ?? now) }
        let due = items.filter{$0.at == nil}
        let setup = k.pets.isEmpty || slot == nil || k.people.isEmpty
        let status = error ?? (setup ? "Set up" : due.isEmpty ? "Fed" : k.late(now) ? "Late" : "Due")
        let title = setup || error != nil || items.count < 2 ? status : due.isEmpty ? "All fed" : "\(due.count) \(status.lowercased())"
        Group {
            if c.edge != .bottom, c.tier == .compact, !setup, error == nil, let pet = due.first ?? items.first {
                HStack(spacing:1) {
                    Bowl(surface:.tile(c),item:pet,size:min(h-8,w*0.36,33))
                    VStack(spacing:0) {
                        ViewThatFits(in:.horizontal) {
                            Text(pet.pet).font(roundFont(10)).fixedSize()
                            Color.clear.frame(width:0,height:0)
                        }
                        Text(status).font(roundFont(w < 64 ? 11 : 14,.heavy)).minimumScaleFactor(0.9).layoutPriority(1)
                    }
                }
            } else if c.tier == .glyph || (c.edge != .bottom && c.tier == .compact) {
                VStack(spacing:0) {
                    if h >= 39 { Image(systemName:"pawprint.fill").font(.system(size:11)) }
                    Text(w < 56 ? (error == nil ? (setup ? "Add" : (status == "Late" && w < 40 ? "Due" : status)) : error == "Loading" ? "Wait" : "Fix") : title)
                        .font(roundFont(min(17,h*0.46),.heavy)).minimumScaleFactor(0.72)
                }
            } else if setup || error != nil {
                let side = c.edge != .bottom
                let layout = side ? AnyLayout(VStackLayout(spacing:1)) : AnyLayout(HStackLayout(spacing:6))
                layout {
                    Bowl(item:Serving(pet:"",start:now),size:min(h*(side ? 0.48 : 0.76),48))
                    VStack(spacing:0) {
                        if !side && w > 130 { Text("Fed Already").font(roundFont(11)) }
                        Text(error ?? (k.pets.isEmpty ? "Add pet" : "Set up")).font(roundFont(side || w < 120 ? 13 : 17)).minimumScaleFactor(0.8)
                    }
                }
            } else if c.edge == .bottom && c.tier == .full && items.count <= 2 {
                HStack(spacing:4) {
                    ForEach(items,id:\.pet) { item in
                        HStack(spacing:3) {
                            Bowl(surface:.tile(c),item:item,size:min(h*0.84,w/CGFloat(items.count)*0.48))
                            VStack(alignment:.leading,spacing:0) {
                                Text(item.at == nil ? status : "Fed").font(roundFont(min(22,h*0.29),.heavy))
                                    .foregroundStyle(item.at == nil ? Color.orange : mint)
                                Text(clock(item.at ?? slot ?? now)).font(roundFont(11))
                                Text(item.who ?? "Meal").font(roundFont(10))
                            }.frame(maxWidth:.infinity,alignment:.leading)
                        }.frame(maxWidth:.infinity)
                    }
                }
            } else {
                let side = c.edge != .bottom
                let layout = side ? AnyLayout(VStackLayout(spacing:0)) : AnyLayout(HStackLayout(spacing:5))
                layout {
                    HStack(spacing:1) {
                        ForEach(items.prefix(side ? 2 : 3),id:\.pet) { item in
                            Bowl(surface:.tile(c),item:item,size:min(h*(side ? (items.count == 1 ? 0.51 : 0.56) : 0.72),(w-10)/CGFloat(min(items.count,side ? 2 : 3))*(side ? 1 : 0.49)))
                        }
                    }
                    VStack(spacing:0) {
                        Text(title).font(roundFont(min(22,h*0.27),.heavy)).minimumScaleFactor(0.8)
                        if side, items.count == 1, let item = items.first {
                            Text(clock(item.at ?? slot ?? now) + " " + (item.who ?? "meal")).font(roundFont(10))
                        }
                    }
                }
            }
        }.lineLimit(1).foregroundStyle(oat).padding(4)
        .frame(width:w,height:h).background(Mat())
        .overlay(c.isPressed ? Color.black.opacity(0.27) : .clear)
        .clipShape(RoundedRectangle(cornerRadius:10))
        .overlay(RoundedRectangle(cornerRadius:10).strokeBorder(c.isPopupOpen ? mint : c.isHovered ? oat : .clear,lineWidth:c.isPopupOpen ? 3 : 1))
        .tileValue(title)
    }
}
