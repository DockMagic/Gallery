import DockMagicKit
import SwiftUI
import Combine

struct Item: Identifiable, Codable {
    var id = UUID()
    var text: String
    var done = false
}
struct Note: Identifiable, Codable {
    var id = UUID()
    var tab = "Inbox"
    var title = ""
    var notes = ""
    var items: [Item] = []
    var name: String { title.trim.isEmpty ? "Untitled" : title.trim }
    var open: Int { items.filter { !$0.done }.count }
    var plain: String {
        ([name, "", "Notes", notes, "", "Actions"] + items.map { ($0.done ? "[x] " : "[ ] ") + $0.text }).joined(separator:"\n") + "\n"
    }
    var filename: String {
        let safe = name.components(separatedBy: CharacterSet(charactersIn:"/:\\").union(.controlCharacters)).joined(separator:"-")
        return String(safe.trimmingCharacters(in: CharacterSet(charactersIn:". ")).prefix(45)).orCard + ".txt"
    }
}
extension String {
    var trim: String { trimmingCharacters(in:.whitespacesAndNewlines) }
    var orCard: String { isEmpty ? "Card" : self }
}
struct Box: Codable {
    var tabs = ["Inbox"]
    var tab = "Inbox"
    var cards: [Note] = []
    var top: UUID?
    var current: Note? { cards.first { $0.id == top } }
    func matches(_ search:String) -> [Note] {
        cards.filter { card in
            search.trim.isEmpty ? card.tab == tab :
                ([card.tab,card.name,card.notes] + card.items.map(\.text)).contains {
                    $0.range(of:search.trim,options:[.caseInsensitive,.diacriticInsensitive]) != nil
                }
        }
    }
    mutating func select(_ card:Note?) {
        top = card?.id
        if let card { tab = card.tab }
    }
    mutating func add() {
        cards.insert(Note(tab:tab),at:0)
        select(cards.first)
    }
    mutating func divide(_ label:String) {
        guard !label.trim.isEmpty, !tabs.contains(where:{$0.lowercased()==label.trim.lowercased()}) else { return }
        tab = label.trim
        tabs.append(tab)
        top = nil
    }
    mutating func step(_ delta:Int, search:String) {
        let list = matches(search)
        guard !list.isEmpty else { return }
        let i = list.firstIndex { $0.id == top } ?? 0
        select(list[(i + delta % list.count + list.count) % list.count])
    }
    static var sample: Box {
        var b = Box()
        b.tabs += ["Studio","Ideas"]
        b.tab = "Studio"
        b.cards = [Note(tab:b.tab,title:"Kickoff",notes:"Keep the first workshop small.\nBring paper samples and two cover options.\nLeave Friday open for feedback.",items:[Item(text:"Book the print room",done:true),Item(text:"Sketch three layouts"),Item(text:"Order cream stock")]),Note(tab:b.tab,title:"Workshop"),Note(tab:b.tab,title:"Print run")]
        b.select(b.cards.first)
        return b
    }
}
final class Tin: ObservableObject {
    static let shared = Tin()
    @Published var box = Box() { didSet { if ready && !demo { save() } } }
    @Published var ready = false
    @Published var error = false
    let demo: Bool
    var saving = false
    var dirty = false
    init(_ preview:PreviewState? = nil) {
        demo = preview != nil
        if let preview {
            if preview == .failed { error = true }
            else if preview != .loading {
                if preview != .empty { box = .sample }
                ready = true
            }
        } else { load() }
    }
    func load() {
        error = false
        Task { @MainActor in
            do {
                if let data = try await DM.dataGet("cards.json") { box = try JSONDecoder().decode(Box.self,from:data) }
                ready = true
            } catch { self.error = true }
        }
    }
    func save() {
        dirty = true
        guard !saving else { return }
        saving = true
        Task { @MainActor in
            while dirty {
                dirty = false
                do {
                    try await DM.dataSet("cards.json",JSONEncoder().encode(box))
                    error = false
                } catch { self.error = true }
            }
            saving = false
        }
    }
}
struct IndexCards: DockWidget {
    let id = "index-cards"
    let name = "Index Cards"
    let symbol = "rectangle.stack"
    var handlesGlyphTier: Bool { true }
    var tileWidth: TileWidth { .extraWide }
    var tileChrome: TileChrome { .fullBleed }
    var previewStates: [PreviewState] { [.empty,.loading,.failed] }
    var previewExamples: [String] { ["Actions"] }
    var popupSizing: PopupSizing {
        let size = CGSize(width:500,height:374)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    func tile(_ c:TileContext) -> some View { Face(c:c,m:c.isPreview ? Tin(c.previewState) : .shared) }
    func popup(_ c:PopupContext) -> some View { Desk(m:c.isPreview ? Tin(c.previewState) : .shared, back:c.previewExample == "Actions") }
}
let ink = Color(red:0.09,green:0.22,blue:0.23)
let teal = Color(red:0.04,green:0.39,blue:0.4)
let cream = Color(red:1,green:0.966,blue:0.87)
let gold = Color(red:1,green:0.76,blue:0.39)
let redLine = Color(red:0.86,green:0.31,blue:0.25)
let enamel = LinearGradient(colors:[teal.opacity(0.95),ink,teal],startPoint:.topLeading,endPoint:.bottomTrailing)
struct Face: View {
    let c: TileContext
    @ObservedObject var m: Tin
    var body: some View {
        let h = c.size.height
        let wide = c.size.width > 1.6*h
        let tiny = h < 36
        let card = m.box.current
        let label = m.error ? "Retry" : !m.ready ? "Loading" : card?.name ?? "Add card"
        let n = card?.open ?? 0
        let r = min(8,h*0.13)
        VStack(spacing:0) {
            HStack(spacing:2) {
                ForEach([gold,Color.mint,redLine],id:\.self) { color in
                    RoundedRectangle(cornerRadius:2).fill(color)
                }
            }.frame(height:h*0.12).padding(.horizontal,5)
            let horizontal = wide && h < 48
            let layout = horizontal ? AnyLayout(HStackLayout(spacing:0)) : AnyLayout(VStackLayout(spacing:0))
            let room = h - 6 - h*0.12
            let countSize = min(h*0.37, c.size.width / (horizontal && n >= 100 ? 8.5 : n >= 100 ? 3.5 : 2))
            layout {
                if wide || !tiny {
                    Text(horizontal && card == nil ? (m.error ? "Retry" : m.ready ? "Add" : "Wait") : label).lineLimit(1)
                        .font(.system(size:max(10,min(16,h*0.23)),weight:.bold,design:.serif))
                        .padding(.leading,10).padding(.trailing,3)
                        .frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.leading)
                        .frame(height:horizontal ? room : room*0.46)
                        .foregroundStyle(ink).background(cream)
                        .overlay(alignment:.leading) { redLine.frame(width:1).padding(.leading,5) }
                }
                HStack(spacing:3) {
                    if card != nil {
                        Text(n > 999 ? "999+" : String(n)).font(.system(size:max(10,countSize),weight:.bold,design:.rounded))
                        if (!tiny && !horizontal && (wide || n < 100)) || (!wide && h >= 29 && n < 10) {
                            Text("open").font(.system(size:max(10,h*0.18),weight:.medium))
                        }
                    } else if tiny && !wide {
                        Text(m.error ? "Help" : m.ready ? "Add" : "Wait").font(.system(size:10,weight:.bold))
                    } else {
                        Image(systemName:m.error ? "exclamationmark.circle" : m.ready ? "square.and.pencil" : "rectangle.stack").font(.system(size:max(10,h*0.25)))
                    }
                }.frame(maxWidth:.infinity,maxHeight:.infinity)
                .frame(width:horizontal ? max(23,c.size.width*0.31) : nil)
                .foregroundStyle(cream).background(teal.gradient)
            }.frame(height:room).clipShape(RoundedRectangle(cornerRadius:r*0.65))
            .overlay(RoundedRectangle(cornerRadius:r*0.65).strokeBorder(.white.opacity(0.35)))
        }.padding(2).background(enamel,in:RoundedRectangle(cornerRadius:r))
        .overlay(RoundedRectangle(cornerRadius:r).strokeBorder(c.isPopupOpen ? gold : .white.opacity(c.isHovered ? 0.95 : 0.27),lineWidth:c.isPopupOpen ? 2 : 1))
        .padding(1).brightness(c.isPressed ? -0.16 : c.isHovered ? 0.09 : 0)
        .scaleEffect(c.isPressed ? 0.94 : 1)
        .tileValue("\(label), \(n) open actions")
    }
}
