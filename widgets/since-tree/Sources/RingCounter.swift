import DockMagicKit
import SwiftUI
import Combine

struct RingCounter: DockWidget {
    let id = "ring-counter"
    let name = "Ring Counter"
    let symbol = "circle.circle"
    var tileChrome: TileChrome { .fullBleed }
    var tileWidth: TileWidth { .wide }
    var handlesGlyphTier: Bool { true }
    var previewStates: [PreviewState] { [.empty, .loading, .failed] }
    var popupSizing: PopupSizing {
        let size = CGSize(width: 556, height: 422)
        return PopupSizing(preferred: size, min: size, max: size)
    }
    func tile(_ c: TileContext) -> some View { WoodTile(c:c) }
    func popup(_ c: PopupContext) -> some View { Grove(c:c) }
}

enum Dates {
    static var cal: Calendar { Calendar(identifier:.gregorian) }
    static func key(_ date:Date) -> String {
        let v = cal.dateComponents([.year,.month,.day], from:date)
        return String(format:"%04d-%02d-%02d",v.year!,v.month!,v.day!)
    }
    static func parse(_ key:String) -> Date? {
        let p = key.split(separator:"-").compactMap { Int($0) }
        guard p.count == 3, (1...9999).contains(p[0]), (1...12).contains(p[1]), (1...31).contains(p[2]),
              let d = cal.date(from:DateComponents(year:p[0],month:p[1],day:p[2])), self.key(d) == key else { return nil }
        return d
    }
    static func label(_ date:Date) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier:"en_US_POSIX")
        f.dateFormat = "MMM d, yyyy"
        return f.string(from:date)
    }
    static func milestone(_ days:Int) -> Int {
        let step = days < 100 ? 10 : 100
        return (days / step + 1) * step
    }
}

struct Stump: Codable, Identifiable {
    var id = UUID()
    var name:String
    var start:String
    var notes:[Int:String] = [:]
    var date:Date { Dates.parse(start) ?? Date() }
    func month(_ n:Int) -> Date { Dates.cal.date(byAdding:.month,value:n,to:date)! }
    func age(_ now:Date) -> (days:Int, months:Int) {
        let cal = Dates.cal
        let end = cal.startOfDay(for:now)
        let days = max(0,cal.dateComponents([.day],from:date,to:end).day ?? 0)
        let m = max(0,(cal.component(.year,from:end)-cal.component(.year,from:date))*12 + cal.component(.month,from:end)-cal.component(.month,from:date))
        return (days, m > 0 && month(m) > end ? m-1 : m)
    }
}
struct Book: Codable {
    var trees:[Stump] = []
    var index = 0
    var draft = ""
    var day = ""
    var editing = false
    var current:Stump? { trees.indices.contains(index) ? trees[index] : nil }
    mutating func add(_ now:Date) {
        let title = draft.trimmingCharacters(in:.whitespacesAndNewlines)
        guard !title.isEmpty, let start = Dates.parse(day), start <= now else { return }
        index = trees.count
        trees.append(Stump(name:title,start:day))
        draft = ""
        day = ""
        editing = false
    }
    static func sample(_ state:PreviewState?) -> Book {
        if state == .empty || state == .loading || state == .failed { return Book() }
        return Book(trees:[Stump(name:"New home",start:"2025-05-03",notes:[7:"First snowfall"]),Stump(name:"Adoption day",start:"2026-07-02"),Stump(name:"Morning walks",start:"2026-11-09")])
    }
}
@MainActor final class Ledger: ObservableObject {
    static let shared = Ledger()
    @Published var ready = false
    @Published var error = false
    @Published var book = Book() { didSet { if ready { save() } } }
    private var loading = false
    private var saving = false
    private var dirty = false
    func load() async {
        guard !ready && !loading else { return }
        loading = true
        defer { loading = false }
        error = false
        do {
            if let raw = try await DM.storageGet("ring-book") {
                book = try JSONDecoder().decode(Book.self,from:Data(raw.utf8))
            }
            ready = true
        } catch { self.error = true }
    }
    func save() {
        dirty = true
        guard !saving else { return }
        saving = true
        Task {
            defer { saving = false }
            do {
                while dirty {
                    dirty = false
                    try await DM.storageSet("ring-book",String(decoding:try JSONEncoder().encode(book),as:UTF8.self))
                }
                error = false
            } catch { self.error = true }
        }
    }
}

func timber(_ hex:Int) -> Color {
    Color(red:Double(hex >> 16)/255,green:Double(hex >> 8 & 255)/255,blue:Double(hex & 255)/255)
}
let cream = timber(0xffecd0), honey = timber(0xffbf77), ink = timber(0x482311)
let sampleDay = Dates.parse("2026-12-23")!

struct Slice:View, Animatable {
    var months:Int
    var marked:[Int]
    var progress:Double
    var animatableData:Double {
        get { progress }
        set { progress = newValue }
    }
    var body:some View {
        Canvas { ctx,size in
            let r = min(size.width,size.height)*0.47
            let big = r > 70
            let steps = big ? (months > 120 ? 96 : 200) : 48
            ctx.translateBy(x:size.width/2,y:size.height/2)
            func point(_ a:Double,_ t:Double,_ bark:Double = 0) -> CGPoint {
                let w = 1 + 0.023*sin(3*a+t)+0.019*cos(5*a-2*t)+0.01*sin(9*a+t)+0.006*sin(15*a)+bark*(sin(29*a)+cos(41*a))
                return CGPoint(x:r*(cos(a)*t*w-0.033*(1-t)),y:r*(sin(a)*t*w+0.025*(1-t)))
            }
            func loop(_ t:Double,_ bark:Double = 0) -> Path {
                Path { p in
                    for i in 0...steps {
                        let q = point(Double(i)*2 * .pi/Double(steps),t,bark)
                        if i == 0 { p.move(to:q) } else { p.addLine(to:q) }
                    }
                    p.closeSubpath()
                }
            }
            ctx.fill(loop(1,0.012),with:.color(timber(0x562c1a)))
            for i in 0..<(big ? 95 : 24) {
                let a = Double(i)*2.4
                var p = Path()
                p.move(to:point(a,0.86))
                p.addLine(to:point(a+0.023,0.97+0.02*sin(a*5)))
                ctx.stroke(p,with:.color(timber(i%2 == 0 ? 0x8c4822 : 0xb97139)),lineWidth:r*0.032)
            }
            ctx.fill(loop(0.906),with:.linearGradient(Gradient(colors:[timber(0xffdfa1),timber(0xe59750),timber(0xffce83)]),startPoint:CGPoint(x:-r*0.6,y:-r),endPoint:CGPoint(x:r*0.8,y:r)))
            let inner = big ? 0.421 : 0.55
            let visible = months
            let pitch = (0.882-inner)/Double(max(1,visible))
            func radius(_ m:Int) -> Double { inner + (0.882-inner)*Double(m)/Double(max(1,months)) }
            if big {
                for i in 0..<430 {
                    let a = Double(i)*2.4
                    let t = 0.42+0.45*abs(sin(Double(i)*7.31))
                    var p = Path()
                    p.move(to:point(a,t))
                    p.addLine(to:point(a+0.06,t))
                    ctx.stroke(p,with:.color(ink.opacity(0.13)),lineWidth:0.65)
                }
            }
            let dense = Double(months) > r*0.45
            let width = min(big ? 1.15 : 0.72,pitch*r*0.52)
            for i in 0..<visible {
                let f = min(1,max(0,progress*Double(visible)-Double(i)))
                if f == 0 { break }
                let t = inner + pitch*(Double(i)+0.76+0.11*sin(Double(i)*4)+0.19*f)
                if !dense { ctx.stroke(loop(t-0.009),with:.color(cream.opacity(f*0.76)),lineWidth:big ? 1.6 : 0.6) }
                ctx.stroke(loop(t),with:.color(ink.opacity(f*(0.55+0.16*cos(Double(i))))),lineWidth:width)
            }
            if big {
                for a in [0.46,2.47,4.12,5.49] {
                    var p = Path()
                    p.move(to:point(a,0.93))
                    p.addLine(to:point(a+0.02,0.81))
                    p.addLine(to:point(a-0.015,0.78))
                    p.addLine(to:point(a,0.66+0.09*sin(a*3)))
                    p.addLine(to:point(a+0.042,0.9))
                    ctx.fill(p,with:.color(ink.opacity(0.84)))
                }
                for m in marked where m > 0 && Double(m) <= progress*Double(months) {
                    let q = point(5.04,radius(m)+pitch*(-0.05+0.11*sin(Double(m-1)*4)))
                    ctx.fill(Path(ellipseIn:CGRect(x:q.x-5,y:q.y-5,width:10,height:10)),with:.color(ink))
                    ctx.fill(Path(ellipseIn:CGRect(x:q.x-3,y:q.y-3,width:6,height:6)),with:.color(cream))
                }
            }
            ctx.fill(loop(inner),with:.color(timber(0xffda99)))
        }
    }
}

struct WoodTile:View {
    let c:TileContext
    @ObservedObject var store = Ledger.shared
    var body:some View {
        TimelineView(.periodic(from:.now,by:60)) { tick in
            let tree = (c.isPreview ? Book.sample(c.previewState) : store.book).current
            let age = tree?.age(c.isPreview ? sampleDay : tick.date)
            let tiny = c.tier == .glyph
            let small = c.tier == .compact
            let h = min(c.size.width,c.size.height)
            let value = age.map { String($0.days) } ?? ""
            let loading = c.isPreview ? c.previewState == .loading : !store.ready
            let failed = c.isPreview ? c.previewState == .failed : store.error
            let title = failed ? "Retry" : loading ? "Loading" : "Start"
            let font = min(h*0.31,max(10,(c.size.width-9)/Double(max(1,value.count))*1.45))
            ZStack {
                Slice(months:age?.months ?? 3,marked:[],progress:1)
                    .scaleEffect(x:min(1.42,(c.size.width-3)/h),y:1)
                VStack(spacing:small ? -2 : -1) {
                    if tree != nil {
                        Text(value).font(.system(size:max(small ? 13 : 10,font),weight:.bold,design:.serif)).monospacedDigit()
                            .tracking(value.count >= 5 && h < 40 ? -0.55 : 0)
                            .fixedSize()
                            .scaleEffect(x:min(1,(c.size.width-9)/(Double(max(value.count,1))*max(small ? 13 : 10,font)*0.65)),y:1)
                            .frame(width:min(c.size.width-9,Double(max(value.count,1))*max(small ? 13 : 10,font)*0.65))
                        if !tiny { Text(age?.days == 1 ? "day" : "days").font(.system(size:max(10,h*0.16),weight:.semibold)) }
                    } else {
                        Image(systemName:failed ? "arrow.clockwise" : loading ? "hourglass" : "leaf.fill").font(.system(size:h*0.3))
                        if !tiny { Text(loading && small ? "Wait" : title).font(.system(size:loading ? 10 : max(10,h*0.18),weight:.bold)) }
                    }
                }
                .fixedSize().padding(.horizontal,2)
                .background(timber(0xffda99),in:RoundedRectangle(cornerRadius:h*0.23))
                .foregroundStyle(ink)
            }
            .padding(1)
            .brightness(c.isPressed ? -0.15 : c.isHovered ? 0.09 : 0)
            .scaleEffect(c.isPressed ? 0.92 : 1)
            .background(cream.opacity(c.isPopupOpen ? 0.21 : c.isHovered ? 0.1 : 0),in:RoundedRectangle(cornerRadius:10))
            .tileValue(tree.map { $0.name + ", " + value + " days" } ?? title)
        }.task { if !c.isPreview { await store.load() } }
    }
}

struct Grove:View {
    let c:PopupContext
    @ObservedObject var store = Ledger.shared
    @Environment(\.accessibilityReduceMotion) var reduced
    @State private var ring:Int?
    @State private var progress = 0.0
    @State private var rename = false
    var book:Book { c.isPreview ? Book.sample(c.previewState) : store.book }
    var body:some View {
        TimelineView(.periodic(from:.now,by:60)) { tick in
            let now = c.isPreview ? sampleDay : tick.date
            let failed = c.isPreview ? c.previewState == .failed : store.error
            let ready = c.isPreview ? !(failed || c.previewState == .loading) : store.ready
            VStack(spacing:14) {
                HStack {
                    Image(systemName:"leaf.fill").foregroundStyle(honey)
                    Text("Ring Counter").font(.system(size:21,weight:.bold,design:.serif))
                    Spacer()
                    if ready && failed {
                        Button("Unsaved · Retry") { store.save() }
                    }
                    if ready && book.current != nil {
                        Button(book.editing ? "Back" : "Add stump") {
                            store.book.editing.toggle()
                            if book.editing && book.day.isEmpty { store.book.day = Dates.key(now) }
                        }.buttonStyle(.borderedProminent)
                    }
                }
                if !ready {
                    Spacer()
                    Slice(months:5,marked:[],progress:1).frame(width:150,height:150)
                    Text(failed ? "Couldn’t open your stumps" : "Loading your stumps").font(.headline)
                    if failed { Button("Try again") { Task { await store.load() } } }
                    Spacer()
                } else if let tree = book.current, !book.editing {
                    HStack(spacing:18) {
                        detail(tree,now).frame(width:248)
                        VStack(alignment:.leading,spacing:10) {
                            Text("Next milestones").font(.headline).foregroundStyle(honey)
                            ScrollView {
                                LazyVStack(spacing:6) {
                                    ForEach(book.trees.indices,id:\.self) { i in
                                        row(i,now)
                                    }
                                }
                            }
                            carving(tree,now)
                        }
                    }
                } else {
                    Spacer()
                    Slice(months:6,marked:[],progress:c.isPreview || reduced ? 1 : progress).onAppear { reveal(6) }.frame(width:116,height:116)
                    Text(book.trees.isEmpty ? "Start your first stump" : "Start another stump").font(.system(size:19,weight:.bold,design:.serif))
                    Text("One ring grows for every full month since your date.").foregroundStyle(cream.opacity(0.8))
                    TextField("Name your stump",text:Binding(get:{book.draft},set:{store.book.draft = String($0.prefix(36))}))
                        .textFieldStyle(.roundedBorder).frame(width:280)
                    DatePicker("Start date",selection:Binding(get:{ Dates.parse(book.day) ?? now },set:{ store.book.day = Dates.key($0) }),in:Dates.parse("0001-01-01")!...now,displayedComponents:.date)
                    Button("Add stump") {
                        if book.day.isEmpty { store.book.day = Dates.key(now) }
                        store.book.add(now)
                        ring = nil
                        rename = false
                    }.buttonStyle(.borderedProminent).disabled(book.draft.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty)
                    Spacer()
                }
            }
            .padding(18).frame(maxWidth:.infinity,maxHeight:.infinity)
            .background(LinearGradient(colors:[timber(0x38271f),timber(0x1c1513)],startPoint:.topLeading,endPoint:.bottomTrailing))
            .foregroundStyle(cream).tint(timber(0xa65326)).environment(\.locale,Locale(identifier:"en_US"))
        }.task { if !c.isPreview { await store.load() } }
    }

    func row(_ i:Int,_ now:Date) -> some View {
        let tree = book.trees[i]
        let age = tree.age(now)
        let next = Dates.milestone(age.days)
        let date = Dates.cal.date(byAdding:.day,value:next,to:tree.date)!
        return Button {
            ring = nil
            rename = false
            store.book.index = i
        } label: {
            HStack(spacing:9) {
                Slice(months:age.months,marked:[],progress:c.isPreview || reduced ? 1 : progress).frame(width:37,height:37)
                VStack(alignment:.leading,spacing:3) {
                    Text(tree.name.isEmpty ? "Untitled" : tree.name).font(.system(size:14,weight:.semibold)).lineLimit(1)
                    Text("\(next) days · \(Dates.label(date))").font(.system(size:12)).foregroundStyle(cream.opacity(0.85))
                }
                Spacer(minLength:0)
                if i == book.index { Image(systemName:"checkmark").foregroundStyle(honey) }
            }.padding(9).background(honey.opacity(i == book.index ? 0.17 : 0.055),in:RoundedRectangle(cornerRadius:12))
        }.buttonStyle(.plain)
    }

    func reveal(_ months:Int) {
        guard !reduced && !c.isPreview else { return }
        progress = 0
        withAnimation(.easeOut(duration:min(1.8,0.45+Double(months)*0.055))) { progress = 1 }
    }

    func detail(_ tree:Stump,_ now:Date) -> some View {
        let age = tree.age(now)
        return VStack(spacing:9) {
            ZStack {
                Slice(months:age.months,marked:Array(tree.notes.keys)+(ring.map { [$0] } ?? []),progress:c.isPreview || reduced ? 1 : progress)
                VStack(spacing:0) {
                    Text(String(age.days)).font(.system(size:age.days >= 10000 ? 19 : age.days >= 1000 ? 30 : 39,weight:.bold,design:.serif))
                    Text(age.days == 1 ? "day" : "days").font(.system(size:14,weight:.semibold,design:.serif))
                }.foregroundStyle(ink).padding(3).background(timber(0xffda99),in:Capsule())
            }.frame(width:248,height:248).id(tree.id)
            .onAppear { reveal(age.months) }
            HStack {
                if rename {
                    TextField("Name",text:Binding(get:{tree.name},set:{store.book.trees[book.index].name = String($0.prefix(36))})).textFieldStyle(.roundedBorder).onSubmit { rename = false }
                    Button("Done") { rename = false }
                } else {
                    Button { rename = true } label: {
                        HStack {
                            Text(tree.name.isEmpty ? "Untitled" : tree.name).font(.system(size:19,weight:.bold,design:.serif)).lineLimit(1)
                            Image(systemName:"pencil").foregroundStyle(honey)
                        }
                    }.buttonStyle(.plain).help("Rename stump")
                }
            }.frame(height:27)
            Text("Since " + Dates.label(tree.date)).font(.system(size:14))
            Text(age.months == 1 ? "1 monthly ring" : "\(age.months) monthly rings").foregroundStyle(honey)
        }
    }

    func carving(_ tree:Stump,_ now:Date) -> some View {
        let count = tree.age(now).months
        let m = min(count,ring ?? tree.notes.keys.max() ?? count)
        return VStack(alignment:.leading,spacing:9) {
            HStack {
                Image(systemName:"pencil.tip")
                Text("Carved notes").font(.headline)
                Spacer()
                if !tree.notes.isEmpty {
                    Menu("Notes") {
                        ForEach(tree.notes.keys.sorted(),id:\.self) { n in
                            Button("Ring \(n) · \(tree.notes[n] ?? "")") { ring = n }
                        }
                    }.fixedSize()
                }
            }.foregroundStyle(honey)
            if count > 0 {
                HStack(spacing:5) {
                    Text("Ring")
                    TextField("Ring", value:Binding(get:{m},set:{ring = min(count,max(1,$0))}),format:.number.grouping(.never))
                        .frame(width:45).textFieldStyle(.roundedBorder)
                    Text(Dates.label(tree.month(m))).font(.system(size:12))
                    Spacer(minLength:0)
                    Stepper("Ring",value:Binding(get:{m},set:{ring = $0}),in:1...count).labelsHidden()
                }
                TextField("Carve a short note",text:Binding(get:{tree.notes[m] ?? ""},set:{ s in
                    store.book.trees[book.index].notes[m] = s.isEmpty ? nil : String(s.prefix(64))
                    ring = m
                })).textFieldStyle(.roundedBorder).font(.system(size:15,design:.serif))
            } else {
                Text("Your first ring will be ready to carve on " + Dates.label(tree.month(1)) + ".").fixedSize(horizontal:false,vertical:true)
            }
        }.padding(12).background(honey.opacity(0.09),in:RoundedRectangle(cornerRadius:12))
    }
}
