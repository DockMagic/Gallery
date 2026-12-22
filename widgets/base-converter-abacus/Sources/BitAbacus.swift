import DockMagicKit
import SwiftUI
import Combine

struct BitAbacus: DockWidget {
    let id = "bit-abacus"
    let name = "Bit Abacus"
    let symbol = "slider.vertical.3"
    var tileWidth: TileWidth { .wide }
    var tileChrome: TileChrome { .fullBleed }
    var handlesGlyphTier: Bool { true }
    var previewStates: [PreviewState] { [.empty,.loading] }
    var previewExamples: [String] { ["Signed 64", "8 bits", "32 bits"] }
    var popupSizing: PopupSizing {
        let size = CGSize(width: 568, height: 552)
        return PopupSizing(preferred: size, min: size, max: size)
    }
    func tile(_ c: TileContext) -> some View { AbacusTile(c: c) }
    func popup(_ c: PopupContext) -> some View { Panel(c: c) }
}

struct Word: Codable, Equatable {
    var raw: UInt64 = 0
    var width = 16
    var signed = false
    var mask: UInt64 { UInt64.max >> (64-width) }
    var negative: Bool { signed && bit(width-1) }
    var extended: UInt64 { negative ? raw | ~mask : raw }
    func bit(_ n: Int) -> Bool { raw & (1 << n) != 0 }
    mutating func resize(_ n: Int) {
        raw = extended
        width = n
        raw &= mask
    }
    mutating func shift(left: Bool) {
        if left { raw = (raw << 1) & mask }
        else { raw = (raw >> 1) | (negative ? 1 << (width-1) : 0) }
    }
    func string(_ base: Int) -> String {
        if base == 10 && signed { return String(Int64(bitPattern: extended)) }
        let digits = String(raw, radix: base, uppercase: true)
        let count = base == 2 ? width : base == 16 ? width/4 : 0
        return String(repeating: "0", count: max(0,count-digits.count)) + digits
    }
    func parse(_ input: String, _ base: Int) -> UInt64? {
        var s = input.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            .replacingOccurrences(of:"_",with:"").replacingOccurrences(of:" ",with:"")
        if let prefix = [2:"0b",8:"0o",16:"0x"][base], s.hasPrefix(prefix) { s.removeFirst(2) }
        if signed && base == 10 {
            guard let v = Int64(s), v >= -Int64(mask >> 1)-1, v <= Int64(mask >> 1) else { return nil }
            return UInt64(bitPattern:v) & mask
        }
        guard let v = UInt64(s, radix:base), v <= mask else { return nil }
        return v
    }
    var saved: String { (try? String(decoding: JSONEncoder().encode(self), as: UTF8.self)) ?? "" }
    static func restore(_ s: String) -> Word {
        guard let v = try? JSONDecoder().decode(Word.self, from: Data(s.utf8)),
              [8,16,32,64].contains(v.width), v.raw <= v.mask else { return Word() }
        return v
    }
    static func sample(_ name: String?, _ state: PreviewState?) -> Word {
        if state == .empty || state == .loading { return Word() }
        switch name {
        case "Signed 64": return Word(raw:0xDA15_FF32_B65C_82A7,width:64,signed:true)
        case "8 bits": return Word(raw:0xA5,width:8)
        case "32 bits": return Word(raw:0xCAFE_BABE,width:32)
        default: return Word(raw:0xA53C)
        }
    }
}

@MainActor final class Register: ObservableObject {
    static let shared = Register()
    @Published var word = Word()
    @Published var ready = false
    @Published var warning = ""
    private var loading = false
    private var pending: String?
    private var writing = false
    func load() async {
        guard !ready && !loading else { return }
        loading = true
        defer { loading = false }
        do {
            word = Word.restore(try await DM.storageGet("word") ?? "")
            ready = true
        } catch { warning = "Couldn’t load the saved value." }
    }
    func set(_ next: Word) {
        guard ready, next != word else { return }
        word = next
        pending = next.saved
        guard !writing else { return }
        writing = true
        Task {
            while let s = pending {
                pending = nil
                do { try await DM.storageSet("word",s); warning = "" }
                catch { warning = "Value not saved." }
            }
            writing = false
        }
    }
}

private let cream = Color(red:1,green:0.93,blue:0.77)
private let gold = Color(red:1,green:0.77,blue:0.48)
private let ink = Color(red:0.105,green:0.049,blue:0.043)
private struct Lacquer: View {
    var body: some View {
        LinearGradient(colors:[Color(red:0.88,green:0.23,blue:0.12),
            Color(red:0.57,green:0.057,blue:0.034),Color(red:0.32,green:0.025,blue:0.018),
            Color(red:0.69,green:0.105,blue:0.055)],startPoint:.topLeading,endPoint:.bottomTrailing)
        .overlay {
            Canvas { ctx,size in
                for i in 0...Int(size.height/2) {
                    let y = CGFloat(i)*2.1
                    var path = Path()
                    path.move(to:CGPoint(x:0,y:y))
                    path.addCurve(to:CGPoint(x:size.width,y:y+3*sin(y/14)),
                        control1:CGPoint(x:size.width*0.38,y:y+6*cos(y/8)),
                        control2:CGPoint(x:size.width*0.72,y:y-8*sin(y/11)))
                    ctx.stroke(path,with:.color((i%2 == 0 ? Color.black : cream).opacity(0.065)),lineWidth:0.8)
                }
            }.clipped().mask(LinearGradient(colors:[.clear,.clear,.white],startPoint:.top,endPoint:.bottom))
        }
    }
}

private struct Rod: View {
    let on: Bool
    @Environment(\.accessibilityReduceMotion) var reduce
    var body: some View {
        GeometryReader { g in
            let h = g.size.height
            let w = min(g.size.width,h*0.78,42)
            let b = min(w*0.82,h*0.54)
            ZStack {
                Capsule().fill(LinearGradient(colors:[.brown,gold,.brown],startPoint:.leading,endPoint:.trailing))
                    .frame(width:min(3,w*0.2))
                RoundedRectangle(cornerRadius:b*0.46)
                    .fill(LinearGradient(colors:on ? [.white,cream,Color(red:0.78,green:0.57,blue:0.34)] :
                        [Color(white:0.37),Color(white:0.085),.black,Color(white:0.16)],startPoint:.top,endPoint:.bottom))
                    .overlay(RoundedRectangle(cornerRadius:b*0.46).strokeBorder(.white.opacity(0.28),lineWidth:0.6))
                    .frame(width:w,height:b)
                    .shadow(color:.black.opacity(0.65),radius:w*0.08,y:w*0.09)
                    .offset(y:(on ? -1 : 1)*(h-b)/2)
                    .animation(reduce ? nil : .spring(response:0.26,dampingFraction:0.79),value:on)
            }.frame(width:g.size.width,height:h)
        }
    }
}

private struct AbacusTile: View {
    let c: TileContext
    @ObservedObject var model = Register.shared
    var body: some View {
        let word = c.isPreview ? Word.sample(c.previewExample,c.previewState) : model.word
        let w = c.size.width
        let h = c.size.height
        let hex = word.string(16)
        let capacity = max(4,Int((w-10)/6.5))
        let rows = hex.count > capacity && h >= 39 ? 2 : 1
        let limit = capacity*rows
        let shown = hex.count <= limit ? hex : String(hex.prefix(max(1,limit-4))) + "…" + hex.suffix(limit == 4 ? 1 : 2)
        let half = (shown.count+rows-1)/rows
        let font = max(10,min((w-10)/CGFloat(half)/0.64,h*(rows == 2 ? 0.265 : 0.41)))
        let radius = min(13,h*0.21)
        VStack(spacing:h*0.03) {
            VStack(spacing:0) {
                Text(String(shown.prefix(half)))
                if rows == 2 { Text(String(shown.dropFirst(half))) }
            }.font(.system(size:font,weight:.bold,design:.monospaced)).foregroundStyle(cream)
            HStack(spacing:1) {
                ForEach(0..<8,id:\.self) { i in Rod(on:word.bit(7-i)) }
            }.frame(width:min(w-10,h*1.55),height:h*(rows == 2 ? 0.18 : 0.255))
        }
        .frame(width:w-2,height:h-2)
        .background(Lacquer().brightness(c.isPressed ? -0.16 : c.isHovered ? 0.13 : 0))
        .clipShape(RoundedRectangle(cornerRadius:radius))
        .overlay(RoundedRectangle(cornerRadius:radius).strokeBorder(gold.opacity(c.isPopupOpen ? 1 : 0.48),lineWidth:c.isPopupOpen ? 2 : 0.8))
        .scaleEffect(c.isPressed ? 0.94 : 1)
        .tileValue("Hexadecimal " + hex)
        .task { if !c.isPreview { await model.load() } }
    }
}

private struct Panel: View {
    let c: PopupContext
    @ObservedObject var model = Register.shared
    @FocusState var focus: Int?
    @State var editing: Int?
    @State var draft = ""
    var word: Word { c.isPreview ? Word.sample(c.previewExample,c.previewState) : model.word }
    var error: Bool {
        guard let base = editing else { return false }
        return word.parse(draft,base) == nil
    }
    func change(_ action: (inout Word)->Void) {
        focus = nil
        editing = nil
        var next = word
        action(&next)
        model.set(next)
    }
    func key(_ title: String, selected: Bool = false, action: @escaping ()->Void) -> some View {
        Button(action:action) {
            Text(title).font(.system(size:13,weight:.semibold))
                .frame(maxWidth:.infinity,minHeight:30)
                .foregroundStyle(selected ? ink : cream)
                .background(selected ? cream : ink.opacity(0.65),in:RoundedRectangle(cornerRadius:7))
                .overlay(RoundedRectangle(cornerRadius:7).strokeBorder(gold.opacity(0.35)))
                .contentShape(Rectangle())
        }.buttonStyle(.plain)
    }
    func field(_ title: String,_ base: Int) -> some View {
        HStack(spacing:6) {
            Text(title).font(.system(size:13,weight:.medium)).foregroundStyle(gold).frame(width:86,alignment:.leading)
            TextField(title,text:Binding(get:{ editing == base ? draft : word.string(base) },set:{ value in
                editing = base
                draft = value
                if let n = word.parse(value,base) {
                    var next = word
                    next.raw = n
                    model.set(next)
                }
            })).textFieldStyle(.plain).focused($focus,equals:base)
                .font(.system(size:base == 2 && word.width == 64 ? 10.5 : base == 10 ? 23 : 16,weight:.semibold,design:.monospaced))
                .foregroundStyle(error && editing == base ? Color.orange : cream)
                .multilineTextAlignment(.trailing)
                .onSubmit { if !error { focus = nil } }
        }.frame(height:32)
    }
    func bank(_ byte: Int) -> some View {
        HStack(spacing:2) {
            ForEach(0..<8,id:\.self) { i in
                let bit = byte*8 + 7-i
                Button { change { $0.raw ^= 1 << bit } } label: {
                    VStack(spacing:3) {
                        Rod(on:word.bit(bit))
                        Text(String(bit)).font(.system(size:11,weight:.semibold,design:.monospaced))
                            .foregroundStyle(word.bit(bit) ? cream : gold.opacity(0.82))
                    }.contentShape(Rectangle())
                }.buttonStyle(.plain)
                .accessibilityLabel("Bit \(bit)").accessibilityValue(word.bit(bit) ? "1" : "0")
                .help("Flip bit \(bit) · \(word.bit(bit) ? 1 : 0)")
            }
        }.padding(.horizontal,9).padding(.vertical,6)
        .background(LinearGradient(colors:[ink,Color(red:0.39,green:0.15,blue:0.075),ink],startPoint:.top,endPoint:.bottom),in:RoundedRectangle(cornerRadius:9))
        .overlay(RoundedRectangle(cornerRadius:9).strokeBorder(gold.opacity(0.46)))
    }
    var body: some View {
        VStack(spacing:10) {
            HStack {
                Text("Bit Abacus").font(.system(size:20,weight:.bold,design:.serif))
                Spacer()
                Text("Ivory = 1     Black = 0").font(.system(size:13,weight:.medium))
            }
            HStack(spacing:5) {
                ForEach([8,16,32,64],id:\.self) { n in
                    key("\(n) bits",selected:word.width == n) { change { $0.resize(n) } }
                }
                Spacer().frame(width:8)
                key("Signed",selected:word.signed) { change { $0.signed = true } }
                key("Unsigned",selected:!word.signed) { change { $0.signed = false } }
            }
            VStack(spacing:6) {
                ForEach(0..<max(1,word.width/16),id:\.self) { row in
                    HStack(spacing:9) {
                        let top = word.width/8-1-row*2
                        bank(top)
                        if top > 0 { bank(top-1) }
                    }
                }
            }
            HStack(spacing:8) {
                key("←  Shift left") { change { $0.shift(left:true) } }
                key("Shift right  →") { change { $0.shift(left:false) } }
                key("Invert") { change { $0.raw ^= $0.mask } }
                key("Clear") { change { $0.raw = 0 } }
            }
            VStack(spacing:1) {
                field("Decimal",10)
                field("Hexadecimal",16)
                field("Octal",8)
                field("Binary",2)
            }.padding(.horizontal,12).padding(.vertical,6)
                .background(ink,in:RoundedRectangle(cornerRadius:10))
                .overlay(RoundedRectangle(cornerRadius:10).strokeBorder(gold.opacity(0.55)))
            Text(error ? "Invalid base \(editing ?? 10) value for \(word.width) bits. Beads show the last valid value." :
                    !model.warning.isEmpty ? model.warning :
                    (!c.isPreview && !model.ready || c.previewState == .loading) ? "Loading saved bits…" :
                    "Edit any number or click a bead to flip its bit.")
                .font(.system(size:12,weight:.medium))
        }
        .padding(18).foregroundStyle(cream)
        .background(Lacquer())
        .disabled(!c.isPreview && !model.ready)
        .onChange(of:focus) { _,new in if editing != new { editing = nil } }
        .task { if !c.isPreview { await model.load() } }
    }
}
