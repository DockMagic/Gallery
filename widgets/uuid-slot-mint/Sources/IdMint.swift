import SwiftUI
import DockMagicKit
import Combine

enum Format: String, Codable, CaseIterable {
    case uuid = "UUID", short = "Short ID", hex = "Hex", words = "Words"
    var bounds: ClosedRange<Int> {
        switch self {
        case .uuid: 36...36
        case .words: 1...10
        default: 1...64
        }
    }
    static let vocabulary = "ash bay birch blue bolt brass brook clay coast coral crane dawn dune dusk elm fern fire flint fog frost gold grove gull haze hill ice iris jade lake leaf light lime lynx maple mist moon moss oak ocean olive opal ore pine plum pond rain reed ridge river rock rose ruby sand sea sky snow spark star steel stone sun tide vine wave wind wolf".split(separator:" ")
    func make(_ length: Int) -> String {
        if self == .uuid { return UUID().uuidString.lowercased() }
        let n = min(bounds.upperBound,max(1,length))
        if self == .words {
            return (0..<n).map { _ in String(Self.vocabulary.randomElement()!) }.joined(separator:"-")
        }
        let alphabet = Array(self == .hex ? "0123456789abcdef" : "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789")
        return String((0..<n).map { _ in alphabet.randomElement()! })
    }
}

struct Ledger: Codable, Equatable {
    var mode = Format.uuid
    var lengths = ["Short ID":8,"Hex":16,"Words":3]
    var count = 1
    var batches = [[String]]()
    var length: Int {
        get { min(mode.bounds.upperBound,max(mode.bounds.lowerBound,lengths[mode.rawValue] ?? 8)) }
        set { lengths[mode.rawValue] = newValue }
    }
    mutating func strike(quick: Bool) -> [String] {
        let values = quick ? [Format.uuid.make(36)] : (0..<min(50,max(1,count))).map { _ in mode.make(length) }
        batches.insert(values,at:0)
        batches = Array(batches.prefix(12))
        return values
    }
    func encode() throws -> String { String(decoding:try JSONEncoder().encode(self),as:UTF8.self) }
    static func read(_ data:String?) throws -> Ledger {
        guard let data else { return Ledger() }
        var l = try JSONDecoder().decode(Ledger.self,from:Data(data.utf8))
        l.count = min(50,max(1,l.count))
        l.batches = Array(l.batches.filter { !$0.isEmpty }.prefix(12))
        return l
    }
}

final class MintModel: ObservableObject {
    static let shared = MintModel()
    @Published var book = Ledger() { didSet { if ready && book != oldValue { save() } } }
    @Published var ready = false
    @Published var error = ""
    @Published var notice = ""
    @Published var start: Date?
    private var action: AnyCancellable?
    private var pending: Task<Void,Never>?
    private var serial = 0
    private let key = "id-mint.v1"
    init() {
        action = DM.tileActions.filter { $0.widget == "id-mint" && $0.action == "stamp" }
            .receive(on:RunLoop.main).sink { [weak self] _ in self?.mint(true) }
        Task { await load() }
    }
    @MainActor func load() async {
        error = ""
        do {
            book = try Ledger.read(try await DM.storageGet(key))
            ready = true
        } catch { self.error = "Couldn’t load recent IDs" }
    }
    func save() {
        let previous = pending, snapshot = book
        pending = Task { @MainActor in
            await previous?.value
            do { try await DM.storageSet(key, snapshot.encode()); error = "" }
            catch { self.error = "Changes aren’t saved" }
        }
    }
    func mint(_ quick:Bool = false) {
        guard ready else {
            if quick { DM.openPopup("id-mint") }
            return
        }
        let values = book.strike(quick:quick)
        let now = Date()
        start = now
        Task { @MainActor in
            try? await Task.sleep(for:.milliseconds(1050))
            if start == now { start = nil }
        }
        copy(values)
    }
    func copy(_ values:[String]) {
        serial += 1
        let token = serial
        notice = ""
        Task { @MainActor in
            do {
                try await DM.copy(values.joined(separator:"\n"))
                guard token == serial else { return }
                notice = values.count == 1 ? "Copied" : "Copied \(values.count)"
            } catch {
                guard token == serial else { return }
                notice = "Copy failed"
            }
            try? await Task.sleep(for:.seconds(2))
            if token == serial { notice = "" }
        }
    }
}

struct IdMint: DockWidget {
    let id = "id-mint", name = "ID Mint", symbol = "number.circle.fill"
    var tileWidth: TileWidth { .extraWide }
    var tileChrome: TileChrome { .fullBleed }
    var handlesGlyphTier: Bool { true }
    var previewStates: [PreviewState] { [.empty,.loading,.failed] }
    var previewExamples: [String] { ["Short ID","Hex","Words"] }
    var popupSizing: PopupSizing {
        let s = CGSize(width:432,height:488)
        return PopupSizing(preferred:s,min:s,max:s)
    }
    func tile(_ c:TileContext) -> some View { MintTile(c:c) }
    func popup(_ c:PopupContext) -> some View { MintPanel(c:c) }
}

private let yellow = Color(red:1,green:0.79,blue:0.14)
private let iron = Color(red:0.09,green:0.11,blue:0.14)
private let steel = LinearGradient(colors:[.gray,.white,Color(white:0.61),Color(white:0.88),.gray],startPoint:.leading,endPoint:.trailing)

struct Stripe: View {
    var body: some View {
        Canvas { ctx,s in
            ctx.fill(Path(CGRect(origin:.zero,size:s)),with:.color(yellow))
            let h = s.height
            for x in stride(from:0.0,through:s.width+h,by:h*1.7) {
                var p = Path()
                p.move(to:.init(x:x,y:0))
                p.addLine(to:.init(x:x-h*0.68,y:h))
                ctx.stroke(p,with:.color(iron),lineWidth:h*0.68)
            }
        }.clipped()
    }
}

// All dimensions are proportional to the press height.
struct Press: View {
    var value: String
    var t: Double
    var side = false
    var body: some View {
        GeometryReader { g in
            let w = g.size.width
            let h = side ? min(g.size.height,w*0.88) : g.size.height
            let down = max(0,min(1,pow(t/0.26,2), (0.54-t)/0.19))
            let roll = min(1,max(0,(t-0.41)/0.56))
            let travel = 1-pow(1-roll,2)
            let x = h*0.39
            ZStack(alignment:.topLeading) {
                ForEach([0.11,0.67],id:\.self) { u in
                    Rectangle().fill(steel).frame(width:h*0.076,height:h*0.72).position(x:h*u,y:h*0.51)
                }
                VStack(spacing:0) {
                    Rectangle().fill(steel).frame(width:h*0.25,height:h*0.42)
                    RoundedRectangle(cornerRadius:h*0.03).fill(steel).frame(width:h*0.46,height:h*0.11)
                }.position(x:x,y:h*(0.23+down*0.245))
                VStack(spacing:0) {
                    Rectangle().fill(steel).frame(height:h*0.065)
                    Stripe().frame(height:h*0.12)
                    Color.gray.frame(height:h*0.035)
                }.frame(width:h*0.76).clipShape(RoundedRectangle(cornerRadius:h*0.04)).position(x:x,y:h*0.145)
                RoundedRectangle(cornerRadius:h*0.035).fill(steel).frame(width:h*0.76,height:h*0.12).position(x:x,y:h*0.89)
                Capsule().fill(steel).frame(width:h*0.43,height:h*0.09).position(x:x,y:h*0.785).opacity(roll == 0 ? 1:0)
                let d = side ? min(g.size.height,w) : min(h*0.91,w-h*0.82)
                Coin(value:value,d:d)
                    .rotationEffect(.degrees(-290*(1-travel)))
                    .scaleEffect(0.35+0.65*travel)
                    .opacity(min(1,roll*7))
                    .position(x:x+((side ? w/2:w-d/2)-x)*travel,y:h*0.79+(g.size.height*0.5-h*0.79)*travel)
            }.clipped()
        }
    }
}
struct Coin: View {
    let value:String
    let d:CGFloat
    var body: some View {
        ZStack {
            Circle().fill(AngularGradient(colors:[.white,.gray,.white,.gray,.white],center:.center))
            Circle().fill(LinearGradient(colors:[Color(white:0.68),.white,Color(white:0.68)],startPoint:.topLeading,endPoint:.bottomTrailing))
                .overlay(Circle().stroke(iron.opacity(0.5),lineWidth:0.8)).padding(d*0.08)
            Text(value).font(.system(size:max(10,d*(value.count <= 2 ? 0.45:0.33)),weight:.black,design:.monospaced)).foregroundStyle(iron)
        }.frame(width:d,height:d)
    }
}

func sample(_ example:String?, _ state:PreviewState?) -> Ledger {
    var l = Ledger()
    guard state != .empty && state != .loading && state != .failed else { return l }
    l.mode = Format(rawValue:example ?? "") ?? .uuid
    let values:[Format:String] = [.uuid:"ae481c03-2c17-47b2-baf1-ee482b519390",.short:"WX71pY3b",.hex:"be36a90c713fb542be36a90c713fb542be36a90c713fb542be36a90c713fb542",.words:"stone-oak-frost"]
    if l.mode == .hex { l.length = 64 }
    l.batches = [[values[l.mode]!],["dune-ore-sky","ice-bay-wave"],["4bfc9abbd031a324"]]
    return l
}

struct MintTile: View {
    let c:TileContext
    @ObservedObject var m = MintModel.shared
    var body: some View {
        let l = c.isPreview ? sample(c.previewExample,c.previewState) : m.book
        let w = c.size.width, h = c.size.height
        let side = c.edge != .bottom
        let glyph = c.tier == .glyph
        let val = l.batches.first?.first ?? ""
        let mark = val.isEmpty ? "ID" : String(val.prefix((side ? w >= 76 : h >= 54) ? 3:2))
        let active = c.isPopupOpen || c.isHovered
        let rim = RoundedRectangle(cornerRadius:min(w,h)*0.21)
        ZStack {
            rim.fill(LinearGradient(colors:[c.isPressed ? .black : Color(white:active ? 0.36:0.25),iron],startPoint:.top,endPoint:.bottom))
            rim.strokeBorder(c.isPopupOpen ? yellow : .white.opacity(active ? 0.85:0.26),lineWidth:active ? 2:1)
            if glyph && side {
                Coin(value:"ID",d:min(h,w)-6)
            } else {
                HStack(spacing:0) {
                    Group {
                        if side && m.start == nil {
                            Coin(value:mark,d:min(h-6,w-28))
                        } else {
                            let ph = min(h-6,(w-(glyph ? 8:side ? 25:max(29,w*0.21+6)))/1.78)
                            Group {
                                if let start = m.start, !c.isPreview {
                                    DMAnimation(c,fps:24) { _ in
                                        Press(value:mark,t:Date().timeIntervalSince(start),side:side)
                                    }
                                } else { Press(value:mark,t:1) }
                            }.frame(width:side ? w-28:ph*1.78,height:side ? h-6:ph)
                        }
                    }
                    .frame(maxWidth:.infinity,maxHeight:.infinity)
                    .contentShape(Rectangle())
                    .tileAction("stamp",label:"Mint and copy a UUID")
                    if !glyph {
                        Image(systemName:m.notice == "Copy failed" ? "exclamationmark.triangle.fill" : !m.notice.isEmpty ? "checkmark" : "chevron.down")
                            .font(.system(size:11,weight:.bold)).foregroundStyle(yellow)
                            .frame(width:side ? 19:max(23,w*0.21)).padding(.trailing,2)
                    }
                }
            }
        }.scaleEffect(c.isPressed ? 0.93:1).tileValue(val.isEmpty ? "ID Mint" : val)
    }
}

struct MintPanel: View {
    let c:PopupContext
    @ObservedObject var m = MintModel.shared
    var book:Ledger { c.isPreview ? sample(c.previewExample,c.previewState) : m.book }
    var body: some View {
        let l = book
        let loading = c.isPreview ? c.previewState == .loading : !m.ready && m.error.isEmpty
        let failed = c.isPreview ? c.previewState == .failed : !m.ready && !m.error.isEmpty
        let value = l.batches.first?.first
        VStack(spacing:12) {
            HStack {
                Text("ID Mint").font(.system(size:21,weight:.heavy))
                Spacer()
                if !m.notice.isEmpty { Text(m.notice).foregroundStyle(yellow) }
                Button("Quick UUID") { m.mint(true) }.disabled(c.isPreview ? loading || failed : !m.ready)
            }.frame(height:26)
            HStack(spacing:14) {
                Group {
                    if let start = m.start {
                        DMAnimation(c,fps:24) { _ in
                            Press(value:String(value?.prefix(3) ?? "ID"),t:Date().timeIntervalSince(start))
                        }
                    } else { Press(value:String(value?.prefix(3) ?? "ID"),t:1) }
                }.frame(width:120,height:67)
                VStack(alignment:.leading,spacing:5) {
                    Text(value == nil ? "ID MINT" : "LATEST").tracking(1.5).font(.system(size:11,weight:.bold)).foregroundStyle(yellow)
                    Text(value ?? (loading ? "Loading history" : failed ? "History unavailable" : "Ready to mint"))
                        .font(.system(size:(value?.count ?? 0)>40 ? 14:17,weight:.bold,design:.monospaced))
                        .lineLimit(4).fixedSize(horizontal:false,vertical:true)
                }.frame(maxWidth:.infinity,alignment:.leading)
            }.padding(.horizontal,12).frame(height:110)
                .background(.black.opacity(0.36),in:RoundedRectangle(cornerRadius:12))
            HStack(spacing:4) {
                ForEach(Format.allCases,id:\.self) { mode in
                    Button { m.book.mode = mode } label:{
                        Text(mode.rawValue).fontWeight(.semibold).frame(maxWidth:.infinity,minHeight:30)
                            .foregroundStyle(l.mode == mode ? iron:.white)
                            .background(l.mode == mode ? Color(white:0.88):.white.opacity(0.09),in:RoundedRectangle(cornerRadius:7))
                    }.buttonStyle(.plain)
                }
            }
            HStack {
                Text(l.mode == .words ? "Words":"Length")
                Text("\(l.length)").monospacedDigit().bold()
                if l.mode == .uuid { Text("fixed").foregroundStyle(.secondary) }
                else { Stepper("Length",value:$m.book.length,in:l.mode.bounds).labelsHidden() }
                Spacer()
                Text("Quantity")
                Text("\(l.count)").monospacedDigit().bold()
                Stepper("Quantity",value:$m.book.count,in:1...50).labelsHidden()
            }.frame(height:24)
            Button { m.mint() } label:{
                Label("Mint & copy \(l.count)",systemImage:"doc.on.doc.fill").font(.system(size:15,weight:.bold))
                    .frame(maxWidth:.infinity,minHeight:36).foregroundStyle(iron)
                    .background(yellow,in:RoundedRectangle(cornerRadius:8))
            }.buttonStyle(.plain).keyboardShortcut(.return).disabled(c.isPreview ? loading || failed : !m.ready)
            HStack {
                Text("Recent").font(.headline)
                Spacer()
                if failed { Button("Retry") { Task { await m.load() } } }
                else if !m.error.isEmpty { Button("Retry save") { m.save() } }
                else if !l.batches.isEmpty {
                    Button("Clear") { m.book.batches = [] }
                }
            }.frame(height:22)
            if l.batches.isEmpty {
                Text(loading ? "Restoring your settings" : failed ? "Couldn’t load recent IDs" : "Your last 12 batches will appear here.")
                    .foregroundStyle(.secondary).frame(maxWidth:.infinity,maxHeight:.infinity)
                    .background(.white.opacity(0.045),in:RoundedRectangle(cornerRadius:8))
            } else {
                ScrollView {
                    LazyVStack(spacing:6) {
                        ForEach(l.batches.indices,id:\.self) { i in
                            let batch = l.batches[i]
                            VStack(spacing:4) {
                                if batch.count > 1 {
                                    HStack {
                                        Text("\(batch.count) values").foregroundStyle(.secondary)
                                        Spacer()
                                        Button("Copy all") { m.copy(batch) }.foregroundStyle(yellow)
                                    }.frame(height:22)
                                }
                                ForEach(batch.indices,id:\.self) { j in
                                    Button { m.copy([batch[j]]) } label:{
                                        HStack {
                                            Text(batch[j]).font(.system(size:13,design:.monospaced)).lineLimit(nil).fixedSize(horizontal:false,vertical:true)
                                            Spacer()
                                            Image(systemName:"doc.on.doc").foregroundStyle(yellow)
                                        }.frame(minHeight:24).contentShape(Rectangle())
                                    }.buttonStyle(.plain).help("Copy value")
                                }
                            }.padding(.vertical,5).padding(.horizontal,10)
                                .background(.white.opacity(0.065),in:RoundedRectangle(cornerRadius:8))
                        }
                    }.padding(.trailing,8)
                }.id(l.batches.first)
            }
        }.font(.system(size:13)).padding(16).background(LinearGradient(colors:[Color(red:0.2,green:0.23,blue:0.27),iron],startPoint:.topLeading,endPoint:.bottomTrailing)).preferredColorScheme(.dark)
    }
}
