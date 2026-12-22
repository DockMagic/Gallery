import DockMagicKit
import SwiftUI
import Combine

struct WinJar: DockWidget {
    let id = "win-jar"
    let name = "Win Jar"
    let symbol = "star.fill"
    var handlesGlyphTier: Bool { true }
    var tileWidth: TileWidth { .wide }
    var popupSizing: PopupSizing {
        let s = CGSize(width: 376, height: 428)
        return PopupSizing(preferred: s, min: s, max: s)
    }
    var previewStates: [PreviewState] { [.empty, .loading, .failed] }
    var previewExamples: [String] { ["Shelf", "Memory", "Open jar", "100 wins"] }
    func tile(_ c: TileContext) -> some View { JarTile(c: c) }
    func popup(_ c: PopupContext) -> some View { Journal(c: c) }
}

struct Win: Codable, Equatable {
    var note: String
    var date: Date
    var stamp: String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US")
        f.dateFormat = "MMM d, yyyy"
        return f.string(from: date)
    }
}

struct Book: Codable, Equatable {
    static let capacity = 20
    var wins: [Win] = []
    var draft = ""
    var shelf: Int { wins.count / Self.capacity }
    var level: Int { wins.count % Self.capacity }
    var clean: String { draft.trimmingCharacters(in: .whitespacesAndNewlines) }
    mutating func add(_ date: Date) {
        guard !clean.isEmpty else { return }
        wins.append(Win(note: clean, date: date))
        draft = ""
    }
    func month(_ date: Date, calendar: Calendar = .current) -> Int {
        guard let interval = calendar.dateInterval(of: .month, for: date) else { return 0 }
        return wins.filter { $0.date >= interval.start && $0.date < interval.end }.count
    }
    func draw(except last: Int?) -> Int? {
        guard wins.count > 1, let last, wins.indices.contains(last) else { return wins.indices.randomElement() }
        let n = Int.random(in: 0..<(wins.count - 1))
        return n >= last ? n+1 : n
    }
    func encoded() throws -> String {
        String(decoding: try JSONEncoder().encode(self), as: UTF8.self)
    }
    static func read(_ raw: String?) throws -> Book {
        guard let raw else { return Book() }
        return try JSONDecoder().decode(Book.self, from: Data(raw.utf8))
    }
    static let sample = Book(wins: (0..<34).map { i in
        Win(note: ["Finished a chapter before breakfast.", "Took a walk in the rain.", "Fixed the loose wheel on my bike.", "Made soup from scratch."][i%4], date: Date(timeIntervalSince1970: 1767139200 - Double(33-i)*86400))
    })
}

final class JarStore: ObservableObject {
    static let shared = JarStore()
    @Published var book = Book()
    @Published var ready = false
    @Published var error = false
    @Published var settling = false
    private var busy = false
    private var revision = 0
    private let key = "winJar.v1"

    @MainActor func load() async {
        guard !ready, !busy else { return }
        busy = true
        defer { busy = false }
        do {
            book = try Book.read(try await DM.storageGet(key))
            ready = true
            error = false
        } catch { self.error = true }
    }
    @MainActor func save() {
        revision += 1
        guard ready, !busy else { return }
        busy = true
        Task {
            defer { busy = false }
            while true {
                let version = revision
                do {
                    try await DM.storageSet(key, book.encoded())
                    error = false
                } catch { self.error = true }
                if version == revision { break }
            }
        }
    }
    @MainActor func submit() {
        guard ready, !settling, !book.clean.isEmpty else { return }
        settling = true
        book.add(Date())
        save()
        Task {
            try? await Task.sleep(for: .milliseconds(1100))
            settling = false
        }
    }
}

private let gold = Color(red: 1, green: 0.85, blue: 0.56)
private let mist = Color(red: 0.81, green: 0.79, blue: 0.92)
private let ink = Color(red: 0.14, green: 0.12, blue: 0.23)
private let paper = [gold,Color(red:0.99,green:0.67,blue:0.72),Color(red:0.52,green:0.87,blue:0.81),Color(red:0.75,green:0.66,blue:1),Color(red:0.57,green:0.79,blue:1)]

struct Glass: View, Animatable {
    var count: Int
    var progress: Double = 1
    var animatableData: Double {
        get { progress }
        set { progress = newValue }
    }
    static func slot(_ i: Int) -> CGPoint {
        let row = i/4
        let col = row%2 == 0 ? i%4 : 3-i%4
        return CGPoint(x: 20 + col*20 + (row%2 == 0 ? -1 : 1), y: 109-row*18-(col+row)%2*2)
    }
    var body: some View {
        Canvas { g, size in
            let s = min(size.width/100,size.height/130)
            g.translateBy(x:(size.width-100*s)/2,y:(size.height-130*s)/2)
            g.scaleBy(x:s,y:s)
            func box(_ x:Double,_ y:Double,_ w:Double,_ h:Double,_ r:Double)->Path {
                Path(roundedRect:CGRect(x:x,y:y,width:w,height:h),cornerRadius:r)
            }
            g.clip(to:Path(CGRect(x:0,y:0,width:100,height:130)))
            let body = box(5,21,90,104,19)
            let ice = Color(red:0.72,green:0.93,blue:1)
            g.fill(body,with:.linearGradient(Gradient(colors:[ice.opacity(0.46),ice.opacity(0.1),ice.opacity(0.19),ice.opacity(0.4)]),startPoint:.zero,endPoint:CGPoint(x:100,y:0)))
            g.stroke(body,with:.color(ice.opacity(0.86)),lineWidth:2.8)
            let lid = min(1,max(0,(0.46-progress)*5))*22
            g.fill(box(21,3-lid,58,14,4),with:.linearGradient(Gradient(colors:[gold,.brown]),startPoint:.zero,endPoint:CGPoint(x:0,y:20)))
            for x in stride(from:26,through:74,by:8) {
                g.fill(box(Double(x),6-lid,2,5,1),with:.color(ink.opacity(0.22)))
            }
            g.fill(box(15,14,70,10,5),with:.color(ice.opacity(0.52)))
            g.stroke(box(15,14,70,10,5),with:.color(ice),lineWidth:2)
            for i in 0..<count {
                let target = Self.slot(i)
                let t = i == count-1 ? progress : 1
                let fall = min(1,t/0.65)
                let bounce = max(0,(t-0.65)/0.35)
                var star = g
                star.translateBy(x:50+(target.x-50)*fall,y:12+(target.y-12)*fall*fall-abs(sin(bounce*6.28))*9*(1-bounce))
                star.rotate(by:.degrees(Double(i*47%72)-36+(1-t)*90))
                let color = paper[(i*3+i/4)%5]
                let tips = (0...10).map { k -> CGPoint in
                    let angle = Double(k)*Double.pi/5
                    let radius = k%2 == 0 ? 11.6 : 6.2
                    return CGPoint(x:sin(angle)*radius,y: -cos(angle)*radius)
                }
                for k in 0..<10 {
                    var p = Path()
                    p.move(to:.zero)
                    p.addLine(to:tips[k])
                    p.addLine(to:tips[k+1])
                    p.closeSubpath()
                    star.stroke(p,with:.color(color),lineWidth:1)
                    star.fill(p,with:.color(color))
                    star.fill(p,with:.color(k%2 == 0 ? ink.opacity(0.19) : .white.opacity(0.33)))
                }
            }
            g.fill(box(11,34,4,32,2),with:.color(.white.opacity(0.74)))
            g.fill(box(11,70,4,6,2),with:.color(.white.opacity(0.65)))
            g.fill(box(87,42,3,57,2),with:.color(.white.opacity(0.4)))
            g.fill(box(24,120,52,2,1),with:.color(.white.opacity(0.6)))
        }
    }
}

private struct LiveGlass: View {
    let book: Book
    let settling: Bool
    @State private var phase = 1.0
    @Environment(\.accessibilityReduceMotion) var reduced
    var body: some View {
        Glass(count: settling && book.level == 0 ? 20 : book.level, progress: phase)
            .onChange(of: settling) { _, active in
                if active && !reduced {
                    phase = 0
                    Task { @MainActor in
                        try? await Task.sleep(for:.milliseconds(20))
                        withAnimation(.linear(duration:0.86)) { phase = 1 }
                    }
                }
            }
    }
}

private struct JarTile: View {
    let c: TileContext
    @ObservedObject var store = JarStore.shared
    var body: some View {
        let book = c.isPreview ? (c.previewState != .empty && c.previewState != .loading && c.previewState != .failed ? Book.sample : Book()) : store.book
        let ready = c.isPreview ? c.previewState != .loading && c.previewState != .failed : store.ready
        let failed = c.isPreview ? c.previewState == .failed : store.error
        let h = c.size.height
        let w = c.size.width
        let tiny = c.tier == .glyph
        let full = c.tier == .full
        TimelineView(.periodic(from:.now,by:60)) { clock in
            let n = c.previewExample == "100 wins" ? 100 : c.isPreview ? (book.wins.isEmpty ? 0 : 14) : book.month(clock.date)
            let value = String(n)
            let font = max(11, min(max(13,h * (tiny ? 0.55 : 0.46)), w * (w < 32 ? 1.25 : 0.74) / Double(max(2,value.count))))
            HStack(spacing:2) {
                if !ready || value.count == 1 || (w > 32 && (value.count < 3 || w >= 54)) {
                    LiveGlass(book:book,settling:!c.isPreview && store.settling)
                        .frame(width:min(w*0.4,h*0.68),height:h*0.9)
                }
                if ready {
                    VStack(spacing:0) {
                        Text(value).minimumScaleFactor(0.85).font(.system(size:font,weight:.bold,design:.rounded)).monospacedDigit()
                        if !tiny && h >= 30 && w >= 53 {
                            Text(full && w >= 103 ? "This month" : "Wins").font(.system(size:full ? 11 : 10,weight:.medium))
                        }
                    }
                } else if tiny || w < 54 {
                    if failed && w > 40 { Image(systemName:"exclamationmark.triangle") }
                } else {
                    Text(failed ? "Retry" : "Wait").font(.system(size:11,weight:.medium))
                }
            }
            .foregroundStyle(.white)
            .tileValue(ready ? "\(n) wins this month" : failed ? "Open to retry" : "Loading wins")
        }
        .task { if !c.isPreview { await store.load() } }
    }
}

private struct Journal: View {
    let c: PopupContext
    @ObservedObject var store = JarStore.shared
    @Environment(\.accessibilityReduceMotion) var reduced
    @State private var shelf = false
    @State private var selected: Int?
    @State private var memory: Int?
    @State private var previous: Int?
    @State private var shaking = false
    @State private var angle = 0.0
    var book: Book { c.isPreview ? (c.previewState != .empty && c.previewState != .loading && c.previewState != .failed ? .sample : Book()) : store.book }
    var showingShelf: Bool { shelf || c.previewExample == "Shelf" || c.previewExample == "Open jar" }
    var opened: Int? { c.previewExample == "Open jar" ? 0 : selected }
    var index: Int? { c.previewExample == "Memory" ? 2 : memory }
    var busy: Bool { shaking || store.settling }
    var body: some View {
        VStack(spacing:14) {
            HStack {
                Text(opened != nil ? "Jar \((opened ?? 0)+1)" : showingShelf ? "Your shelf" : "Win Jar")
                    .font(.system(size:23,weight:.bold,design:.serif))
                Spacer()
                Button {
                    if selected != nil { selected = nil }
                    else { shelf.toggle() }
                } label: {
                    Label(showingShelf ? "Back" : "Shelf",systemImage:showingShelf ? "chevron.left" : "books.vertical")
                        .padding(.horizontal,12).frame(height:30).background(.white.opacity(0.1),in:Capsule())
                }.disabled(busy)
            }
            if c.isPreview ? (c.previewState == .loading || c.previewState == .failed) : !store.ready {
                let failed = c.isPreview ? c.previewState == .failed : store.error
                Spacer()
                Glass(count:0).frame(height:138)
                Text(failed ? "Couldn’t open your jar" : "Opening your jar…")
                if failed { Button("Try again") { Task { await store.load() } }.foregroundStyle(gold).frame(height:32) }
                Spacer()
            } else if showingShelf {
                archive
            } else {
                scene
                if store.error && !c.isPreview {
                    Button("Changes unsaved · Retry") { store.save() }.foregroundStyle(gold).frame(height:22)
                }
                if let index, book.wins.indices.contains(index) {
                    let win = book.wins[index]
                    VStack(alignment:.leading,spacing:8) {
                        Text(win.stamp).font(.caption.bold())
                        ScrollView {
                            Text(win.note).font(.system(size:17,design:.serif)).frame(maxWidth:.infinity,alignment:.leading)
                        }
                    }.padding(14).frame(maxWidth:.infinity,alignment:.leading).background(Color(red:1,green:0.92,blue:0.79),in:RoundedRectangle(cornerRadius:14)).foregroundStyle(ink)
                } else {
                    editor
                }
                HStack(spacing:10) {
                    Button { shake() } label: {
                        Label("Shake jar",systemImage:"shuffle").frame(maxWidth:.infinity).frame(height:40).background(.white.opacity(0.1),in:Capsule())
                    }.disabled(book.wins.isEmpty || busy)
                    Button {
                        if index != nil { memory = nil } else { store.submit() }
                    } label: {
                        Label(index != nil ? "Write a win" : "Add star",systemImage:index != nil ? "pencil" : "star.fill")
                            .frame(maxWidth:.infinity).frame(height:40).background(gold,in:Capsule()).foregroundStyle(ink)
                    }.disabled(busy || (index == nil && book.clean.isEmpty))
                    
                    .keyboardShortcut(.return,modifiers:.command)
                }.font(.system(size:14,weight:.semibold))
            }
        }
        .buttonStyle(.plain).foregroundStyle(.white).font(.system(size:14,design:.rounded))
        .padding(20).frame(maxWidth:.infinity,maxHeight:.infinity)
        .background(LinearGradient(colors:[Color(red:0.24,green:0.2,blue:0.37),ink],startPoint:.topLeading,endPoint:.bottomTrailing))
        .task { if !c.isPreview { await store.load() } }
    }

    var scene: some View {
        HStack(spacing:18) {
            ZStack {
                Circle().fill(RadialGradient(colors:[mist.opacity(0.22),.clear],center:.center,startRadius:0,endRadius:78))
                Ellipse().fill(.black.opacity(0.22)).frame(width:114,height:12).offset(y:68)
                Image(systemName:"sparkles").font(.title3).offset(x:-60,y:-51).foregroundStyle(gold)
                Image(systemName:"sparkle").offset(x:63,y:23).foregroundStyle(mist)
                LiveGlass(book:book,settling:store.settling && !c.isPreview)
                    .frame(width:112,height:144).rotationEffect(.degrees(angle),anchor:.bottom)
            }.frame(width:154,height:152)
            VStack(alignment:.leading,spacing:4) {
                TimelineView(.periodic(from:.now,by:60)) { clock in
                    let total = c.previewExample == "100 wins" ? 100 : c.isPreview ? (book.wins.isEmpty ? 0 : 14) : book.month(clock.date)
                    Text("\(total)").font(.system(size:46,weight:.bold,design:.rounded)).foregroundStyle(gold)
                    Text(total == 1 ? "win this month" : "wins this month").font(.system(size:15,weight:.medium))
                }
                let full = store.settling && book.level == 0
                Text("Jar \(book.shelf + (full ? 0 : 1))  ·  \(full ? 20 : book.level) of 20")
                    .foregroundStyle(mist).padding(.top,8)
            }
            Spacer(minLength:0)
        }.frame(height:152)
    }
    var editor: some View {
        VStack(alignment:.leading,spacing:6) {
            HStack {
                Text("What went well today?").font(.system(size:15,weight:.semibold))
                Spacer()
                Text("\(book.draft.count)/280").font(.caption).foregroundStyle(mist)
            }
            TextEditor(text:Binding(get:{book.draft},set:{ value in
                store.book.draft = String(value.prefix(280))
                store.save()
            })).scrollContentBackground(.hidden).font(.system(size:15))
                .padding(6).background(.black.opacity(0.19),in:RoundedRectangle(cornerRadius:12))
                .overlay(alignment:.topLeading) {
                    if book.draft.isEmpty {
                        Text(book.wins.isEmpty ? "Write your first win here" : "Even a small win counts")
                            .foregroundStyle(mist).padding(11).allowsHitTesting(false)
                    }
                }.accessibilityLabel("Your win")
        }
    }
    @ViewBuilder var archive: some View {
        if let selected = opened {
            ScrollView {
                LazyVStack(alignment:.leading,spacing:14) {
                    ForEach((selected*20)..<(selected*20+20),id:\.self) { i in
                        VStack(alignment:.leading,spacing:4) {
                            Text(book.wins[i].stamp).font(.caption).foregroundStyle(gold)
                            Text(book.wins[i].note).fixedSize(horizontal:false,vertical:true)
                        }.frame(maxWidth:.infinity,alignment:.leading)
                    }
                }
            }
        } else if book.shelf == 0 {
            Spacer()
            Glass(count:book.level).frame(height:116)
            Text("Your first jar is still filling.")
            Text("At 20 stars, it moves here automatically.").foregroundStyle(mist)
            Spacer()
        } else {
            ScrollView {
                LazyVGrid(columns:Array(repeating:GridItem(.flexible()),count:3),spacing:20) {
                    ForEach(0..<book.shelf,id:\.self) { i in
                        Button { selected = i } label: {
                            VStack(spacing:6) {
                                Glass(count:20).frame(width:82,height:110)
                                RoundedRectangle(cornerRadius:3).fill(mist.opacity(0.5)).frame(height:5)
                                Text("Jar \(i+1)").bold()
                                Text(book.wins[i*20+19].stamp).font(.caption).foregroundStyle(mist)
                            }
                        }
                    }
                }
            }
        }
    }
    func shake() {
        guard !busy, let pick = book.draw(except:previous) else { return }
        shaking = true
        Task { @MainActor in
            if !reduced {
                for tilt in [-8.0,7,-5,3,0] {
                    withAnimation(.easeInOut(duration:0.105)) { angle = tilt }
                    try? await Task.sleep(for:.milliseconds(110))
                }
            }
            previous = pick
            withAnimation(reduced ? nil : .easeOut(duration:0.22)) { memory = pick }
            shaking = false
        }
    }
}
