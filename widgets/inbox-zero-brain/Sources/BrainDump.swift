import DockMagicKit
import SwiftUI
import Combine

struct BrainDump: DockWidget {
    let id = "brain-dump"
    let name = "Brain Dump"
    let symbol = "bubbles.and.sparkles"
    var handlesGlyphTier: Bool { true }
    var tileChrome: TileChrome { .fullBleed }
    var tileWidth: TileWidth { .wide }
    var popupSizing: PopupSizing {
        let size = CGSize(width: 456, height: 472)
        return PopupSizing(preferred: size, min: size, max: size)
    }
    var previewStates: [PreviewState] { [.empty, .loading, .failed] }
    var previewExamples: [String] { ["Tasks", "Kept", "Selected"] }
    func tile(_ c: TileContext) -> some View { BrainTile(c: c) }
    func popup(_ c: PopupContext) -> some View { Pool(c: c) }
}

enum Place: String, Codable, CaseIterable { case bubbles = "Bubbles", kept = "Kept", tasks = "Tasks" }
struct Thought: Codable, Identifiable {
    var id = UUID()
    var text: String
    var place = Place.bubbles
}
struct Journal: Codable {
    var draft = ""
    var items = [Thought]()
    var waiting: [Thought] { items.filter { $0.place == .bubbles } }
    mutating func add() {
        let clean = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else { return }
        items.insert(Thought(text: clean), at: 0)
        draft = ""
    }
    mutating func move(_ id: UUID, to place: Place?) {
        guard let i = items.firstIndex(where: { $0.id == id }) else { return }
        var entry = items.remove(at:i)
        if let place { entry.place = place; items.insert(entry, at:0) }
    }
    func encoded() throws -> String { String(decoding: try JSONEncoder().encode(self), as: UTF8.self) }
    static func read(_ value: String?) throws -> Self {
        guard let value else { return Journal() }
        return try JSONDecoder().decode(Self.self, from: Data(value.utf8))
    }
    static let sample = Journal(items: [
        Thought(text:"Try cyanotype printing"), Thought(text:"Sunday picnic"),
        Thought(text:"Sketch a reading nook"), Thought(text:"Learn tide patterns"),
        Thought(text:"Rainy day playlist"), Thought(text:"Pick up library books",place:.tasks),
        Thought(text:"Water the herbs",place:.tasks), Thought(text:"Tiny balcony garden",place:.kept)
    ])
}
enum Phase { case loading, ready, failed }
@MainActor final class Notebook: ObservableObject {
    static let shared = Notebook()
    @Published var journal = Journal()
    @Published var phase = Phase.loading
    @Published var warning = ""
    private let key = "brain-dump-v1"
    private var writing = false
    private var pending: String?
    private init() { Task { await load() } }
    func load() async {
        phase = .loading
        do {
            journal = try Journal.read(try await DM.storageGet(key))
            phase = .ready
        } catch { phase = .failed }
    }
    func update(_ edit: (inout Journal) -> Void) {
        guard phase == .ready else { return }
        var next = journal
        edit(&next)
        guard let raw = try? next.encoded(), raw.utf8.count <= 480000 else {
            warning = "Storage full. Remove an item first."
            return
        }
        journal = next
        warning = ""
        pending = raw
        save()
    }
    func save() {
        guard !writing else { return }
        writing = true
        Task {
            while let raw = pending {
                pending = nil
                do { try await DM.storageSet(key, raw); warning = "" }
                catch {
                    if pending == nil { pending = raw; warning = "Unsaved. Click to retry."; break }
                }
            }
            writing = false
        }
    }
}
let ink = Color(red:0.035,green:0.21,blue:0.34)
let deep = Color(red:0.02,green:0.36,blue:0.53)
let blue = Color(red:0.28,green:0.76,blue:0.94)
let foam = Color(red:0.89,green:0.99,blue:1)

struct Pearl: View {
    var tint = blue
    var body: some View {
        GeometryReader { g in
            let d = min(g.size.width,g.size.height)
            Circle()
                .fill(RadialGradient(colors:[.white.opacity(0.94),foam.opacity(0.9),tint.opacity(0.68),.white.opacity(0.95)],center:.init(x:0.5,y:0.46),startRadius:d*0.23,endRadius:d*0.51))
                .overlay(Circle().strokeBorder(.white.opacity(0.9),lineWidth:max(1,d*0.013)))
                .overlay(Circle().trim(from:0.57,to:0.68).stroke(.white,style:StrokeStyle(lineWidth:d*0.047,lineCap:.round)).padding(d*0.082))
                .overlay(Circle().trim(from:0.07,to:0.16).stroke(.white.opacity(0.8),style:StrokeStyle(lineWidth:d*0.027,lineCap:.round)).padding(d*0.07))
                .shadow(color:deep.opacity(0.19),radius:d*0.055,y:d*0.055)
        }.aspectRatio(1,contentMode:.fit)
    }
}
struct Cluster: View {
    var body: some View {
        GeometryReader { g in
            let d = g.size.width
            Pearl().frame(width:d*0.69,height:d*0.69).position(x:d*0.36,y:d*0.63)
            Pearl(tint:.mint).frame(width:d*0.4,height:d*0.4).position(x:d*0.76,y:d*0.23)
            Circle().fill(.white).frame(width:d*0.14).position(x:d*0.25,y:d*0.13)
        }.aspectRatio(1,contentMode:.fit)
    }
}
struct BrainTile: View {
    let c: TileContext
    @ObservedObject var book = Notebook.shared
    var body: some View {
        let w = c.size.width, h = c.size.height
        let full = c.tier == .full
        let phase: Phase = c.isPreview ? (c.previewState == .loading ? .loading : c.previewState == .failed ? .failed : .ready) : book.phase
        let count = c.isPreview ? (c.previewState == .empty ? 0 : 5) : book.journal.waiting.count
        let label = phase == .loading ? "Loading" : phase == .failed ? "Retry" : count == 1 ? "Bubble" : "Bubbles"
        let showLabel = full || (c.tier == .compact && w >= 51 && h >= 36)
        let digits = String(count).count
        let art = w >= (showLabel ? 88 : 46) && digits <= 2
        let artSize = min(h*0.67,w*0.32)
        let numberWidth = w - 11 - (art ? artSize + 3 : 0)
        let numberSize = max(11,min(h*(showLabel ? (full ? 0.51 : 0.45) : 0.63),numberWidth/(CGFloat(digits)*0.68)))
        let shape = RoundedRectangle(cornerRadius:min(w,h)*0.24,style:.continuous)
        HStack(spacing:3) {
            if art { Cluster().frame(width:artSize) }
            VStack(spacing:full ? -1 : -3) {
                if phase == .ready {
                    Text(String(count)).font(.system(size:numberSize,weight:.bold,design:.rounded))
                } else {
                    Image(systemName:phase == .loading ? "hourglass" : "exclamationmark.circle").font(.system(size:h*(full ? 0.44 : 0.38),weight:.medium))
                }
                if showLabel { Text(label).font(.system(size:full ? 12 : 11,weight:.semibold,design:.rounded)).foregroundStyle(deep) }
            }
        }.padding(4).frame(width:w-2,height:h-2)
        .background(LinearGradient(colors:[foam,c.isHovered ? blue : Color(red:0.65,green:0.88,blue:0.99),Color(red:0.61,green:0.94,blue:0.95)],startPoint:.topLeading,endPoint:.bottomTrailing),in:shape)
        .overlay(shape.strokeBorder(c.isPopupOpen ? deep : .white.opacity(0.8),lineWidth:c.isPopupOpen ? 2.5 : 1))
        .foregroundStyle(ink).scaleEffect(c.isPressed ? 0.91 : 1)
        .frame(width:w,height:h).tileValue(phase == .ready ? "\(count) \(label)" : label)
    }
}
