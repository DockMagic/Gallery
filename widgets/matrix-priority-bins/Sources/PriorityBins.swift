import DockMagicKit
import SwiftUI
import Combine

struct PriorityBins: DockWidget {
    let id = "priority-bins"
    let name = "Priority Bins"
    let symbol = "tray.2"
    var tileWidth: TileWidth { .wide }
    var tileChrome: TileChrome { .fullBleed }
    var handlesGlyphTier: Bool { true }
    var previewStates: [PreviewState] { [.empty,.loading,.failed] }
    var popupSizing: PopupSizing {
        let size = CGSize(width:560,height:550)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    func tile(_ c: TileContext) -> some View { BinTile(c:c) }
    func popup(_ c: PopupContext) -> some View { Desk(c:c) }
}

struct Slip: Codable, Identifiable, Equatable {
    var id = UUID()
    var title: String
    var bin: Int
}
struct Files: Codable, Equatable {
    var draft = ""
    var slips = [Slip]()
    var last: Slip?
    static let sample = Files(slips:[
        Slip(title:"Order envelopes",bin:4),Slip(title:"Send final proof",bin:0),
        Slip(title:"Pay invoice",bin:0),Slip(title:"Sketch new cover",bin:1),
        Slip(title:"Book studio",bin:2),Slip(title:"Sort old drafts",bin:3)],last:Slip(title:"File receipt",bin:0))
    func items(_ bin:Int) -> [Slip] { slips.filter{$0.bin == bin} }
    var clean:String { draft.trimmingCharacters(in:.whitespacesAndNewlines) }
    mutating func add() {
        guard !clean.isEmpty, slips.count < 300 else { return }
        slips.insert(Slip(title:clean,bin:4),at:0)
        draft = ""
    }
    mutating func move(_ key:String, to bin:Int) -> Bool {
        guard (0...4).contains(bin), let i = slips.firstIndex(where:{$0.id.uuidString == key}) else {return false}
        var s = slips.remove(at:i)
        s.bin = bin
        slips.insert(s,at:0)
        return true
    }
    mutating func finish(_ s:Slip) {
        if let i = slips.firstIndex(where:{$0.id == s.id}) { last = slips.remove(at:i) }
    }
    mutating func undo() {
        if let last, slips.count < 300 { slips.insert(last,at:0); self.last = nil }
    }
    func encode() throws -> String { String(decoding:try JSONEncoder().encode(self),as:UTF8.self) }
    static func read(_ value:String?) throws -> Files {
        guard let value else {return Files()}
        return try JSONDecoder().decode(Files.self,from:Data(value.utf8))
    }
}
enum Phase {case ready, loading, failed}
final class Cabinet: ObservableObject {
    static let shared = Cabinet()
    @Published var files = Files() { didSet { if phase == .ready { save() } } }
    @Published var phase = Phase.loading
    @Published var unsaved = false
    private var saving = false
    init(){ Task { await load() } }
    @MainActor func load() async {
        phase = .loading
        do {
            files = try Files.read(try await DM.storageGet("priority.files"))
            phase = .ready
        } catch { phase = .failed }
    }
    func save() {
        guard !saving else {return}
        saving = true
        Task { @MainActor in
            defer { saving = false }
            while true {
                let copy = files
                do { try await DM.storageSet("priority.files",copy.encode()); unsaved = false }
                catch { unsaved = true }
                if files == copy {break}
            }
        }
    }
    func display(_ preview:Bool,_ state:PreviewState?) -> (Files,Phase) {
        guard preview else {return (files,phase)}
        switch state {
        case .empty: return (Files(),.ready)
        case .loading: return (Files(),.loading)
        case .failed: return (Files(),.failed)
        default:return (.sample,.ready)
        }
    }
}
func paint(_ hex:Int) -> Color {
    Color(red:Double(hex >> 16)/255,green:Double(hex >> 8 & 255)/255,blue:Double(hex & 255)/255)
}
let ink = paint(0x31291e), paper = paint(0xfff3cf)
let names = ["Do now","Plan","Hand off","Drop","Inbox"]
let shades = [0xe9a82e,0x909647,0x889247,0xd9982d]
func typed(_ size:CGFloat) -> Font { .custom("Courier-Bold",size:size) }

struct BinTile: View {
    let c:TileContext
    @ObservedObject var model = Cabinet.shared
    var body:some View {
        let (files,status) = model.display(c.isPreview,c.previewState)
        let n = files.items(0).count
        let w = c.size.width, h = c.size.height
        let show = w >= 76 && h >= 39
        let label = c.tier != .glyph && h >= 30
        let tight = h < 37
        let small = w < 60
        let number = status == .ready ? String(n) : status == .loading ? "••" : "!"
        let radius = min(11,min(h,w)*0.18)
        HStack(spacing:2) {
            VStack(spacing:0) {
                let point = min(h*(label ? (tight ? 0.44 : 0.48) : 0.59), (show ? w*0.5 : w-8) / (CGFloat(number.count)*0.68))
                Group {
                    if status == .loading {
                        Image(systemName:"hourglass").font(.system(size:point*0.84,weight:.bold))
                    } else {
                        Text(number).font(.system(size:point,weight:.black,design:.rounded))
                    }
                }.frame(height:point)
                if label {
                    Text(status == .ready ? (small ? "Now" : "Do now") : status == .loading ? "Wait" : "Retry")
                        .font(.system(size:min(14,max(10,w*0.108)),weight:.bold))
                        .frame(height:min(17,max(11,w*0.13)))
                }
            }.foregroundStyle(ink).frame(maxWidth:.infinity,maxHeight:.infinity)
            .background(paper,in:RoundedRectangle(cornerRadius:radius*0.65))
            if show {
                Grid(horizontalSpacing:2,verticalSpacing:2) {
                    ForEach(0..<2) { row in
                        GridRow {
                            ForEach(0..<2) { col in
                                mini(row*2+col,files)
                            }
                        }
                    }
                }.frame(width:w*0.36).padding(.trailing,1)
            }
        }.padding(tight ? 3 : 4).frame(width:w,height:h)
        .background(paint(c.isPopupOpen ? 0xb5622c : 0x595e30),in:RoundedRectangle(cornerRadius:radius))
        .brightness(c.isPressed ? -0.18 : c.isHovered ? 0.1 : 0)
        .scaleEffect(c.isPressed ? 0.94 : 1)
        .tileValue(status == .ready ? "\(n) to do now" : status == .loading ? "Loading tasks" : "Could not load tasks")
    }
    func mini(_ i:Int,_ files:Files) -> some View {
        GeometryReader { g in
            VStack(spacing:1) {
                Spacer(minLength:0)
                ForEach(0..<min(4,files.items(i).count),id:\.self) { _ in
                    Rectangle().fill(paper).frame(height:max(1,g.size.height*0.1)).padding(.horizontal,2)
                }
                RoundedRectangle(cornerRadius:2).fill(paint(shades[i])).frame(height:g.size.height*0.34)
            }.background(ink,in:RoundedRectangle(cornerRadius:3))
        }
    }
}
