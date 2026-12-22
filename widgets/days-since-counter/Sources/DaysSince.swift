import DockMagicKit
import SwiftUI

struct DaysSince: DockWidget {
    let id = "days-since"
    let name = "Days Since"
    let symbol = "calendar"
    var handlesGlyphTier: Bool { true }
    var tileWidth: TileWidth { .wide }
    var tileChrome: TileChrome { .fullBleed }
    var popupSizing: PopupSizing {
        let size = CGSize(width: 376, height: 450)
        return PopupSizing(preferred: size, min: size, max: size)
    }
    var previewStates: [PreviewState] { [.empty, .loading, .failed] }
    var previewExamples: [String] { ["Reset", "New sign", "Long streak"] }
    func tile(_ c: TileContext) -> some View { SignTile(c: c) }
    func popup(_ c: PopupContext) -> some View { Panel(c: c) }
}

// Store a civil date as a day number, independent of the current time zone.
struct Day: Codable, Equatable {
    var number: Int
    static var utc: Calendar {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 0)!
        return cal
    }
    init(_ date: Date, zone: TimeZone = .current) {
        var local = Self.utc
        local.timeZone = zone
        let parts = local.dateComponents([.year,.month,.day], from: date)
        number = Int(Self.utc.date(from: parts)!.timeIntervalSince1970 / 86400)
    }
    var date: Date { Date(timeIntervalSince1970: Double(number) * 86400) }
    var title: String {
        var style = Date.FormatStyle.dateTime.month(.abbreviated).day().year().locale(Locale(identifier:"en_US"))
        style.timeZone = Self.utc.timeZone
        return date.formatted(style)
    }
}

struct Reset: Codable {
    let end: Day
    let days: Int
}

struct Sign: Codable, Identifiable {
    var id = UUID()
    var label: String
    var start: Day
    var history: [Reset] = []
    func count(_ today: Day) -> Int { max(0, today.number - start.number) }
    func record(_ today: Day) -> Int { max(count(today), history.map(\.days).max() ?? 0) }
    mutating func reset(_ today: Day) {
        history.append(Reset(end: today, days: count(today)))
        start = today
    }
}

struct Book: Codable {
    var signs: [Sign] = []
    var selected = 0
    var draft = ""
    var draftDay: Day?
    var current: Sign? { signs.indices.contains(selected) ? signs[selected] : nil }
    var clean: String { String(draft.trimmingCharacters(in: .whitespacesAndNewlines).prefix(24)) }
    mutating func add(_ today: Day) {
        guard !clean.isEmpty else { return }
        selected = signs.count
        let start = (draftDay?.number ?? today.number) <= today.number ? draftDay ?? today : today
        signs.append(Sign(label: clean, start: start))
        draft = ""
        draftDay = nil
    }
    func encoded() throws -> String { String(decoding: try JSONEncoder().encode(self), as: UTF8.self) }
    static func parse(_ raw: String?) throws -> Book {
        guard let raw else { return Book() }
        let book = try JSONDecoder().decode(Book.self, from: Data(raw.utf8))
        guard book.selected == 0 || book.current != nil else { throw CocoaError(.coderReadCorrupt) }
        return book
    }
    static func sample(_ long: Bool) -> Book {
        let today = Day(.now)
        func ago(_ n: Int) -> Day { Day(today.date.addingTimeInterval(-86400 * Double(n)), zone: Day.utc.timeZone) }
        let n = long ? 12345 : 42
        let resets = [Reset(end: ago(n+91), days: 18), Reset(end: ago(n+64), days: 27), Reset(end: ago(n), days: 64)]
        return Book(signs: [Sign(label: long ? "Watering the cactus" : "All-nighter", start: ago(n), history: resets),Sign(label:"Watering", start:ago(5))])
    }
}

@MainActor final class Ledger: ObservableObject {
    static let shared = Ledger()
    @Published var book = Book()
    @Published var ready = false
    @Published var failed = false
    private var busy = false
    private let key = "days-since-v1"
    func load() async {
        guard !ready, !busy else { return }
        busy = true
        failed = false
        defer { busy = false }
        do {
            book = try Book.parse(try await DM.storageGet(key))
            ready = true
        } catch { failed = true }
    }
    private var revision = 0
    func save() {
        revision += 1
        guard !busy else { return }
        busy = true
        Task {
            defer { busy = false }
            while true {
                let writing = revision
                do {
                    try await DM.storageSet(key, book.encoded())
                    failed = false
                } catch { failed = true }
                if writing == revision { break }
            }
        }
    }
}

private let green = Color(red:0.01, green:0.38, blue:0.235)
private let ink = Color(red:0.055, green:0.105, blue:0.095)
private let enamel = Color(red:0.97, green:0.974, blue:0.94)
private let mint = Color(red:0.47, green:0.94, blue:0.72)
private func duration(_ n: Int) -> String { "\(n) " + (n == 1 ? "day" : "days") }

private struct Plates: View {
    let value: String
    let height: CGFloat
    let trigger: String
    @State private var tilted = false
    @Environment(\.accessibilityReduceMotion) var reduced
    var body: some View {
        let tab = height > 19 ? height * 0.14 : 0
        HStack(spacing: max(1,height * 0.045)) {
            ForEach(Array(value.enumerated()), id: \.offset) { i, digit in
                Text(String(digit))
                    .font(.system(size:max(11,(height-tab)*0.81),weight:.black,design:.rounded).monospacedDigit())
                    .foregroundStyle(.white)
                    .frame(width:max(9,height*0.63), height:height-tab)
                    .background(LinearGradient(colors:[ink.opacity(0.89),ink], startPoint:.top,endPoint:.bottom), in: RoundedRectangle(cornerRadius:height*0.08))
                    .shadow(color:.black.opacity(0.26),radius:height*0.018,y:height*0.025)
                    .padding(.top,tab)
                    .overlay(alignment:.top) {
                        if tab > 0 {
                            HStack(spacing:height*0.28) {
                                ForEach(0..<2) { _ in
                                    Capsule().fill(LinearGradient(colors:[.gray,.white,.gray], startPoint:.leading,endPoint:.trailing))
                                        .frame(width:height*0.065,height:tab*1.25)
                                        .shadow(color:.black.opacity(0.6),radius:0.5)
                                }
                            }
                        }
                    }
                    .rotation3DEffect(.degrees(tilted ? 24 : 0),axis:(x:1,y:0,z:0),anchor:.top,perspective:0.45)
                    .animation(reduced ? nil : .interpolatingSpring(stiffness:115,damping:7).delay(Double(i)*0.055),value:tilted)
            }
        }
        .onChange(of: trigger + value, initial:true) { _,_ in
            guard !reduced else { return }
            tilted = true
        }
        .task(id:tilted) {
            if tilted {
                try? await Task.sleep(for:.milliseconds(150))
                if !Task.isCancelled { tilted = false }
            }
        }
    }
}

private struct SignTile: View {
    func caption(_ label:String,_ width:CGFloat,_ height:CGFloat,_ tint:Color) -> some View {
        ViewThatFits(in:.horizontal) {
            Text(label).fixedSize()
            Text(String(label.split(separator:" ").first ?? "Days")).fixedSize()
            Text("Days").fixedSize()
        }
        .font(.system(size:max(10,min(16,height*0.76)),weight:.bold).width(.condensed))
        .frame(width:width-6,height:height)
        .foregroundStyle(tint).frame(width:width)
    }
    let c: TileContext
    @ObservedObject var store = Ledger.shared
    var body: some View {
        TimelineView(.periodic(from:.now,by:60)) { time in
            let sign: Sign? = c.isPreview ? (c.previewState == .empty || c.previewState == .loading || c.previewState == .failed ? nil : Book.sample(c.previewExample == "Long streak").current) : store.book.current
            let w = c.size.width - 4
            let h = c.size.height - 4
            let full = h >= 49
            let tiny = h < 30 || w < 34
            let color = c.isPopupOpen ? ink : c.isHovered ? green.opacity(0.8) : green
            VStack(spacing:0) {
                if full || (sign == nil && !tiny) {
                    Group {
                        if w >= 67 && h >= 34 { Text("DAYS SINCE") }
                        else if w >= 36 && h >= 34 { Text("DAYS") }
                        else { Color.clear }
                    }
                    .font(.system(size:max(10,min(w*0.15,h*0.19)),weight:.black).width(.condensed))
                    .frame(width:w,height:tiny ? 0 : h < 34 || w < 36 ? 4 : h*0.32)
                    .foregroundStyle(.white).background(color)
                } else if tiny && sign != nil { color.frame(height:3) }
                if let sign {
                    let digits = String(sign.count(Day(time.date)))
                    if !tiny && !full { caption(sign.label,w,14,.white).background(color) }
                    let space = tiny ? h-6 : full ? h*0.41 : h-17
                    let plateHeight = min(space,(w-5)/(CGFloat(digits.count)*0.69))
                    Group {
                        if plateHeight < 13 {
                            Text(digits).font(.system(size:12,weight:.black).width(.compressed))
                                .fixedSize().scaleEffect(x:min(1,(w-6)/(CGFloat(digits.count)*6.5)),y:1)
                                .frame(width:w-4,height:14).foregroundStyle(.white)
                                .background(ink,in:RoundedRectangle(cornerRadius:2))
                        } else {
                            Plates(value:digits,height:plateHeight,trigger:"\(c.isHovered)\(c.isPopupOpen)\(sign.label)")
                        }
                    }.frame(maxHeight:.infinity)
                    if full { caption(sign.label,w,h*0.24,ink) }
                } else {
                    let loading = c.isPreview ? c.previewState == .loading : !store.ready && !store.failed
                    let error = c.isPreview ? c.previewState == .failed : store.failed
                    HStack(spacing:3) {
                        Image(systemName:error ? "exclamationmark.triangle" : loading ? "clock" : "calendar.badge.plus")
                        if w >= 62 && !tiny { Text(error ? "Retry" : loading ? "Loading" : "Add sign") }
                    }
                    .font(.system(size:tiny ? 13 : max(11,min(15,w*0.145+1)),weight:.bold).width(.condensed))
                    .foregroundStyle(tiny ? Color.white : green).frame(maxWidth:.infinity,maxHeight:.infinity).background(tiny ? color : enamel)
                }
            }
            .frame(width:w,height:h)
            .background(enamel)
            .clipShape(RoundedRectangle(cornerRadius:h*0.13))
            .overlay(RoundedRectangle(cornerRadius:h*0.13).strokeBorder(c.isPopupOpen ? mint : .white.opacity(0.65),lineWidth:c.isPopupOpen ? 2 : 0.7))
            .scaleEffect(c.isPressed ? 0.91 : c.isHovered ? 1.025 : 1)
            .frame(width:c.size.width,height:c.size.height)
        }.task { if !c.isPreview { await store.load() } }
    }
}

private struct Panel: View {
    let c: PopupContext
    @ObservedObject var store = Ledger.shared
    @State private var adding = false
    @State private var confirming: UUID?
    var book: Book { c.isPreview ? (c.previewState == .empty ? Book() : Book.sample(c.previewExample == "Long streak")) : store.book }
    var body: some View {
        TimelineView(.periodic(from:.now, by:60)) { time in
            VStack(spacing:14) {
                if c.isPreview ? c.previewState == .failed : store.failed {
                    Spacer()
                    Image(systemName:"exclamationmark.triangle").font(.largeTitle)
                    Text(store.ready ? "Changes couldn’t be saved" : "Couldn’t read your signs")
                    Button("Try again") {
                        if store.ready { store.save() } else { Task { await store.load() } }
                    }
                    Spacer()
                } else if c.isPreview ? c.previewState == .loading : !store.ready {
                    Spacer()
                    Image(systemName:"calendar").font(.largeTitle).foregroundStyle(mint)
                    Text("Loading signs").font(.headline)
                    Spacer()
                } else if let sign = book.current, !adding, c.previewExample != "New sign" {
                    HStack {
                        Menu {
                            ForEach(Array(book.signs.enumerated()),id:\.element.id) { i,s in
                                Button(s.label + " · " + duration(s.count(Day(time.date)))) {
                                    confirming = nil
                                    store.book.selected = i
                                    store.save()
                                }
                            }
                        } label: { Label("My signs (\(book.signs.count))",systemImage:"rectangle.stack") }
                        .fixedSize()
                        Spacer()
                        Button { adding = true; confirming = nil } label: { Label("New sign",systemImage:"plus") }
                        .keyboardShortcut("n")
                    }
                    board(sign.label, String(sign.count(Day(time.date))))
                    if confirming == sign.id || c.previewExample == "Reset" {
                        Text("Reset this sign to zero?").font(.headline)
                        Text("This streak will stay in your history.").foregroundStyle(.secondary)
                        HStack {
                            Button("Cancel") { confirming = nil }
                            Button("Confirm reset") {
                                guard store.book.current?.id == confirming else { return }
                                let i = store.book.selected
                                store.book.signs[i].reset(Day(.now))
                                store.save()
                                confirming = nil
                            }.buttonStyle(.borderedProminent).tint(.red)
                        }
                        Spacer()
                    } else {
                        details(sign,Day(time.date))
                    }
                } else {
                    editor
                }
            }
            .padding(18).frame(width:c.size.width,height:c.size.height)
            .background(Color(red:0.084,green:0.126,blue:0.119))
            .preferredColorScheme(.dark)
        }.task {
            if !c.isPreview {
                await store.load()
                adding = !store.book.draft.isEmpty || store.book.draftDay != nil
            }
        }
    }

    func board(_ title: String,_ value: String) -> some View {
        VStack(spacing:0) {
            Text("DAYS SINCE").tracking(2).font(.system(size:21,weight:.black))
                .foregroundStyle(.white).frame(maxWidth:.infinity).frame(height:37).background(green)
            Plates(value:value,height:min(90,430/CGFloat(value.count)),trigger:title)
                .frame(height:96)
            Text(title).font(.system(size:21,weight:.heavy).width(.condensed))
                .minimumScaleFactor(0.55).lineLimit(1).foregroundStyle(ink)
                .padding(.horizontal,26).frame(height:34).padding(.bottom,6)
        }
        .background(LinearGradient(colors:[.white,enamel,Color(white:0.86)],startPoint:.topLeading,endPoint:.bottomTrailing))
        .overlay {
            VStack {
                ForEach(0..<2) { row in
                    if row == 1 { Spacer() }
                    HStack {
                        ForEach(0..<2) { col in
                            if col == 1 { Spacer() }
                            Circle().fill(LinearGradient(colors:[.white,.gray],startPoint:.top,endPoint:.bottom))
                                .frame(width:8,height:8).shadow(color:.black.opacity(0.6),radius:1,y:1)
                                .overlay(Rectangle().fill(ink.opacity(0.7)).frame(width:5,height:1).rotationEffect(.degrees(col == row ? 35 : -25)))
                        }
                    }
                }
            }.padding(12)
        }
        .clipShape(RoundedRectangle(cornerRadius:11))
        .overlay(RoundedRectangle(cornerRadius:11).strokeBorder(.white.opacity(0.42)))
    }

    @ViewBuilder func details(_ sign:Sign,_ today:Day) -> some View {
        HStack {
            VStack(alignment:.leading,spacing:4) {
                Label("Record · " + duration(sign.record(today)), systemImage:"trophy.fill").foregroundStyle(mint).font(.headline)
                Text("Started " + sign.start.title).foregroundStyle(.secondary)
            }
            Spacer()
            Button { confirming = sign.id } label: { Label("Reset",systemImage:"arrow.counterclockwise") }
                .controlSize(.large)
        }
        Divider()
        HStack {
            Text("Past resets").font(.headline)
            Spacer()
            Text(String(sign.history.count)).foregroundStyle(.secondary)
        }
        if sign.history.isEmpty {
            Text("Your first reset will appear here.").foregroundStyle(.secondary).frame(maxHeight:.infinity)
        } else {
            ScrollView {
                LazyVStack(spacing:8) {
                    ForEach(sign.history.indices.reversed(),id:\.self) { i in
                        HStack {
                            Text(sign.history[i].end.title).foregroundStyle(.secondary)
                            Spacer()
                            Text(duration(sign.history[i].days)).monospacedDigit().bold()
                        }
                    }
                }.padding(.trailing,10)
            }
        }
    }

    var editor: some View {
        VStack(alignment:.leading,spacing:13) {
            board(book.clean.isEmpty ? "Your event" : book.clean,String(max(0,Day(.now).number - (book.draftDay ?? Day(.now)).number)))
            Text(book.current == nil ? "Create your first sign" : "Create a sign").font(.title3.bold())
            Text("Use a short label for the Dock.").foregroundStyle(.secondary)
            TextField("All-nighter or watering the cactus",text:Binding(get:{book.draft},set:{
                store.book.draft = String($0.prefix(24))
                store.save()
            })).controlSize(.large)
            DatePicker("Last happened",selection:Binding(get:{
                guard let day = book.draftDay else { return Date.now }
                var cal = Day.utc
                cal.timeZone = .current
                return min(.now,cal.date(from:Day.utc.dateComponents([.year,.month,.day],from:day.date)) ?? .now)
            },set:{ store.book.draftDay = Day($0); store.save() }),in:...Date.now,displayedComponents:.date)
                .environment(\.locale,Locale(identifier:"en_US"))
            Spacer()
            HStack {
                if book.current != nil {
                    Button("Cancel") {
                        store.book.draft = ""
                        store.book.draftDay = nil
                        store.save()
                        adding = false
                    }
                }
                Spacer()
                Button("Create sign") {
                    store.book.add(Day(.now))
                    store.save()
                    adding = false
                }.keyboardShortcut(.defaultAction).buttonStyle(.borderedProminent).tint(green).disabled(book.clean.isEmpty)
            }.controlSize(.large)
        }
    }
}
