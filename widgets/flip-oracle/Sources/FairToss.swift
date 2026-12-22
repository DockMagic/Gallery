import DockMagicKit
import SwiftUI
import Combine

struct FairToss: DockWidget {
    let id = "fair-toss"
    let name = "Fair Toss"
    let symbol = "sun.max"
    var tileWidth: TileWidth { .wide }
    var tileChrome: TileChrome { .fullBleed }
    var handlesGlyphTier: Bool { true }
    var previewExamples: [String] { ["Tides","Long"] }
    var previewStates: [PreviewState] { [.empty, .loading] }
    var popupSizing: PopupSizing {
        let size = CGSize(width: 376, height: 456)
        return PopupSizing(preferred: size, min: size, max: size)
    }
    func tile(_ c: TileContext) -> some View { FairTossTile(c: c) }
    func popup(_ c: PopupContext) -> some View { FairTossPopup(c: c) }
}

struct Ledger: Codable, Equatable {
    var first = "Heads"
    var second = "Tails"
    var design = 0
    var rolls = [Bool]()
    var side: Bool { rolls.last ?? false }
    var streak: Int { rolls.reversed().prefix { $0 == side }.count }
    func label(_ b: Bool) -> String {
        let s = (b ? second : first).trimmingCharacters(in: .whitespacesAndNewlines)
        return s.isEmpty ? (b ? "Tails" : "Heads") : s
    }
    static func clean(_ s: String) -> String {
        String(s.filter { !$0.isNewline }.prefix(12))
    }
    static func decode(_ s: String) throws -> Ledger {
        var r = try JSONDecoder().decode(Self.self, from: Data(s.utf8))
        if !(0...2).contains(r.design) { r.design = 0 }
        r.first = clean(r.first)
        r.second = clean(r.second)
        r.rolls = Array(r.rolls.suffix(4096))
        return r
    }
    mutating func record(_ b: Bool) {
        rolls.append(b)
        if rolls.count > 4096 { rolls.removeFirst() }
    }
    static func example(_ name: String?) -> Ledger {
        if name == "Tides" { return Ledger(design:1,rolls:[false,true]) }
        if name == "Long" { return Ledger(first:"Watermelons",design:2,rolls:[true,false]) }
        return sample
    }
    static let sample = Ledger(first:"Pizza", second:"Salad", rolls:[true,false,true,false,false,false])
}

@MainActor final class TossModel: ObservableObject {
    static let shared = TossModel()
    @Published var book = Ledger() { didSet { save() } }
    @Published var ready = false
    @Published var error = false
    @Published var launch: Date?
    private var pending: Task<Void,Never>?
    private var actions: AnyCancellable?
    init() {
        actions = DM.tileActions.filter { $0.widget == "fair-toss" && $0.action == "flip" }
            .receive(on: DispatchQueue.main).sink { [weak self] _ in self?.flip() }
        load()
    }
    func load() {
        error = false
        Task {
            do {
                if let raw = try await DM.storageGet("fair-toss") { book = try Ledger.decode(raw) }
                ready = true
            } catch { self.error = true }
        }
    }
    func save() {
        guard ready, let data = try? JSONEncoder().encode(book) else { return }
        let previous = pending
        pending = Task {
            await previous?.value
            do {
                try await DM.storageSet("fair-toss", String(decoding:data, as: UTF8.self))
                self.error = false
            } catch { self.error = true }
        }
    }
    func flip() {
        guard ready, launch == nil else { return }
        book.record(Bool.random())
        launch = Date()
        Task {
            try? await Task.sleep(for: .milliseconds(1360))
            launch = nil
        }
    }
}

struct Flight {
    var tilt = 0.0, lift = 0.0, sway = 0.0, glint = 0.0
    init(_ t: Double, change: Bool) {
        guard t >= 0, t < 1.36 else { return }
        if t < 0.88 {
            let u = t / 0.88
            tilt = (change ? 7 : 6) * .pi * (1-u) * (1-0.13*u)
            lift = 4*u*(1-u)
            sway = 9*sin(u * .pi * 2)
            glint = sin(tilt)
        } else {
            let v = (t-0.88)/0.48
            let wave = sin(6 * .pi * v) * (1-v)*(1-v)
            tilt = -0.85 * wave
            lift = abs(wave)*0.26
            sway = wave*7
            glint = wave
        }
    }
}

let gold = Color(red:1, green:0.79, blue:0.49)
let velvet = RadialGradient(colors:[Color(red:0.105,green:0.19,blue:0.31),Color(red:0.025,green:0.05,blue:0.115)],center:.topLeading,startRadius:0,endRadius:370)
let designs = ["Celestial","Tides","Grove"]

struct FairTossTile: View {
    let c: TileContext
    @ObservedObject var model = TossModel.shared
    var body: some View {
        let b = c.isPreview ? (c.previewState == .empty || c.previewState == .loading ? Ledger() : Ledger.example(c.previewExample)) : model.book
        let w = c.size.width, h = c.size.height
        let glyph = c.tier == .glyph
        let stack = !glyph && w < h*1.58 && h >= 38
        let tight = w < 60 && !stack
        let d = tight && !glyph ? 20 : glyph ? min(w,h)*0.86 : stack ? max(20,h*0.55) : min(h*0.85,w*0.44)
        let moving = !c.isPreview && model.launch != nil
        let word = moving ? "Flip" : b.rolls.isEmpty ? "Toss" : b.label(b.side)
        let font = max(c.tier == .full ? 17.0 : 13.0, min(26,h*0.29))
        ZStack {
            Velvet().clipShape(RoundedRectangle(cornerRadius:min(w,h)*0.23))
                .overlay { RoundedRectangle(cornerRadius:min(w,h)*0.23).strokeBorder(gold.opacity(c.isPopupOpen ? 1 : c.isHovered ? 0.7 : 0.25),lineWidth:c.isPopupOpen ? 2 : 1) }
            let coin = FlyingCoin(book:b, launch:c.isPreview ? nil : model.launch, diameter:d)
                .brightness(c.isHovered ? 0.09 : 0)
                .scaleEffect(c.isPressed ? 0.88 : 1)
            if glyph { coin }
            else {
                let button = coin.tileAction("flip",label:"Toss coin")
                let room = stack ? w-8 : w-d-(tight ? 6 : 10)
                let useNarrow = (word as NSString).size(withAttributes:[.font:NSFont.boldSystemFont(ofSize:11)]).width > room
                let narrow = NSFont(name:"HelveticaNeue-CondensedBold",size:10) ?? NSFont.boldSystemFont(ofSize:10)
                let fits = (word as NSString).size(withAttributes:[.font:narrow]).width <= room
                let title = Group {
                    if fits {
                        Text(word).font(useNarrow ? .custom(narrow.fontName,size:font) : .system(size:font,weight:.bold,design:.serif))
                            .lineLimit(1).minimumScaleFactor(10/font)
                    } else if !stack && h >= 34 && room >= 37 && (word as NSString).size(withAttributes:[.font:narrow]).width < room*1.8 {
                        Text(word).font(.custom(narrow.fontName,size:10)).lineLimit(2).multilineTextAlignment(.center)
                    } else {
                        Image(systemName:"chevron.down").font(.system(size:12,weight:.bold)).frame(height:font)
                    }
                }.foregroundStyle(gold)
                if stack {
                    VStack(spacing:0) { button; title.frame(height:font*1.2) }.padding(.horizontal,4)
                } else {
                    HStack(spacing:tight ? 0 : 2) { button; title.frame(maxWidth:.infinity) }.padding(.leading,tight ? 2 : 4).padding(.trailing,4)
                }
            }
        }
        .frame(width:w,height:h)
        .tileValue(word)
    }
}
