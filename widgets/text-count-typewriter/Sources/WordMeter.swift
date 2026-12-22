import DockMagicKit
import SwiftUI
import Combine
import AppKit

struct WordMeter: DockWidget {
    let id = "word-meter"
    let name = "Word Meter"
    let symbol = "keyboard"
    var tileWidth: TileWidth { .wide }
    var handlesGlyphTier: Bool { true }
    var previewStates: [PreviewState] { [.empty,.loading,.failed] }
    var popupSizing: PopupSizing {
        PopupSizing(preferred: CGSize(width: 470,height: 540), min: CGSize(width: 410,height: 480), max: CGSize(width: 660,height: 680))
    }
    func tile(_ c: TileContext) -> some View {
        MeterTile(c:c)
    }
    func popup(_ c: PopupContext) -> some View { Panel(c:c) }
}

struct Stats {
    var count = 0, words = 0, sentences = 0
    var repeated: [(String,Int)] = []
    static let token = try! NSRegularExpression(pattern: #"\p{N}+(?:[.,]\p{N}+)+|[\p{L}\p{N}][\p{L}\p{N}\p{M}]*(?:['’\-][\p{L}\p{N}\p{M}]+)*"#)
    init(_ text:String = "") {
        count = text.count
        var hits = [String:Int]()
        let src = text as NSString
        Self.token.enumerateMatches(in:text,range:NSRange(location:0,length:src.length)) { result,_,_ in
            if let range = result?.range {
                let word = src.substring(with:range).lowercased().replacingOccurrences(of:"’",with:"'")
                hits[word,default:0] += 1
            }
        }
        words = hits.values.reduce(0,+)
        repeated = hits.filter { $0.value > 1 }.sorted {
            $0.value == $1.value ? $0.key < $1.key : $0.value > $1.value
        }.map { ($0.key,$0.value) }
        var total = 0
        text.enumerateSubstrings(in:text.startIndex..<text.endIndex,options:.bySentences) { part,_,_,_ in
            if part?.contains(where: { $0.isLetter || $0.isNumber }) == true { total += 1 }
        }
        sentences = total
    }
    func duration(_ rate:Int) -> String {
        let s = (words*60+rate-1)/rate
        if s < 60 { return "\(s)s" }
        if s >= 3600 { return "\(s/3600)h \(s/60%60)m" }
        return s%60 == 0 ? "\(s/60)m" : "\(s/60)m \(s%60)s"
    }
    func status(_ goal:Int) -> String {
        count == goal ? "On target" : "\(abs(count-goal)) " + (count > goal ? "over" : "under")
    }
    func rings(from old:Int, goal:Int) -> Bool { old < goal && count >= goal }
}
struct Draft: Codable, Equatable {
    var text = ""
    var goal = 280
    var bell = true
    static let example = Draft(text:"The last train leaves at nine. I keep a seat by the window for the last light of the day.\n\nBy nine, the city is a ribbon of gold.")
    static func decode(_ value:String?) throws -> Draft {
        guard let value else { return Draft() }
        var d = try JSONDecoder().decode(Self.self,from:Data(value.utf8))
        if !(1...999999).contains(d.goal) { d.goal = 280 }
        return d
    }
    func encoded() throws -> String { String(decoding:try JSONEncoder().encode(self),as:UTF8.self) }
}
final class Meter: ObservableObject {
    static let shared = Meter()
    @Published var draft = Draft()
    @Published var stats = Stats()
    @Published var ready = false
    @Published var failed = false
    @Published var unsaved = false
    @Published var strike = 0
    private var saving = false
    private let key = "word-meter.draft"
    private lazy var chime = NSSound(named:"Glass")
    init() { Task { await load() } }
    @MainActor func load() async {
        failed = false
        do {
            draft = try Draft.decode(try await DM.storageGet(key))
            stats = Stats(draft.text)
            ready = true
        } catch { failed = true }
    }
    func edit(_ value:String) {
        guard ready, value != draft.text else { return }
        let next = Stats(value)
        if draft.bell && next.rings(from:stats.count,goal:draft.goal) {
            chime?.volume = 0.26
            chime?.play()
        }
        stats = next
        draft.text = value
        strike += 1
        save()
    }
    func save() {
        guard ready, !saving else { return }
        saving = true
        Task { @MainActor in
            var snapshot:Draft
            repeat {
                snapshot = draft
                do {
                    let data = try snapshot.encoded()
                    guard data.utf8.count < 500000 else { unsaved = true; break }
                    try await DM.storageSet(key,data)
                    if unsaved { unsaved = false }
                } catch { unsaved = true }
            } while snapshot != draft
            saving = false
        }
    }
}
let paper = Color(red:1,green:0.962,blue:0.855)
let ink = Color(red:0.13,green:0.115,blue:0.105)
let coral = Color(red:1,green:0.42,blue:0.32)
let enamel = Color(red:0.82,green:0.12,blue:0.1)

struct Machine: View {
    let count:Int, goal:Int, strike:Int
    var waiting:String? = nil
    @Environment(\.accessibilityReduceMotion) var reduce
    @State private var pressed = false
    var body: some View {
        GeometryReader { g in
            let w = g.size.width, h = g.size.height
            let tiny = h < 33
            let rows = h >= 50 ? 2 : 1
            let deck = h * (tiny ? 0.26 : 0.36)
            let feed = min(1,CGFloat(count)/CGFloat(goal))
            let rise = (1-feed) * h * 0.105
            let width = min(w,h*2.25)
            let sheet = width * (width < 48 ? 0.98 : 0.86)
            let key = min(deck / CGFloat(rows+1) * 0.84,width/9)
            let columns = max(4,Int(width*0.73/key))
            let digits = String(count)
            let small = h < 20
            let label = waiting ?? (w < 34 && count >= 1000 ? String(count/1000) + "k" : digits)
            if small {
                VStack(spacing:0) {
                    if waiting != nil {
                        Image(systemName:waiting == "Retry" ? "arrow.clockwise" : "hourglass")
                            .font(.system(size:10,weight:.bold))
                    } else {
                        Text(label).font(.system(size:11,weight:.bold,design:.rounded))
                            .minimumScaleFactor(0.85)
                    }
                    Capsule().fill(ink.opacity(0.2)).frame(height:2)
                        .overlay(alignment:.leading) { Capsule().fill(enamel).frame(width:(w-4)*feed) }
                        .padding(.horizontal,2)
                }.foregroundStyle(ink).frame(width:w,height:h).background(paper,in:RoundedRectangle(cornerRadius:3))
            } else {
            ZStack(alignment:.bottom) {
                RoundedRectangle(cornerRadius:2).fill(ink)
                    .frame(width:width,height:deck+3)
                VStack(spacing:0) {
                    Text(label)
                        .font(.system(size:max(12,h*0.39),weight:.heavy,design:.rounded))
                        .monospacedDigit().minimumScaleFactor(0.5)
                        .foregroundStyle(count > goal ? enamel : ink)
                        .frame(width:sheet-2,height:h-deck-rise-4)
                    Capsule().fill(ink.opacity(0.19))
                        .frame(width:sheet*0.83,height:max(1.5,h*0.05))
                        .overlay(alignment:.leading) {
                            Capsule().fill(count >= goal ? enamel : Color(red:0.05,green:0.47,blue:0.4))
                                .frame(width:sheet*0.83*feed)
                        }
                    Spacer(minLength:0)
                }
                .frame(width:sheet,height:h-rise)
                .background(paper,in:RoundedRectangle(cornerRadius:2))
                .animation(reduce ? nil : .easeOut(duration:0.18),value:rise)
                RoundedRectangle(cornerRadius:2).fill(ink).frame(width:width,height:deck+1)
                RoundedRectangle(cornerRadius:deck*0.22)
                    .fill(LinearGradient(colors:[coral,enamel,enamel,Color(red:0.55,green:0.045,blue:0.05)],startPoint:.top,endPoint:.bottom))
                    .frame(width:width,height:deck)
                VStack(spacing:key*0.13) {
                    ForEach(0..<rows,id:\.self) { r in
                        HStack(spacing:key*0.22) {
                            ForEach(0..<(columns-r),id:\.self) { i in
                                Circle().fill(paper).overlay { Circle().strokeBorder(ink.opacity(0.65),lineWidth:key*0.09) }.frame(width:key,height:key)
                                    .shadow(color:ink,radius:0,y:1)
                                    .offset(y:pressed && strike%columns == i && r == 0 ? key*0.48 : 0)
                            }
                        }
                    }
                    if rows == 2 { Capsule().fill(ink).frame(width:width*0.4,height:key*0.54) }
                }.frame(height:deck)
            }.frame(width:w,height:h)
            }
        }
        .task(id:strike) {
            guard strike > 0, !reduce else { pressed = false; return }
            withAnimation(.easeOut(duration:0.045)) { pressed = true }
            try? await Task.sleep(for:.milliseconds(65))
            if !Task.isCancelled { withAnimation(.easeOut(duration:0.09)) { pressed = false } }
        }
    }
}
struct MeterTile: View {
    let c:TileContext
    @ObservedObject var m = Meter.shared
    var body: some View {
        let n = c.isPreview ? (c.previewState != .empty && c.previewState != .loading && c.previewState != .failed ? Draft.example.text.count : 0) : m.stats.count
        let goal = c.isPreview ? 280 : m.draft.goal
        let loading = c.isPreview ? c.previewState == .loading : !m.ready
        let failed = c.isPreview ? c.previewState == .failed : m.failed
        Machine(count:n,goal:goal,strike:m.strike,waiting:failed ? "Retry" : loading ? "Wait" : nil)
            .padding(1).tileValue("\(n) characters, target \(goal)")
    }
}

struct Panel: View {
    let c:PopupContext
    @ObservedObject var m = Meter.shared
    @Environment(\.accessibilityReduceMotion) var reduce
    @State private var page = 0
    @State private var target = ""
    @State private var undo:String?
    @State private var copied = false
    @FocusState private var writing:Bool
    @FocusState private var setting:Bool
    var draft:Draft { c.isPreview ? (c.previewState != .empty && c.previewState != .loading && c.previewState != .failed ? .example : Draft()) : m.draft }
    var ready:Bool { c.isPreview ? c.previewState != .loading && c.previewState != .failed : m.ready }
    var failed:Bool { c.isPreview ? c.previewState == .failed : m.failed }
    var body: some View {
        let d = draft
        let s = c.isPreview ? Stats(d.text) : m.stats
        let feed = min(1, CGFloat(s.count) / CGFloat(d.goal))
        VStack(spacing:0) {
            HStack(spacing:8) {
                Text("Word Meter").font(.system(size:20,weight:.bold,design:.serif))
                Spacer()
                Text("Character target").font(.system(size:12,weight:.medium))
                TextField("280",text:$target)
                    .textFieldStyle(.plain).focused($setting)
                    .font(.system(size:16,weight:.bold,design:.monospaced))
                    .multilineTextAlignment(.center).frame(width:74,height:32)
                    .background(.white.opacity(0.11),in:RoundedRectangle(cornerRadius:7))
                    .onChange(of:target) { _,v in
                        let clean = String(v.filter { $0.isASCII && $0.isNumber }.prefix(6))
                        if v != clean { target = clean }
                        if let n = Int(clean), n > 0, n != d.goal, ready && !c.isPreview {
                            m.draft.goal = n
                            m.save()
                        }
                    }.onSubmit { writing = true }
                    .onChange(of:setting) { _,active in if !active { target = String(m.draft.goal) } }
                    .accessibilityLabel("Character target")
                Button { m.draft.bell.toggle(); m.save() } label: {
                    Image(systemName:d.bell ? "bell.fill" : "bell.slash").frame(width:30,height:32)
                }.accessibilityLabel(d.bell ? "Mute target bell" : "Enable target bell").help(d.bell ? "Mute target bell" : "Enable target bell")
            }.padding(.horizontal,6)
            if m.unsaved { Text("Draft not saved").foregroundStyle(coral) }
            VStack(spacing:0) {
                ZStack(alignment:.topLeading) {
                    TextEditor(text:Binding(get:{ draft.text },set:{ m.edit($0); undo = nil; copied = false }))
                        .scrollContentBackground(.hidden).focused($writing)
                        .foregroundStyle(ink).tint(enamel).padding(10)
                    if d.text.isEmpty {
                        Text(failed ? "Couldn’t open your draft." : ready ? "Type or paste your post here…" : "Opening your draft…")
                            .foregroundStyle(ink.opacity(0.64)).padding(.horizontal,15).padding(.vertical,11)
                            .allowsHitTesting(false)
                    }
                }.font(.system(size:15,design:.monospaced))
                    .environment(\.colorScheme,.light)
                    .background(LinearGradient(colors:[paper, paper, Color(red:0.91,green:0.84,blue:0.7)], startPoint:.top,endPoint:.bottom))
                    .clipShape(RoundedRectangle(cornerRadius:3))
                    .padding(.horizontal,26)
                    .padding(.top,10+26*(1-feed))
                    .animation(reduce ? nil : .easeOut(duration:0.2),value:feed)
                HStack(spacing:0) {
                    ForEach(0..<2) { side in
                        if side == 1 { Spacer() }
                        RoundedRectangle(cornerRadius:3).fill(.black.gradient).frame(width:16,height:22)
                        if side == 0 { Spacer() }
                    }
                }.background {
                    Capsule().fill(LinearGradient(colors:[.black,.gray,ink,.black], startPoint:.top,endPoint:.bottom))
                        .frame(height:15)
                        .overlay {
                            HStack {
                                ForEach(0..<2) { i in
                                    if i == 1 { Spacer() }
                                    RoundedRectangle(cornerRadius:2).fill(paper.gradient).frame(width:12,height:18)
                                }
                            }.padding(.horizontal,46)
                        }
                }.padding(.vertical,-4)
                VStack(spacing:7) {
                    HStack(alignment:.firstTextBaseline,spacing:5) {
                        Text(String(s.count)).font(.system(size:26,weight:.heavy,design:.rounded))
                        Text(s.count == 1 ? "character" : "characters")
                        Spacer(minLength:4)
                        Text(s.status(d.goal)).fontWeight(.bold)
                            .padding(.horizontal,9).padding(.vertical,3)
                            .background(s.count > d.goal ? ink : ink.opacity(0.22),in:Capsule())
                    }.font(.system(size:14,weight:.medium)).monospacedDigit()
                        .foregroundStyle(.white).lineLimit(1).minimumScaleFactor(0.78)
                    GeometryReader { geo in
                        Capsule().fill(paper).frame(width:geo.size.width*feed)
                    }.frame(height:4).background(ink.opacity(0.42),in:Capsule())
                    Keys(strike:m.strike)
                    HStack {
                        if let old = undo {
                            Button("Undo clear") { m.edit(old); undo = nil }
                        } else {
                            Button("Clear") { undo = d.text; m.edit(""); copied = false }.disabled(d.text.isEmpty).frame(width:68,alignment:.leading)
                        }
                        Spacer()
                        Button { Task { do { try await DM.copy(d.text); copied = true } catch { copied = false } } } label: {
                            Label(copied ? "Copied" : "Copy post",systemImage:copied ? "checkmark" : "doc.on.doc")
                                .frame(width:150,height:26).background { Capsule().fill(paper).shadow(color:ink,radius:0,y:3) }.foregroundStyle(ink)
                        }.disabled(d.text.isEmpty)
                        Spacer()
                        Color.clear.frame(width:68,height:1)
                    }.font(.system(size:12,weight:.bold)).frame(height:28)
                }.padding(.horizontal,17).padding(.top,6).padding(.bottom,12)
                .background(LinearGradient(colors:[coral,enamel,enamel,Color(red:0.62,green:0.05,blue:0.06)],startPoint:.top,endPoint:.bottom),in:RoundedRectangle(cornerRadius:16))
                .compositingGroup().shadow(color:.black.opacity(0.35),radius:2,y:3)
            }.padding(.bottom,15)
            HStack(spacing:4) {
                metric("Words",String(s.words))
                metric("Sentences",String(s.sentences))
                metric("Reading",s.duration(238)).help("238 words per minute")
                metric("Speaking",s.duration(150)).help("150 words per minute")
            }
            .padding(.bottom,10)
            Divider()
            let columns = c.size.width >= 520 ? 4 : 3
            let last = max(0,s.repeated.count-1)/columns
            let current = min(page,last)
            HStack {
                Text("Most repeated words").fontWeight(.semibold)
                Spacer()
                if last > 0 {
                    Button { page = current-1 } label: { Image(systemName:"chevron.left").frame(width:24,height:24) }
                        .disabled(current == 0).accessibilityLabel("Previous words")
                    Text("\(current+1) of \(last+1)").monospacedDigit()
                    Button { page = current+1 } label: { Image(systemName:"chevron.right").frame(width:24,height:24) }
                        .disabled(current == last).accessibilityLabel("Next words")
                }
            }.frame(height:32)
            HStack(spacing:6) {
                if s.repeated.isEmpty {
                    Text("Words appear here after two uses.").foregroundStyle(paper.opacity(0.8))
                    Spacer()
                } else {
                    ForEach(s.repeated.dropFirst(current*columns).prefix(columns),id:\.0) { word,n in
                        HStack(spacing:4) {
                            Text(verbatim:word).truncationMode(.tail)
                            Text("×\(n)").foregroundStyle(coral).bold().fixedSize()
                        }.padding(.horizontal,7).frame(width:(c.size.width-32-CGFloat(columns-1)*6)/CGFloat(columns)).frame(height:28)
                            .background(.white.opacity(0.09),in:RoundedRectangle(cornerRadius:7))
                            .help(word)
                    }
                }
            }.frame(height:28).lineLimit(1).onChange(of:m.strike) { page = 0 }
        }.font(.system(size:13)).buttonStyle(.plain).foregroundStyle(paper).padding(16).background(ink)
            .disabled(!ready)
            .overlay(alignment:.topLeading) { if failed { Button("Retry") { Task { await m.load() } }.buttonStyle(.plain).foregroundStyle(Color.white).padding(.horizontal,10).frame(height:24).background(enamel,in:Capsule()).padding(.top,115).padding(.leading,56) } }
            .onChange(of:ready,initial:true) { _,ok in if ok { target = String(draft.goal); writing = true } }
    }
    func metric(_ label:String,_ value:String) -> some View {
        VStack(spacing:3) {
            Text(value).font(.system(size:20,weight:.bold,design:.rounded)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.63)
            Text(label).font(.system(size:12)).foregroundStyle(paper.opacity(0.76))
        }.frame(width:(c.size.width-44)/4)
    }
}

struct Keys: View {
    let strike:Int
    @State private var down = false
    @Environment(\.accessibilityReduceMotion) var reduce
    var body: some View {
        GeometryReader { geo in
            let pitch = min(34,geo.size.width/10)
            let size = min(24,pitch-5)
            VStack(spacing:5) {
                ForEach(0..<2) { row in
                    let letters = Array(row == 0 ? "QWERTYUIOP" : "ASDFGHJKL")
                    HStack(spacing:pitch-size) {
                        ForEach(letters.indices,id:\.self) { i in
                            let tapped = down && (strike*7)%19 == row*10+i
                            Text(String(letters[i]))
                                .font(.system(size:12,weight:.bold,design:.monospaced))
                                .foregroundStyle(ink)
                                .frame(width:size,height:size)
                                .background { Circle().fill(paper.gradient).shadow(color:.black,radius:0,y:tapped ? 0 : 3) }
                                .overlay { Circle().strokeBorder(ink.opacity(0.6),lineWidth:1.5) }
                                .offset(y:tapped ? 3 : 0)
                        }
                    }
                }
            }.frame(width:geo.size.width,height:geo.size.height)
        }.frame(height:62).background(ink.gradient,in:RoundedRectangle(cornerRadius:12))
        .accessibilityHidden(true)
        .task(id:strike) {
            guard strike > 0, !reduce else { down = false; return }
            withAnimation(.easeOut(duration:0.04)) { down = true }
            try? await Task.sleep(for:.milliseconds(85))
            if !Task.isCancelled { withAnimation(.easeOut(duration:0.09)) { down = false } }
        }
    }
}
