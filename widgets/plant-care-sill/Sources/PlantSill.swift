import DockMagicKit
import SwiftUI
import Combine

struct PlantSill: DockWidget {
    let id = "plant-sill", name = "Plant Sill", symbol = "leaf.fill"
    var handlesGlyphTier: Bool { true }
    var tileWidth: TileWidth { .extraWide }
    var tileChrome: TileChrome { .fullBleed }
    var previewStates: [PreviewState] { [.empty,.loading,.failed] }
    var previewExamples: [String] { ["Plant details","History"] }
    var popupSizing: PopupSizing {
        let size = CGSize(width: 468,height: 430)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    func tile(_ c: TileContext) -> some View { SillTile(c:c) }
    func popup(_ c: PopupContext) -> some View { Garden(c:c) }
}

struct Plant: Codable, Identifiable {
    var id = UUID()
    var name = ""
    var kind = 0
    var days = 7
    var note = ""
    var log: [Date] = []
    var title: String { name.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty ? "New plant" : name }
    func left(_ now: Date, _ cal: Calendar = .current) -> Int {
        guard let last = log.last else { return 0 }
        return days - (cal.dateComponents([.day],from:cal.startOfDay(for:last),to:cal.startOfDay(for:now)).day ?? 0)
    }
    mutating func water(_ now: Date) {
        if log.last.map({ Calendar.current.isDate($0,inSameDayAs:now) }) != true { log.append(now) }
    }
}
struct Shelf: Codable {
    var plants: [Plant] = []
    var reminder = false
    func thirsty(_ now: Date) -> Int { plants.filter{$0.left(now)<=0}.count }
    static func decode(_ data: String) throws -> Shelf {
        try JSONDecoder().decode(Self.self,from:Data(data.utf8))
    }
    func encode() throws -> String { String(decoding:try JSONEncoder().encode(self),as:UTF8.self) }
    static let sample = Shelf(plants:[
        Plant(name:"Pilea",kind:0,days:5,note:"Turn the pot a little each week.",log:[-16,-11,-6].map{Date.now.addingTimeInterval(Double($0)*86400)}),
        Plant(name:"Aloe",kind:1,days:14,log:[.now]),
        Plant(name:"Rubber tree",kind:2,days:8,log:[.now.addingTimeInterval(-864000)])])
}
final class Keeper: ObservableObject {
    static let shared = Keeper()
    @Published var shelf = Shelf() { didSet { if ready { save() } } }
    @Published var ready = false
    @Published var failed = false
    @Published var warning = ""
    @Published var busy = false
    private var writing = false
    private var dirty = false
    init() { Task { await load() } }
    @MainActor func load() async {
        failed = false
        do {
            shelf = try Shelf.decode(try await DM.storageGet("sill") ?? "{\"plants\":[],\"reminder\":false}")
            ready = true
        } catch { failed = true }
    }
    func save() {
        dirty = true
        guard !writing else { return }
        writing = true
        Task { @MainActor in
            while dirty {
                dirty = false
                do {
                    try await DM.storageSet("sill",try shelf.encode())
                    if warning == "Changes not saved" { warning = "" }
                } catch { warning = "Changes not saved" }
            }
            writing = false
        }
    }
    @MainActor func toggle() async {
        guard !busy else {return}
        busy = true
        defer { busy = false }
        do {
            if shelf.reminder { try await DM.cancelNotification(id:"sill-morning") }
            else { try await DM.scheduleDailyNotification(id:"sill-morning",title:"Plant Sill",body:"Good morning! Check which plants need water.",hour:9,minute:0) }
            shelf.reminder.toggle()
            warning = ""
        } catch { warning = shelf.reminder ? "Could not cancel reminder" : "Reminders off · Check permissions" }
    }
}

extension Color {
    init(_ rgb:Int) { self.init(red:Double(rgb>>16)/255,green:Double(rgb>>8 & 255)/255,blue:Double(rgb & 255)/255) }
}
let ink = Color(0x193f36), cream = Color(0xfff4da), clay = Color(0xa53f23)
struct SillTile: View {
    let c: TileContext
    @ObservedObject var model = Keeper.shared
    var body: some View {
        TimelineView(.periodic(from:.now,by:60)) { t in
            let shelf = c.isPreview ? (c.previewState == .empty || c.previewState == .loading || c.previewState == .failed ? Shelf() : .sample) : model.shelf
            let error = c.isPreview ? c.previewState == .failed : model.failed
            let loading = c.isPreview ? c.previewState == .loading : !model.ready
            let label = error ? "Retry" : loading ? "Loading" : shelf.plants.isEmpty ? "Add plant" : "thirsty"
            let normal = label == "thirsty"
            let count = shelf.thirsty(t.date)
            let w = c.size.width, h = c.size.height
            let narrow = w < 70
            let tiny = h < 29
            let art = !narrow || h > 55
            let shape = RoundedRectangle(cornerRadius:min(12,h*0.22))
            HStack(spacing:0) {
                if art {
                    ZStack {
                        WindowScene()
                        HStack(spacing:0) {
                            ForEach(0..<(w > 144 ? 3 : 1),id:\.self) { i in
                                let p = shelf.plants.dropFirst(i).first
                                Portrait(kind:p?.kind ?? -1,droop:p.map{$0.left(t.date)<=0 ? 1:0} ?? 0)
                            }
                        }.padding(.vertical,h*0.07)
                    }.frame(width:w*(w > 144 ? 0.55:0.35)).clipped()
                }
                VStack(spacing:0) {
                    if normal && tiny && narrow {
                        HStack(spacing:1) { Image(systemName:"drop.fill").font(.system(size:10)); Text("\(count)").bold().font(.system(size:13)) }
                    } else if normal {
                        Text("\(count)").font(.system(size:max(13,min(h*0.445,42)),weight:.bold,design:.rounded)).foregroundColor(count>0 ? clay:ink)
                    }
                    if !tiny || !narrow {
                        Text(!normal && w < 144 && label == "Add plant" ? "Add\nplant":label).lineLimit(2).multilineTextAlignment(.center)
                            .font(.system(size:max(10.5,min(w < 100 ? 11:13,h*0.23)),weight:.semibold))
                    } else if !normal { Image(systemName:error ? "exclamationmark.triangle":loading ? "hourglass":"leaf.fill").font(.system(size:13)) }
                }.foregroundColor(ink).frame(maxWidth:.infinity)
            }.frame(width:w,height:h).background(cream).clipShape(shape)
                .overlay(shape.strokeBorder(c.isPopupOpen ? Color.orange : .white.opacity(c.isHovered ? 1:0.3),lineWidth:c.isHovered || c.isPopupOpen ? 2:1))
                .brightness(c.isPressed ? -0.16:c.isHovered ? 0.06:0).scaleEffect(c.isPressed ? 0.92:0.96)
                .tileValue(normal ? "\(count) thirsty":label)
        }
    }
}
