import SwiftUI
import DockMagicKit
import Combine

struct DandelionWish: DockWidget {
    let id = "dandelion-wish"
    let name = "Dandelion Wish"
    let symbol = "wind"
    var handlesGlyphTier: Bool { true }
    var tileChrome: TileChrome { .fullBleed }
    var popupSizing: PopupSizing {
        PopupSizing(preferred: CGSize(width: 400,height: 460), min: CGSize(width: 340,height: 400), max: CGSize(width: 520,height: 600))
    }
    var previewStates: [PreviewState] { [.empty,.loading] }
    var previewExamples: [String] { ["Growing","Breeze","Past wishes"] }
    func tile(_ c: TileContext) -> some View { FlowerTile(c:c) }
    func popup(_ c: PopupContext) -> some View { Garden(c:c) }
}

struct Wish: Codable, Equatable {
    let text: String
    let date: Date
}

struct Book: Codable, Equatable {
    var wishes: [Wish] = []
    var draft = ""
    func ticks(_ now:Date) -> [Date] {
        guard let date = wishes.last?.date, age(now) < 3600 else { return [now] }
        let times = [6] + (1...60).map { $0*60 }
        return [now] + times.map { date.addingTimeInterval(Double($0)) }.filter { $0 > now }
    }
    var clean: String { draft.trimmingCharacters(in:.whitespacesAndNewlines) }
    mutating func edit(_ s:String) {
        draft = String(s.components(separatedBy:.newlines).joined(separator:" ").prefix(80))
    }
    func age(_ now:Date) -> Double {
        guard let last = wishes.last else { return 3600 }
        return min(3600,max(0,now.timeIntervalSince(last.date)))
    }
    mutating func blow(_ now:Date) -> Bool {
        guard !clean.isEmpty, age(now) >= 3600 else { return false }
        wishes.append(Wish(text:clean,date:now))
        draft = ""
        return true
    }
    static func preview(_ example:String?) -> Book {
        if example == "Past wishes" {
            return Book(wishes:["A clear night for stargazing","To see the sea again","A little rain for the garden"].enumerated().map {
                Wish(text:$0.element,date:Date(timeIntervalSince1970:1780000000 + Double($0.offset)*86400))
            })
        }
        return Book(draft:example == "Breeze" ? "A little rain for the garden" : "")
    }
}

@MainActor final class Journal: ObservableObject {
    static let shared = Journal()
    static let file = "dandelion.json"
    @Published private(set) var book = Book()
    @Published var error = false
    var direction = 1.0
    @Published var ready = false
    private var writing = false
    init() {
        Task {
            do {
                if let data = try await DM.dataGet(Self.file) {
                    book = try JSONDecoder().decode(Book.self,from:data)
                }
                ready = true
            } catch { self.error = true }
        }
    }
    func save(_ next:Book) {
        guard ready, !error else { return }
        book = next
        guard !writing else { return }
        writing = true
        Task {
            defer { writing = false }
            do {
                while true {
                    let current = book
                    try await DM.dataSet(Self.file,JSONEncoder().encode(current))
                    if current == book { break }
                }
            } catch { self.error = true }
        }
    }
}

let ink = Color(red:0.09,green:0.26,blue:0.30)
let sky = LinearGradient(colors:[Color(red:0.65,green:0.85,blue:0.92),Color(red:0.86,green:0.94,blue:0.94),Color(red:1,green:0.96,blue:0.84)],startPoint:.top,endPoint:.bottom)

struct FlowerTile: View {
    let c: TileContext
    @ObservedObject var journal = Journal.shared
    var body: some View {
        let shape = RoundedRectangle(cornerRadius:min(c.size.width,c.size.height)*0.23)
        TimelineView(.explicit(journal.book.ticks(Date()))) { tick in
            Bloom(age:c.isPreview ? (c.previewExample == "Growing" ? 1400 : 3600) : journal.book.age(Date()), tile:true)
        }
        .background(sky)
        .clipShape(shape)
        .overlay(shape.strokeBorder(c.isPopupOpen ? ink : .white.opacity(c.isHovered ? 1 : 0.45),lineWidth:c.isPopupOpen || c.isHovered ? 2 : 0.7))
        .scaleEffect(c.isPressed ? 0.86 : c.isHovered ? 1 : 0.95)
        .padding(1)
    }
}

struct Garden: View {
    let c: PopupContext
    @ObservedObject var journal = Journal.shared
    @State private var history = false
    @State private var start: CGPoint?
    @State private var started = Date()
    @FocusState private var focused: Bool
    @Environment(\.accessibilityReduceMotion) var reduced
    var book: Book { c.isPreview ? Book.preview(c.previewExample) : journal.book }

    func sweep(_ p:CGPoint, width:Double) {
        let now = Date()
        guard book.age(now) == 3600, !book.clean.isEmpty else { start = nil; return }
        guard let a = start, now.timeIntervalSince(started) < 0.6 else {
            start = p
            started = now
            return
        }
        if abs(p.x-a.x) >= width*0.23 {
            var next = book
            if next.blow(now) {
                journal.direction = p.x < a.x ? -1 : 1
                journal.save(next)
                focused = false
            }
            start = nil
        }
    }

    var body: some View {
        let list = history || c.previewExample == "Past wishes"
        VStack(spacing:12) {
            HStack {
                Text(list ? "Past wishes" : "Dandelion Wish").font(.system(size:22,weight:.medium,design:.serif))
                Spacer()
                Button { history.toggle(); start = nil } label: {
                    Label(list ? "Back" : "Past wishes",systemImage:list ? "arrow.left" : "book")
                        .font(.system(size:13,weight:.medium)).padding(.horizontal,12).frame(height:32)
                        .background(.white.opacity(0.55),in:Capsule())
                }.buttonStyle(.plain)
            }
            if journal.error && !c.isPreview {
                Text("Local storage unavailable. Reopen the app to try again.")
            }
            if c.previewState == .loading || (!c.isPreview && !journal.ready) {
                Bloom(age:3600)
                if !journal.error { Text("Opening your garden…") }
            } else if list {
                if book.wishes.isEmpty {
                    Spacer()
                    Image(systemName:"book").font(.title)
                    Text("Your first wish will appear here.").font(.body)
                    Spacer()
                } else {
                    ScrollView {
                        LazyVStack(alignment:.leading,spacing:10) {
                            ForEach(book.wishes.indices.reversed(),id:\.self) { i in
                                let wish = book.wishes[i]
                                VStack(alignment:.leading,spacing:6) {
                                    Text(wish.date,format:.dateTime.month().day().year().hour().minute()).font(.system(size:12)).opacity(0.8)
                                    Text(wish.text).font(.system(size:17,design:.serif)).fixedSize(horizontal:false,vertical:true)
                                }.frame(maxWidth:.infinity,alignment:.leading).padding(14)
                                    .background(.white.opacity(0.52),in:RoundedRectangle(cornerRadius:14))
                            }
                        }
                    }
                }
            } else {
                TimelineView(.explicit(book.ticks(Date()))) { tick in
                    let sample = c.previewExample
                    let age = c.isPreview ? (sample == "Growing" ? 1400.0 : sample == "Breeze" ? 1.65 : 3600.0) : book.age(Date())
                    VStack(spacing:12) {
                        GeometryReader { g in
                            Group {
                                if age < 6 && !reduced && !c.isPreview {
                                    DMAnimation(c,fps:24) { _ in
                                        Bloom(age:book.age(Date()),direction:journal.direction)
                                    }
                                } else {
                                    Bloom(age:reduced ? max(age,6) : age)
                                }
                            }.contentShape(Rectangle())
                            .onContinuousHover { phase in
                                switch phase {
                                case .active(let p): sweep(p,width:g.size.width)
                                case .ended: start = nil
                                }
                            }
                            .gesture(DragGesture(minimumDistance:0).onChanged { v in sweep(v.location,width:g.size.width) }.onEnded { _ in start = nil })
                        }
                        if age >= 3600 {
                            HStack {
                                TextField("",text:Binding(get:{book.draft},set:{ s in
                                    var next = book
                                    next.edit(s)
                                    journal.save(next)
                                }),prompt:Text("Make a wish…").foregroundColor(ink.opacity(0.7)))
                                .textFieldStyle(.plain).font(.system(size:16,design:.serif)).focused($focused)
                                .disabled(journal.error)
                                Text("\(book.draft.count)/80").font(.system(size:12)).monospacedDigit()
                            }.padding(.horizontal,16).frame(height:46).background(.white.opacity(0.78),in:Capsule())
                            .onAppear { focused = true }
                            Label("Sweep across the flower to send your wish",systemImage:"wind")
                                .font(.system(size:13))
                        } else {
                            VStack(spacing:6) {
                                Text(age < 6 ? "Wish sent" : "Growing back").font(.system(size:20,design:.serif))
                                Text("Next wish in \(Int(ceil((3600-age)/60))) min").font(.system(size:13))
                            }.frame(height:74)
                        }
                    }
                }
            }
        }.foregroundStyle(ink).tint(ink).padding(18).frame(maxWidth:.infinity,maxHeight:.infinity)
            .background(sky).environment(\.colorScheme,.light).environment(\.locale,Locale(identifier:"en_US"))
    }
}
