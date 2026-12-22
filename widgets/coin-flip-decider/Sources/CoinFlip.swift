import DockMagicKit
import SwiftUI
import Combine

struct CoinFlip: DockWidget {
    let id = "coin-flip"
    let name = "Coin Flip"
    let symbol = "circle.circle"
    var handlesGlyphTier: Bool { true }
    var tileChrome: TileChrome { .fullBleed }
    var popupSizing: PopupSizing {
        let s = CGSize(width: 372, height: 550)
        return PopupSizing(preferred: s, min: s, max: s)
    }
    var previewStates: [PreviewState] { [.empty,.loading,.failed] }
    var previewExamples: [String] { ["Lunch"] }
    func tile(_ c: TileContext) -> some View { CoinTile(c:c) }
    func popup(_ c: PopupContext) -> some View { Purse(c:c) }
}

struct Toss: Codable {
    let second: Bool
    let word: String
}

struct Ledger: Codable {
    var first = ""
    var second = ""
    var heads = 0
    var tails = 0
    var canUndo = false
    var recent = [Toss]()
    static func clean(_ s:String) -> String {
        String(s.map { $0.isWhitespace ? Character(" ") : $0 }.prefix(18))
    }
    func name(_ side:Bool) -> String {
        let s = (side ? second : first).trimmingCharacters(in:.whitespacesAndNewlines)
        return s.isEmpty ? (side ? "No" : "Yes") : s
    }
    mutating func flip(_ side: Bool) {
        canUndo = true
        if side { tails += 1 } else { heads += 1 }
        recent.insert(Toss(second:side,word:name(side)),at:0)
        recent = Array(recent.prefix(11))
    }
    mutating func undo() {
        guard canUndo, let last = recent.first else { return }
        canUndo = false
        if last.second { tails -= 1 } else { heads -= 1 }
        recent.removeFirst()
    }
    func encoded() throws -> String { String(decoding:try JSONEncoder().encode(self),as:UTF8.self) }
    static func read(_ raw:String?) throws -> Ledger {
        guard let raw else { return Ledger() }
        let l = try JSONDecoder().decode(Ledger.self,from:Data(raw.utf8))
        guard l.heads >= l.recent.filter({ !$0.second }).count,
              l.tails >= l.recent.filter({ $0.second }).count,
              l.heads < Int.max/2, l.tails < Int.max/2, l.recent.count <= 11
        else { throw CocoaError(.coderReadCorrupt) }
        return l
    }
    static var lunch: Ledger {
        var l = Ledger(first:"Market Street Deli",second:"Garden Kitchen")
        l.flip(false)
        l.flip(true)
        return l
    }
    static var sample: Ledger {
        var l = Ledger()
        for s in [true,false,false,true,true,false,false,true,false,false] { l.flip(s) }
        return l
    }
}

final class Mint: ObservableObject {
    static let shared = Mint()
    @Published var book = Ledger()
    @Published var ready = false
    @Published var error = false
    @Published var flight: Date?
    var previousBook = Ledger()
    var origin = false
    private var action: AnyCancellable?
    private var writer: Task<Void,Never>?
    init() {
        action = DM.tileActions.filter { $0.widget == "coin-flip" && $0.action == "flip" }
            .receive(on:RunLoop.main).sink { [weak self] _ in self?.flip() }
        Task { await load() }
    }
    @MainActor func load() async {
        error = false
        do {
            book = try Ledger.read(try await DM.storageGet("coin"))
            ready = true
        } catch { self.error = true }
    }
    func save() {
        let previous = writer, snapshot = book
        writer = Task { @MainActor in
            await previous?.value
            do { try await DM.storageSet("coin",snapshot.encoded()); error = false }
            catch { self.error = true }
        }
    }
    func flip() {
        guard ready, flight == nil else { return }
        previousBook = book
        origin = book.recent.first?.second ?? false
        flight = Date()
        book.flip(Bool.random())
        save()
        Task { @MainActor in
            try? await Task.sleep(for:.milliseconds(1220))
            flight = nil
        }
    }
}

let ink = Color(red:0.045, green:0.095, blue:0.19)
let pearl = Color(red:0.77,green:0.86,blue:1)
func emblem(_ side:Bool) -> String { side ? "moon.fill" : "sun.max.fill" }

struct Velvet: View {
    var body: some View {
        Canvas { g,s in
            let rect = CGRect(origin:.zero,size:s)
            let blue = Color(red:0.09,green:0.23,blue:0.49)
            g.fill(Path(rect),with:.radialGradient(Gradient(colors:[blue,ink,Color(red:0.018,green:0.042,blue:0.12)]),center:CGPoint(x:s.width*0.45,y:s.height*0.22),startRadius:0,endRadius:s.width*0.85))
            for i in 0..<12 {
                var path = Path()
                let x = Double(i)*s.width/7 - s.width*0.4
                path.move(to:CGPoint(x:x,y:0))
                path.addCurve(to:CGPoint(x:x+s.width*0.28,y:s.height),control1:CGPoint(x:x+s.width*0.45,y:s.height*0.3),control2:CGPoint(x:x-s.width*0.1,y:s.height*0.7))
                g.drawLayer { layer in
                    layer.addFilter(.blur(radius:s.width*0.045))
                    layer.stroke(path,with:.color(i%2 == 0 ? .black.opacity(0.36) : blue.opacity(0.58)),lineWidth:s.width*0.09)
                }
            }
            var seed: UInt64 = 93
            func random() -> Double {
                seed = seed &* 6364136223846793005 &+ 1
                return Double(seed >> 32)/4294967296
            }
            var nap = Path()
            for _ in 0..<Int(s.width*s.height/5) {
                nap.addRect(CGRect(x:random()*s.width,y:random()*s.height,width:0.55,height:1))
            }
            g.fill(nap,with:.color(.white.opacity(0.105)))
        }.drawingGroup()
    }
}

struct Medallion: View {
    let book: Ledger
    let d: Double
    var from = false
    var t = 1.0
    var body: some View {
        let end = book.recent.first?.second ?? false
        let p = min(1,t/0.75)
        let q = max(0,(t-0.75)*4)
        let wobble = sin(q*4.5*Double.pi)*pow(1-q,2)
        let turns = from == end ? 6.0 : 7.0
        let angle = ((from ? 1.0 : 0) + turns*p + wobble*0.22)*Double.pi
        let side = cos(angle) < 0
        let lift = 4*p*(1-p)
        let depth = d*(0.034+abs(sin(angle))*0.09)
        let shine = 0.5 + sin(angle)*0.58
        let word = book.name(side)
        let large = d > 110
        let size = large ? 39 : max(10,d*0.36)
        let metal = LinearGradient(colors:[.gray,.white,pearl,.gray,.white,pearl,.gray],startPoint:.topLeading,endPoint:.bottomTrailing)
        let silver = LinearGradient(stops:[
            .init(color:Color(white:0.59),location:0),
            .init(color:.white,location:0.33),
            .init(color:Color(red:0.79,green:0.83,blue:0.9),location:0.67),
            .init(color:Color(white:0.96),location:1)
        ],startPoint:UnitPoint(x:shine-0.6,y:0),endPoint:UnitPoint(x:shine+0.6,y:1))
        ZStack {
            Ellipse().fill(metal).frame(width:d,height:d*abs(cos(angle))+depth)
                .shadow(color:.black.opacity(0.65),radius:d*0.06,y:d*0.055)
            ZStack {
                Circle().fill(metal).overlay(Circle().strokeBorder(.white.opacity(0.8),lineWidth:0.7))
                Circle().fill(silver).overlay(Circle().strokeBorder(ink.opacity(0.62),lineWidth:max(0.55,d*0.009))).padding(d*0.048)
                if d >= 42 {
                    Circle().strokeBorder(ink.opacity(0.48),style:StrokeStyle(lineWidth:d*0.031,dash:[d*0.009,d*0.019])).padding(d*0.07)
                }
                if large {
                    VStack(spacing:58) {
                        Image(systemName:emblem(side)).font(.system(size:23))
                        HStack(spacing:7) {
                            ForEach(0..<3) { i in
                                Image(systemName:"star.fill").font(.system(size:i == 1 ? 14 : 10))
                            }
                        }
                    }
                }
                ViewThatFits(in:.horizontal) {
                    Text(verbatim:word).font(.system(size:size,weight:.bold,design:.serif)).fixedSize()
                    Text(verbatim:word).font(.system(size:large ? 14 : 10,weight:.bold,design:.serif)).fixedSize()
                    if large {
                        Text(verbatim:word).font(.system(size:12,weight:.bold,design:.serif)).lineLimit(2).minimumScaleFactor(0.84).multilineTextAlignment(.center)
                    } else {
                        Image(systemName:emblem(side)).font(.system(size:max(11,d*0.46)))
                    }
                }.frame(width:d*(d < 42 ? 0.82 : 0.76)).shadow(color:.white,radius:0,y:1)
            }
            .foregroundStyle(ink).shadow(color:.white,radius:0.3,y:0.7)
            .frame(width:d,height:d)
            .scaleEffect(x:1,y:max(0.001,abs(cos(angle))))
            .offset(y:-depth/2)
        }
        .frame(width:d,height:d)
        .rotationEffect(.degrees(9*lift+7*wobble))
        .scaleEffect(1-0.15*lift)
        .offset(y:-d*(0.124*lift+0.04*abs(wobble)))
    }
}

struct CoinTile: View {
    let c: TileContext
    @ObservedObject var mint = Mint.shared
    @Environment(\.accessibilityReduceMotion) var reduced
    var body: some View {
        let w = c.size.width, h = c.size.height
        let d = min(w,h)*(c.tier == .glyph ? 0.88 : 0.82)
        let book = c.isPreview ? (c.previewState == .empty || c.previewState == .loading || c.previewState == .failed ? Ledger() : (c.previewExample == "Lunch" ? .lunch : .sample)) : mint.book
        let shape = RoundedRectangle(cornerRadius:min(w,h)*0.22,style:.continuous)
        ZStack {
            Velvet().clipShape(shape)
            shape.strokeBorder(pearl.opacity(c.isPopupOpen ? 1 : c.isHovered ? 0.65 : 0.2),lineWidth:c.isPopupOpen ? 2 : 1)
            Group {
                if let start = mint.flight, !reduced, !c.isPreview {
                    DMAnimation(c,fps:30) { _ in
                        Medallion(book:book,d:d,from:mint.origin,t:min(1,max(0,Date().timeIntervalSince(start)/1.22)))
                    }
                } else { Medallion(book:book,d:d) }
            }
            .scaleEffect(c.isPressed ? 0.9 : 1)
            .brightness(c.isHovered ? 0.065 : 0)
            .frame(width:d,height:d)
            .tileAction("flip",label:"Flip coin")
        }.frame(width:w,height:h).tileValue(book.recent.first?.word ?? "Ready to flip")
    }
}

struct Purse: View {
    let c: PopupContext
    @ObservedObject var mint = Mint.shared
    @Environment(\.accessibilityReduceMotion) var reduced
    var loading:Bool { c.isPreview ? c.previewState == .loading : !mint.ready && !mint.error }
    var failed:Bool { c.isPreview ? c.previewState == .failed : mint.error }
    var book:Ledger {
        if c.isPreview { return loading || failed || c.previewState == .empty ? Ledger() : (c.previewExample == "Lunch" ? .lunch : .sample) }
        return busy && !reduced ? mint.previousBook : mint.book
    }
    var busy:Bool { mint.flight != nil }
    func field(_ side:Bool) -> some View {
        let binding = Binding<String>(get:{ side ? book.second : book.first },set:{ value in
            if side { mint.book.second = Ledger.clean(value) }
            else { mint.book.first = Ledger.clean(value) }
            mint.save()
        })
        return VStack(spacing:7) {
            HStack {
                Image(systemName:emblem(side)).foregroundStyle(pearl)
                Text(side ? "Side two" : "Side one").font(.system(size:12,weight:.medium))
                Spacer()
                Text((side ? book.tails : book.heads).formatted()).font(.system(size:18,weight:.bold)).monospacedDigit()
            }
            TextField(side ? "No" : "Yes",text:binding,prompt:Text(side ? "No" : "Yes").foregroundColor(.white))
                .textFieldStyle(.plain).font(.system(size:14,weight:.medium))
                .padding(.horizontal,9).frame(height:30)
                .background(.black.opacity(0.28),in:RoundedRectangle(cornerRadius:7))
                .overlay(RoundedRectangle(cornerRadius:7).strokeBorder(pearl.opacity(0.32)))
                .help("Rename this side (18 characters)")
                .disabled(!mint.ready || busy)
        }.padding(10).background(.white.opacity(0.09),in:RoundedRectangle(cornerRadius:12))
    }
    var body: some View {
        VStack(spacing:10) {
            HStack {
                Text("Coin Flip").font(.system(size:19,weight:.bold))
                Spacer()
                Button { mint.book.undo(); mint.save() } label:{
                    Label("Undo flip",systemImage:"arrow.uturn.backward").frame(height:24)
                }.disabled(!book.canUndo || busy).foregroundStyle(pearl)
            }
            Group {
                if let start = mint.flight, !reduced, !c.isPreview {
                    DMAnimation(c,fps:30) { _ in
                        Medallion(book:mint.book,d:146,from:mint.origin,t:min(1,max(0,Date().timeIntervalSince(start)/1.22)))
                    }
                } else { Medallion(book:book,d:146) }
            }.frame(height:158)
            Button {
                if failed {
                    if mint.ready { mint.save() } else { Task { await mint.load() } }
                } else { mint.flip() }
            } label:{
                Text(failed ? (mint.ready ? "Retry saving" : "Retry loading") : loading ? "Loading flips" : busy ? "Flipping" : "Flip coin")
                    .font(.system(size:15,weight:.bold)).foregroundStyle(ink)
                    .frame(width:164,height:36)
                    .background(LinearGradient(colors:[.white,pearl],startPoint:.top,endPoint:.bottom),in:Capsule())
            }.disabled(loading || busy)
            HStack(spacing:10) { field(false); field(true) }
            HStack {
                Text("Last 10 flips").font(.system(size:15,weight:.semibold))
                Spacer()
                Text("Newest first").font(.system(size:12)).foregroundStyle(pearl)
            }.padding(.top,4)
            if book.recent.isEmpty {
                VStack(spacing:8) {
                    Image(systemName:"clock.arrow.circlepath").font(.title2)
                    Text(failed ? "Couldn’t access saved flips" : loading ? "Reading your tally" : "Your first flip will appear here.")
                    if !failed && !loading { Text("Edit either side above to make it yours.").font(.system(size:12)) }
                }.foregroundStyle(pearl).frame(maxWidth:.infinity,maxHeight:.infinity)
            } else {
                LazyVGrid(columns:[GridItem(.flexible()),GridItem(.flexible())],spacing:5) {
                    ForEach(Array(book.recent.prefix(10).enumerated()),id:\.offset) { i,r in
                        HStack(spacing:6) {
                            Text(String(i+1)).monospacedDigit().frame(width:17).foregroundStyle(pearl)
                            Image(systemName:emblem(r.second)).frame(width:15).foregroundStyle(pearl)
                            Text(verbatim:r.word).lineLimit(1).minimumScaleFactor(0.8).help(r.word)
                            Spacer(minLength:0)
                        }.font(.system(size:13,weight:.medium)).frame(height:21)
                    }
                }
                Spacer(minLength:0)
            }
        }.buttonStyle(.plain).foregroundStyle(.white).padding(18).background(Velvet())
    }
}
