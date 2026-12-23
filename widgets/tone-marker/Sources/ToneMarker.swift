import DockMagicKit
import SwiftUI
import AVFoundation

struct ToneMarker: DockWidget {
    let id = "tone-marker"
    let name = "Tone Marker"
    let symbol = "pencil.line"
    var tileWidth: TileWidth { .extraWide }
    var tileChrome: TileChrome { .fullBleed }
    var handlesGlyphTier: Bool { true }
    var popupSizing: PopupSizing {
        let size = CGSize(width:448,height:490)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    var previewStates: [PreviewState] { [.empty,.loading,.failed] }
    var previewExamples: [String] { ["Practice","Invalid","Long phrase"] }
    func tile(_ c: TileContext) -> some View { Face(c:c, model:Book.model(c.isPreview,c.previewState,c.previewExample)) }
    func popup(_ c: PopupContext) -> some View { Sheet(c:c, model:Book.model(c.isPreview,c.previewState,c.previewExample)) }
}
final class Book: ObservableObject {
    static let shared = Book()
    enum Phase { case loading, failed, ready, unsaved }
    @Published var phase = Phase.loading
    @Published var data = Notebook()
    private var writing = false
    private var pending = false
    static func model(_ preview:Bool,_ state:PreviewState?,_ example:String?) -> Book {
        guard preview else { return shared }
        let m = Book()
        m.phase = state == .loading ? .loading : state == .failed ? .failed : .ready
        if state != .empty {
            m.data.draft = example == "Long phrase" ? "wo3 xiang3 xue2 zhong1 wen2, ni3 ne5?" : "ni3 hao3, liu2!"
            m.data.mark()
            m.data.characters = example == "Long phrase" ? "我想学中文，你呢？" : "你好，刘！"
            if example == "Invalid" { m.data.draft = "ni3 hao8" }
        }
        return m
    }
    private var loading = false
    @MainActor func load() async {
        guard !loading else { return }
        loading = true
        defer { loading = false }
        phase = .loading
        do {
            data = try Notebook.read(try await DM.storageGet("tone-marker.book"))
            phase = .ready
        } catch { phase = .failed }
    }
    @MainActor func save() {
        pending = true
        guard !writing else { return }
        writing = true
        Task {
            while pending {
                pending = false
                do {
                    try await DM.storageSet("tone-marker.book",try data.encode())
                    if phase == .unsaved { phase = .ready }
                } catch { phase = .unsaved }
            }
            writing = false
        }
    }
    private let speaker = AVSpeechSynthesizer()
    static var voice: AVSpeechSynthesisVoice? {
        AVSpeechSynthesisVoice.speechVoices().first { ["zh-cn","zh-tw","zh-sg"].contains($0.language.lowercased()) }
    }
    func hear() {
        guard let voice = Self.voice else { return }
        speaker.stopSpeaking(at:.immediate)
        let line = AVSpeechUtterance(string:data.characters)
        line.voice = voice
        line.rate = 0.43
        speaker.speak(line)
    }
}
let ink = Color(red:0.13,green:0.115,blue:0.105)
let seal = Color(red:0.69,green:0.15,blue:0.10)
let paper = Color(red:1,green:0.967,blue:0.89)
struct GridPaper: View {
    var step: CGFloat
    var body: some View {
        Canvas { ctx,size in
            var grid = Path()
            for x in stride(from:step/2,through:size.width,by:step) {
                grid.move(to:.init(x:x,y:0))
                grid.addLine(to:.init(x:x,y:size.height))
            }
            for y in stride(from:step/2,through:size.height,by:step) {
                grid.move(to:.init(x:0,y:y))
                grid.addLine(to:.init(x:size.width,y:y))
            }
            ctx.stroke(grid,with:.color(seal.opacity(0.17)),lineWidth:0.7)
        }.background(paper)
    }
}
struct Brush: Shape {
    let tone:Int
    func path(in rect:CGRect) -> Path {
        var p = Path()
        for j in 0...121 {
            let t = CGFloat(j <= 60 ? j : 121-j)/60
            let y: CGFloat
            switch tone {
            case 1: y = 0.19 - t*0.04
            case 2: y = 0.77 - 0.65*t*t
            case 3: y = t < 0.42 ? 0.85 - 0.43*pow(1-t/0.42,2) : 0.85 - 0.74*pow((t-0.42)/0.58,1.55)
            case 4: y = 0.12 + 0.74*t
            default: y = 0.52
            }
            let w = min(rect.height*0.15,rect.width*0.062)
            let radius = w*(0.08 + pow(1-t,0.55)*(0.65+0.42*sin(t*5)+0.035*sin(t*43)))
            let x = tone == 0 ? 0.39+t*0.22 : t
            let point = CGPoint(x:x*rect.width,y:y*rect.height+(j<=60 ? radius : -radius))
            if j == 0 { p.move(to:point) } else { p.addLine(to:point) }
        }
        p.closeSubpath()
        return p
    }
}
struct Strokes: View {
    let items:[Syllable]
    var body: some View {
        HStack(spacing:4) {
            if items.isEmpty {
                ForEach(1...4,id:\.self) { i in Brush(tone:i).fill(seal) }
            } else {
                ForEach(items.indices,id:\.self) { i in
                    Brush(tone:items[i].spoken).fill(items[i].spoken == items[i].tone ? ink : seal)
                }
            }
        }
    }
}
struct Face: View {
    func excerpt(_ items:[Syllable],_ value:String,_ width:CGFloat,_ font:NSFont) -> (String,Int) {
        func fits(_ text:String) -> Bool {
            (text as NSString).size(withAttributes:[.font:font]).width <= width
        }
        guard let first = items.first else { return (fits(value) ? value : "Pinyin",0) }
        if items.count <= 6 && fits(value) { return (value,items.count) }
        var line = ""
        var count = 0
        for item in items.prefix(6) {
            let next = line + item.gap + item.written
            guard fits(next + "…") else { break }
            line = next
            count += 1
        }
        if count > 0 { return (line + "…",count) }
        if fits(first.written) { return (first.written,1) }
        return (String(Array(first.written)[first.target]),1)
    }
    let c:TileContext
    @ObservedObject var model:Book
    var body: some View {
        let h = c.size.height
        let full = c.tier == .full
        let small = c.tier == .glyph
        let phrase = Phrase(model.data.latest)
        let busy = model.phase == .loading || model.phase == .failed
        let items = busy ? [] : (phrase?.list ?? [])
        let value = busy ? (model.phase == .loading ? "Loading" : "Retry") : phrase?.written ?? (full ? "Add pinyin" : "Pinyin")
        let size = busy ? 11.0 : full ? min(32,h*0.35) : small ? 12 : 16
        let width = c.size.width-8
        let minimum: CGFloat = busy ? 10 : full ? 16 : small ? 11 : 13
        let base = NSFont.systemFont(ofSize:minimum,weight:.bold)
        let font = base.fontDescriptor.withDesign(.serif).flatMap { NSFont(descriptor:$0,size:minimum) } ?? base
        let visible = excerpt(items,value,width-4,font)
        let shown = visible.0
        let tiny = width < 37
        VStack(spacing:0) {
            if full {
                Text(width > 94 ? "TONE MARKER" : "PINYIN").font(.system(size:10,weight:.bold)).tracking(1).foregroundStyle(seal)
            }
            Strokes(items:Array(items.prefix(visible.1)))
                .frame(width:min(width*0.8,h*1.55),height:h*0.245)
            if tiny && items.isEmpty {
                Image(systemName:busy ? "clock" : "pencil").font(.system(size:11))
            } else {
                Text(shown).font(.system(size:size,weight:.bold,design:.serif))
                    .minimumScaleFactor(minimum/size).lineLimit(1)
                    .padding(.horizontal,2).background(paper)
            }
        }
        .foregroundStyle(ink).frame(width:width,height:h-6).padding(.horizontal,4).padding(.vertical,3)
        .background(GridPaper(step:h/3))
        .overlay(Color.black.opacity(c.isPressed ? 0.16 : 0))
        .clipShape(RoundedRectangle(cornerRadius:h*0.15))
        .overlay(RoundedRectangle(cornerRadius:h*0.15).strokeBorder(seal.opacity(c.isPopupOpen ? 1 : c.isHovered ? 0.7 : 0.26),lineWidth:c.isPopupOpen ? 3 : c.isHovered ? 2 : 1))
        .tileValue(value)
        .task { if !c.isPreview && model.phase == .loading { await model.load() } }
    }
}
