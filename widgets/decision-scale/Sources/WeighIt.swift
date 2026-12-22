import DockMagicKit
import SwiftUI
import Combine

struct WeighIt: DockWidget {
    let id = "weigh-it", name = "Weigh It", symbol = "scalemass"
    var handlesGlyphTier: Bool { true }
    var tileWidth: TileWidth { .extraWide }
    var tileChrome: TileChrome { .fullBleed }
    var previewStates: [PreviewState] { [.empty,.loading,.failed] }
    var previewExamples: [String] { ["Chosen"] }
    var popupSizing: PopupSizing {
        let size = CGSize(width: 480,height: 568)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    func tile(_ c: TileContext) -> some View { Face(c:c) }
    func popup(_ c: PopupContext) -> some View { Ledger(c:c) }
}

struct Reason: Identifiable, Codable, Equatable {
    var id = UUID()
    var label: String
    var mass: Int
}
struct Pan: Codable {
    var items = [Reason]()
    var draft = ""
    var mass = 3
    var total: Int { items.reduce(0){ $0 + $1.mass } }
    mutating func add() {
        let label = draft.trimmingCharacters(in:.whitespacesAndNewlines)
        guard !label.isEmpty, (1...5).contains(mass) else { return }
        items.append(Reason(label:label,mass:mass))
        draft = ""
        mass = 3
    }
}
struct Decision: Codable, Identifiable {
    var id = UUID()
    var question = ""
    var left = Pan(), right = Pan()
    var choice = ""
    var title: String {
        let q = question.trimmingCharacters(in:.whitespacesAndNewlines)
        return q.isEmpty ? "New question" : q
    }
    var difference: Int { left.total - right.total }
    var tilt: Double { 22 * tanh(Double(difference)/5) }
    var result: String {
        if difference == 0 { return left.total == 0 ? "Add a reason to either pan" : "Evenly balanced" }
        return (difference > 0 ? "For" : "Against") + " by \(abs(difference))"
    }
    static let example = Decision(question:"Move closer to work?",
        left:Pan(items:[Reason(label:"Shorter commute",mass:5),Reason(label:"Near the park",mass:2)]),
        right:Pan(items:[Reason(label:"Higher rent",mass:4)]))
}
struct Book: Codable {
    var current = Decision()
    var others = [Decision]()
    mutating func select(_ next: Decision) {
        guard next.id != current.id else { return }
        others.removeAll { $0.id == next.id }
        if !current.question.isEmpty || !current.left.items.isEmpty || !current.right.items.isEmpty ||
            !current.left.draft.isEmpty || !current.right.draft.isEmpty || !current.choice.isEmpty {
            others.insert(current,at:0)
        }
        current = next
    }
    func encode() throws -> String { String(decoding:try JSONEncoder().encode(self),as:UTF8.self) }
    static func read(_ raw:String?) throws -> Book {
        guard let raw else { return Book() }
        return try JSONDecoder().decode(Book.self,from:Data(raw.utf8))
    }
}
final class Store: ObservableObject {
    static let shared = Store()
    @Published var book = Book() { didSet { if ready { save() } } }
    @Published var ready = false
    @Published var failed = false
    @Published var unsaved = false
    private var writing = false, dirty = false
    init() { load() }
    func load() {
        failed = false
        Task { @MainActor in
            do {
                book = try Book.read(try await DM.storageGet("decisions"))
                ready = true
            } catch { failed = true }
        }
    }
    func save() {
        dirty = true
        guard !writing else { return }
        writing = true
        Task { @MainActor in
            while dirty {
                dirty = false
                do { try await DM.storageSet("decisions",book.encode()); unsaved = false }
                catch { unsaved = true }
            }
            writing = false
        }
    }
    func display(_ preview:Bool,_ state:PreviewState?,_ example:String?) -> Decision {
        guard preview else { return book.current }
        if state == .empty || state == .loading || state == .failed { return Decision() }
        var d = Decision.example
        if example == "Chosen" { d.choice = "Against" }
        return d
    }
}

let cream = Color(red:1,green:0.954,blue:0.81)
let gold = Color(red:0.99,green:0.79,blue:0.45)
let pine = Color(red:0.025,green:0.115,blue:0.094)
let velvet = RadialGradient(colors:[Color(red:0.16,green:0.34,blue:0.25),pine],center:.init(x:0.5,y:0.3),startRadius:0,endRadius:315)
let brass = LinearGradient(colors:[Color(red:0.53,green:0.28,blue:0.08),gold,cream,gold,Color(red:0.62,green:0.34,blue:0.1),gold],startPoint:.leading,endPoint:.trailing)
let rim = LinearGradient(colors:[cream,gold,Color(red:0.55,green:0.29,blue:0.08)],startPoint:.top,endPoint:.bottom)

struct Weight: View {
    let mass:Int
    var body:some View {
        let w = CGFloat(10 + mass*4)
        VStack(spacing:-1) {
            Capsule().fill(brass).frame(width:w*0.48,height:w*0.25)
            RoundedRectangle(cornerRadius:w*0.14).fill(brass).frame(width:w,height:w*0.78)
                .overlay(alignment:.top){ Capsule().fill(cream.opacity(0.7)).frame(height:1).padding(.horizontal,2) }
        }.shadow(color:.black.opacity(0.6),radius:1,y:1)
    }
}

struct Balance: View, Animatable {
    var tilt:Double
    let decision:Decision
    var mini = false
    var animatableData:Double {
        get { tilt }
        set { tilt = newValue }
    }
    var body:some View {
        GeometryReader { geo in
            let s = min(geo.size.width/400,geo.size.height/180)
            let arm = sqrt(125*125 - tilt*tilt)
            ZStack {
                Canvas { ctx,_ in
                    func line(_ x:Double,_ y:Double,_ u:Double,_ v:Double,_ width:Double,_ color:Color) {
                        var p = Path()
                        p.move(to:.init(x:x,y:y))
                        p.addLine(to:.init(x:u,y:v))
                        ctx.stroke(p,with:.color(color),style:.init(lineWidth:width,lineCap:.round))
                    }
                    func bar(_ x:Double,_ y:Double,_ w:Double,_ h:Double,_ vertical:Bool = false) {
                        let rect = CGRect(x:x-w/2,y:y,width:w,height:h)
                        let path = Path(roundedRect:rect,cornerRadius:min(w,h)/2)
                        let colors:[Color] = mini ? [gold,cream] : [.brown,gold,cream,gold,.brown,gold]
                        ctx.fill(path,with:.linearGradient(Gradient(colors:colors),startPoint:.init(x:rect.minX,y:y),endPoint:.init(x:vertical ? rect.maxX : rect.minX,y:vertical ? y : rect.maxY)))
                    }
                    bar(200,mini ? 20 : 32,mini ? 16 : 12,132,true)
                    bar(200,154,68,mini ? 16 : 9)
                    bar(200,161,96,mini ? 14 : 10)
                    if !mini {
                        for i in -6...6 {
                            let a = Double(i)*0.105
                            let r:Double = i%3 == 0 ? 32 : 36
                            line(200+sin(a)*r,55-cos(a)*r,200+sin(a)*41,55-cos(a)*41,1.6,gold)
                        }
                        line(200,55,200-sin(tilt/36)*29,55-cos(tilt/36)*29,3,cream)
                        for y in [79,85,132,138] { bar(200,Double(y),22,5) }
                        bar(200,142,35,13,true)
                    }
                    for sign in [-1.0,1.0] {
                        let x = 200+sign*arm, y = 55-sign*tilt
                        for side in [-1.0,1.0] {
                            line(x,y+4,x+side*57,y+70,mini ? 9 : 2,gold)
                        }
                        var bowl = Path()
                        bowl.move(to:.init(x:x-61,y:y+70))
                        bowl.addCurve(to:.init(x:x+61,y:y+70),control1:.init(x:x-46,y:y+101),control2:.init(x:x+46,y:y+101))
                        ctx.fill(bowl,with:.linearGradient(Gradient(colors:[gold,.brown,gold,cream,gold,.brown,gold]),startPoint:.init(x:x-61,y:y),endPoint:.init(x:x+61,y:y)))
                        bar(x,y+68,128,mini ? 11 : 5)
                        line(200,55,x,y,mini ? 16 : 8,gold)
                        if !mini { line(200,52,x,y-3,1.6,cream) }
                        bar(x,y-8,16,16,true)
                    }
                    bar(200,42,26,26,true)
                    if !mini { line(200,55,200,55.1,14,pine); line(200,55,200,55.1,7,gold) }
                }
                if !mini {
                    pile(decision.left).position(x:200-arm,y:105+tilt)
                    pile(decision.right).position(x:200+arm,y:105-tilt)
                }
            }
            .frame(width:400,height:180)
            .scaleEffect(s)
            .position(x:geo.size.width/2,y:geo.size.height/2)
        }.allowsHitTesting(false)
    }
    @Environment(\.accessibilityReduceMotion) var reduce
    func pile(_ pan:Pan) -> some View {
        HStack(alignment:.bottom,spacing:2) {
            ForEach(pan.items.suffix(4)) { item in
                Weight(mass:item.mass)
                    .transition(.asymmetric(insertion:.offset(y:-54).combined(with:.opacity),removal:.opacity))
            }
        }.animation(reduce ? nil : .spring(response:0.32,dampingFraction:0.7),value:pan.items)
        .frame(width:104,height:36,alignment:.bottom)
        .scaleEffect(min(1,84/CGFloat(max(1,pan.items.suffix(4).reduce(0){$0+12+4*$1.mass}))),anchor:.bottom)
    }
}

struct Face: View {
    let c:TileContext
    @ObservedObject var store = Store.shared
    @Environment(\.accessibilityReduceMotion) var reduce
    var body:some View {
        let d = store.display(c.isPreview,c.previewState,c.previewExample)
        let failed = c.isPreview ? c.previewState == .failed : store.failed
        let loading = c.isPreview ? c.previewState == .loading : !store.ready
        let title = failed ? "Retry" : loading ? "Loading" : d.title == "New question" ? "Weigh It" : d.title
        let wide = c.size.width > c.size.height*1.7
        let full = c.tier == .full
        let shape = RoundedRectangle(cornerRadius:min(14,c.size.height*0.23))
        let icon = Balance(tilt:d.tilt,decision:d,mini:true)
            .animation(reduce || !c.dockVisible ? nil : .spring(response:0.48,dampingFraction:0.48),value:d.difference)
        let short = failed ? "Retry" : loading ? "Loading" : d.title == "New question" ? "Weigh It" : d.difference == 0 ? "Even" : d.difference > 0 ? "For" : "Against"
        let fontSize:CGFloat = full ? (wide ? 17 : 13) : 13
        let label = Text(full ? title : short)
            .font(.system(size:fontSize,weight:.semibold,design:.serif))
            .foregroundStyle(cream).lineLimit(full ? 2 : 1)
            .minimumScaleFactor(full && wide ? 0.72 : 0.81)
            .multilineTextAlignment(.center).layoutPriority(1)
        ZStack {
            shape.fill(LinearGradient(colors:[Color(red:0.14,green:0.32,blue:0.24),pine],startPoint:.top,endPoint:.bottom))
            shape.fill(Color.white.opacity(c.isHovered ? 0.12 : 0))
            shape.strokeBorder(gold.opacity(c.isPopupOpen ? 1 : 0.5),lineWidth:c.isPopupOpen ? 2 : 1)
            if c.tier == .glyph {
                icon.padding(3)
            } else if wide {
                HStack(spacing:4) {
                    icon.frame(width:c.size.width*(full ? 0.36 : 0.32))
                    label.frame(maxWidth:.infinity,alignment:.leading)
                }.padding(6)
            } else {
                VStack(spacing:0) {
                    icon
                    if c.size.height >= 52 { label }
                    else { Text(loading && !failed ? "Wait" : short == "Weigh It" ? "Start" : short).font(.system(size:13,weight:.bold)).foregroundStyle(cream).minimumScaleFactor(0.8) }
                }.padding(4)
            }
        }.frame(width:c.size.width,height:c.size.height)
        .scaleEffect(c.isPressed ? 0.9 : 1)
        .tileValue(title + ", " + d.result)
    }
}

struct Ledger: View {
    let c:PopupContext
    @ObservedObject var store = Store.shared
    @Environment(\.accessibilityReduceMotion) var reduce
    var body:some View {
        let d = store.display(c.isPreview,c.previewState,c.previewExample)
        let failed = c.isPreview ? c.previewState == .failed : store.failed
        let loading = c.isPreview ? c.previewState == .loading : !store.ready
        let binding = c.isPreview ? Binding.constant(d) : $store.book.current
        VStack(spacing:10) {
            HStack {
                Text("Weigh It").font(.system(size:20,weight:.semibold,design:.serif)).foregroundStyle(gold)
                Spacer()
                if store.unsaved && !c.isPreview { Button("Retry save"){ store.save() } }
                if !loading && !failed {
                    Menu("Decisions (\(store.book.others.count+1))") {
                        Text(d.title)
                        ForEach(store.book.others) { entry in
                            Button(entry.title + (entry.choice.isEmpty ? "" : " · Chose " + entry.choice)) { store.book.select(entry) }
                        }
                    }.fixedSize()
                    Button("+ New"){ store.book.select(Decision()) }.keyboardShortcut("n")
                }
            }
            if loading || failed {
                Spacer()
                Balance(tilt:0,decision:d).frame(height:190)
                Text(failed ? "Couldn’t open your decisions" : "Opening your decisions").font(.headline)
                if failed { Button("Try again"){ store.load() } }
                Spacer()
            } else {
                TextField("What are you weighing up?",text:binding.question)
                    .textFieldStyle(.plain).font(.system(size:23,weight:.medium,design:.serif))
                    .multilineTextAlignment(.center).padding(7).background(.black.opacity(0.17),in:RoundedRectangle(cornerRadius:8))
                    .id(d.id)
                Balance(tilt:d.tilt,decision:d)
                    .frame(height:180)
                    .shadow(color:.black.opacity(0.36),radius:3,y:3)
                    .animation(reduce ? nil : .spring(response:0.52,dampingFraction:0.44).delay(0.17),value:d.difference)
                    .id(d.id)
                Text(d.result).font(.system(size:17,weight:.semibold,design:.serif)).foregroundStyle(gold)
                HStack(spacing:16) {
                    Side(name:"For",pan:binding.left)
                    Side(name:"Against",pan:binding.right)
                }.id(d.id)
                Divider()
                HStack {
                    Text("My choice").fontWeight(.medium)
                    Spacer()
                    Picker("My choice",selection:binding.choice) {
                        Text("Undecided").tag("")
                        Text("For").tag("For")
                        Text("Against").tag("Against")
                    }.labelsHidden().pickerStyle(.segmented).frame(width:265)
                }
            }
        }.font(.system(size:14)).foregroundStyle(cream).tint(gold)
        .padding(20).frame(width:c.size.width,height:c.size.height).background(velvet)
        .environment(\.colorScheme,.dark)
    }
}

struct Side: View {
    let name:String
    @Binding var pan:Pan
    @Environment(\.accessibilityReduceMotion) var reduce
    func add() {
        withAnimation(reduce ? nil : .spring(response:0.34,dampingFraction:0.68)) { pan.add() }
    }
    var body:some View {
        VStack(spacing:7) {
            HStack {
                Text(name).font(.system(size:17,weight:.semibold,design:.serif))
                Spacer()
                if pan.items.count > 4 { Text("Last 4 on pan").font(.system(size:11)) }
                Text("\(pan.total)").monospacedDigit().font(.title2.bold()).foregroundStyle(gold)
            }
            TextField("Reason " + name.lowercased(),text:$pan.draft)
                .textFieldStyle(.plain).onSubmit(add).padding(7)
                .background(.black.opacity(0.22),in:RoundedRectangle(cornerRadius:6))
            HStack(spacing:4) {
                Text("Weight").font(.system(size:12))
                Picker("Weight",selection:$pan.mass) {
                    ForEach(1...5,id:\.self) { n in Text("\(n)").tag(n) }
                }.labelsHidden().frame(width:54)
                Spacer()
                Button("Add",action:add).disabled(pan.draft.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty)
            }
            Divider()
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(spacing:6) {
                        if pan.items.isEmpty {
                            Text("Choose a weight from 1 to 5").font(.caption).opacity(0.78).padding(.top,7)
                        }
                        ForEach($pan.items) { $item in
                            HStack(spacing:5) {
                                Menu("\(item.mass)") {
                                    ForEach(1...5,id:\.self) { n in Button("Weight \(n)"){ item.mass = n } }
                                }.fixedSize()
                                Text(item.label).font(.system(size:13)).fixedSize(horizontal:false,vertical:true)
                                Spacer(minLength:0)
                                Button { let id = item.id; pan.items.removeAll { $0.id == id } } label:{
                                    Image(systemName:"xmark").frame(width:20,height:22)
                                }.buttonStyle(.plain).accessibilityLabel("Remove " + item.label)
                            }.id(item.id)
                        }
                    }.padding(.trailing,5)
                }.onChange(of:pan.items.last?.id) { _,id in if let id { proxy.scrollTo(id,anchor:.bottom) } }
            }
        }.frame(maxWidth:.infinity)
    }
}
