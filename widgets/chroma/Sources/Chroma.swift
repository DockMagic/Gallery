import DockMagicKit
import SwiftUI
import Combine

extension Pigment {
    var color: Color { Color(.sRGB,red:rgb[0],green:rgb[1],blue:rgb[2],opacity:alpha) }
    var ink: Color { mix(1,1-alpha).contrast(0) > 4.58 ? .black : .white }
}

struct ColorBook: Codable {
    var strip = ["#24213C","#6554D9","#FF735C","#FFCA76","#79D9BE"]
    var index = 1
    var saved = [String:[String]]()
    var current:String { strip[index] }
}

final class ChromaStore: ObservableObject {
    static let shared = ChromaStore()
    @Published var book = ColorBook()
    @Published var ready = false
    @Published var issue = ""
    private let sample:Bool
    private var subscription:AnyCancellable?
    private var pending: Task<Void,Never>?
    init(sample:Bool = false) {
        self.sample = sample
        if sample { ready = true; return }
        subscription = DM.tileActions.filter { $0.widget == "chroma" }.receive(on:RunLoop.main).sink { [weak self] event in
            guard let i = Int(event.action),let self,self.book.strip.indices.contains(i) else { return }
            self.edit { $0.index = i }
        }
        Task { @MainActor in
            do {
                if let raw = try await DM.storageGet("chroma.v1") {
                    book = try JSONDecoder().decode(ColorBook.self,from:Data(raw.utf8))
                }
                ready = true
            } catch { issue = "Couldn’t load palettes" }
        }
    }
    func edit(_ update:(inout ColorBook)->Void) {
        guard ready else { return }
        var next = book
        update(&next)
        guard let data = try? JSONEncoder().encode(next),data.count < 485000 else { issue = "Storage full"; return }
        book = next
        if sample { return }
        let previous = pending
        pending = Task { @MainActor in
            await previous?.value
            do { try await DM.storageSet("chroma.v1",String(decoding:data,as:UTF8.self)); issue = "" }
            catch { issue = "Changes not saved" }
        }
    }
}

struct Chroma: DockWidget {
    let id = "chroma"
    let name = "Chroma"
    let symbol = "paintpalette.fill"
    var tileWidth: TileWidth { .extraWide }
    var handlesGlyphTier:Bool { true }
    var popupSizing: PopupSizing { PopupSizing(preferred: CGSize(width: 416,height: 568), min: CGSize(width: 416,height: 568)) }
    func tile(_ c: TileContext) -> some View { ChromaTile(c:c,store:c.isPreview ? ChromaStore(sample:true) : .shared) }
    func popup(_ c: PopupContext) -> some View { ChromaPopup(store:c.isPreview ? ChromaStore(sample:true) : .shared) }
}

struct ChromaTile:View {
    let c:TileContext
    @ObservedObject var store:ChromaStore
    var body:some View {
        let book = store.book
        let glyph = c.tier == .glyph
        VStack(spacing:2) {
            HStack(spacing:0) {
                ForEach(book.strip.indices,id:\.self) { i in
                    let p = Pigment.parse(book.strip[i])!
                    let swatch = p.color.background(Color.white).overlay {
                        if book.index == i {
                            Circle().strokeBorder(p.ink,lineWidth:1.5).frame(width:min(glyph ? 4 : 8,c.size.width/CGFloat(book.strip.count)),height:glyph ? 4 : 8)
                        }
                    }
                    if glyph { swatch }
                    else { swatch.tileAction(String(i),label:"Select "+p.hex) }
                }
            }.clipShape(RoundedRectangle(cornerRadius:min(8,c.size.height*0.15)))
            if !glyph {
                Image(systemName:"chevron.up").font(.system(size:10,weight:.bold))
                    .frame(maxWidth:.infinity).frame(height:c.tier == .full ? 14 : 10)
            }
        }.tileValue(Pigment.parse(book.current)!.hex)
    }
}

struct ChromaPopup:View {
    @ObservedObject var store:ChromaStore
    @Environment(\.dmTheme) var theme
    @State private var draft:String?
    @State private var name = ""
    @State private var saving = false
    @State private var notice = ""
    var book:ColorBook { store.book }
    var input:String { draft ?? book.current }
    var parsed:Pigment? { Pigment.parse(input) }
    var paint:Pigment { parsed ?? Pigment.parse(book.current)! }
    func apply() {
        guard parsed != nil else { return }
        let value = input.trimmingCharacters(in:.whitespacesAndNewlines)
        store.edit { $0.strip[$0.index] = value }
        draft = nil
        notice = ""
    }
    func choose(_ i:Int) {
        draft = nil
        notice = ""
        store.edit { $0.index = i }
    }
    var body:some View {
        VStack(alignment:.leading,spacing:12) {
            header
            HStack(spacing:4) {
                ForEach(book.strip.indices,id:\.self) { i in
                    let p = i == book.index ? paint : Pigment.parse(book.strip[i])!
                    Button { choose(i) } label: {
                        p.color.background(Color.white).overlay {
                            if i == book.index { Image(systemName:"checkmark").font(.system(size:17,weight:.bold)).foregroundStyle(p.ink) }
                        }.clipShape(RoundedRectangle(cornerRadius:8))
                    }.help(p.hex)
                }
            }.frame(height:58)
            HStack {
                TextField("Hex, rgb() or oklch()",text:Binding(get:{input},set:{draft = $0; notice = ""}))
                    .textFieldStyle(.plain).font(.system(size:13,weight:.medium,design:.monospaced)).onSubmit { apply() }
                Button("Apply") { apply() }.disabled(parsed == nil || draft == nil).foregroundStyle(theme.accent)
            }.padding(10).background(theme.raised,in:RoundedRectangle(cornerRadius:8))
            HStack {
                Text(parsed == nil ? "Enter hex, rgb() or oklch()" : paint.clipped ? "Clipped to sRGB" : "Hex · RGB · OKLCH")
                    .foregroundStyle(parsed == nil || paint.clipped ? theme.warning : theme.secondaryText)
                Spacer()
                if parsed != nil { Text(paint.hex).monospaced().textSelection(.enabled) }
                if draft != nil { Button("Cancel") { draft = nil }.foregroundStyle(theme.accent) }
            }.font(.system(size:12,weight:.medium))
            Divider()
            HStack {
                Text("Tints & shades").font(DMDesign.popupTitle)
                Spacer()
                Text("sRGB mix · click to preview").font(DMDesign.popupCaption).foregroundStyle(theme.secondaryText)
            }
            VStack(spacing:4) {
                ramp("White",1)
                ramp("Black",0)
            }
            HStack {
                Text("Contrast").font(DMDesign.popupTitle)
                Spacer()
                Text("WCAG · normal text").foregroundStyle(theme.secondaryText).font(DMDesign.popupCaption)
            }
            HStack(spacing:8) {
                contrast(0)
                contrast(1)
            }
            Text("Color vision").font(DMDesign.popupTitle)
            HStack(spacing:8) {
                ForEach(0..<3,id:\.self) { i in
                    let sim = paint.simulate(i)
                    VStack(spacing:5) {
                        sim.color.background(Color.white).frame(height:38).clipShape(RoundedRectangle(cornerRadius:8))
                        Text(["Protanopia","Deuteranopia","Tritanopia"][i])
                        Text(sim.hex).monospaced().foregroundStyle(theme.secondaryText).textSelection(.enabled)
                    }.font(.system(size:12,weight:.medium))
                }
            }

        }.buttonStyle(.plain).foregroundStyle(theme.primaryText).padding(16)
        .overlay(alignment:.top) {
            if !store.issue.isEmpty {
                Text(store.issue).foregroundStyle(theme.warning).padding(8).background(theme.surface,in:Capsule()).allowsHitTesting(false)
            }
        }.disabled(!store.ready).onChange(of:book.index) { draft = nil }
    }
    @ViewBuilder var header:some View {
        HStack(spacing:12) {
            if saving {
                TextField("Palette name",text:$name).onSubmit { save() }
                Button("Cancel") { saving = false }
                Button(book.saved[key] == nil ? "Save" : "Replace") { save() }.foregroundStyle(theme.accent).disabled(key.isEmpty)
            } else {
                Text("Chroma").font(DMDesign.popupTitle)
                Button { store.edit { $0.strip.remove(at:$0.index); $0.index = min($0.index,$0.strip.count-1) }; draft = nil; notice = "" } label: {
                    Image(systemName:"minus.circle").frame(width:20,height:22)
                }.disabled(book.strip.count == 1).help("Remove selected color")
                Button { store.edit { $0.strip.append($0.current); $0.index = $0.strip.count-1 }; notice = "" } label: {
                    Image(systemName:"plus.circle").frame(width:20,height:22)
                }.disabled(book.strip.count >= 8).help("Duplicate color (up to 8)")
                Spacer()
                Text(notice).font(DMDesign.popupCaption)
                Menu("Palettes") {
                    if book.saved.isEmpty { Text("No saved palettes") }
                    ForEach(book.saved.keys.sorted(),id:\.self) { k in
                        Button(k) {
                            store.edit { $0.strip = $0.saved[k]!; $0.index = 0 }
                            draft = nil; notice = ""; name = k
                        }
                    }
                }.fixedSize()
                Button("Save") { saving = true; name = "" }.foregroundStyle(theme.accent).disabled(parsed == nil)
            }
        }.frame(height:24)
    }
    var key:String { String(name.trimmingCharacters(in:.whitespacesAndNewlines).prefix(64)) }
    func save() {
        guard !key.isEmpty, parsed != nil else { return }
        apply()
        store.edit { $0.saved[key] = $0.strip }
        saving = false
        notice = "Saved"
    }
    func ramp(_ label:String,_ target:Double) -> some View {
        HStack(spacing:0) {
            Text(label).font(DMDesign.popupCaption).foregroundStyle(theme.secondaryText).frame(width:48,alignment:.leading)
            HStack(spacing:0) {
                ForEach(1...5,id:\.self) { n in
                    let tint = paint.mix(target,Double(n)*0.15)
                    Button { draft = tint.hex } label: {
                        tint.color.background(Color.white).overlay {
                            Text("\(n*15)%").font(.system(size:11,weight:.semibold)).foregroundStyle(tint.ink)
                        }
                    }.help(tint.hex)
                }
            }.clipShape(RoundedRectangle(cornerRadius:8))
        }.frame(height:32)
    }
    func contrast(_ bg:Double) -> some View {
        let ratio = paint.contrast(bg)
        return HStack(spacing:10) {
            Text("Aa").font(.system(size:22,weight:.bold)).foregroundStyle(paint.color)
                .frame(width:48,height:50).background(bg == 0 ? Color.black : Color.white,in:RoundedRectangle(cornerRadius:8))
            VStack(alignment:.leading,spacing:4) {
                Text(String(format:"%.2f:1",ratio)).font(.system(size:17,weight:.semibold)).monospacedDigit()
                HStack(spacing:6) {
                    badge("AA",ratio >= 4.5)
                    badge("AAA",ratio >= 7)
                }
            }
            Spacer(minLength:0)
        }.padding(8).background(theme.raised,in:RoundedRectangle(cornerRadius:12))
    }
    func badge(_ label:String,_ pass:Bool) -> some View {
        let color = pass ? theme.positive : theme.critical
        return Text((pass ? "✓ " : "× ")+label).font(.system(size:11,weight:.semibold)).foregroundStyle(color)
            .padding(.horizontal,5).padding(.vertical,2).background(color.opacity(0.13),in:Capsule())
    }
}
