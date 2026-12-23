import DockMagicKit
import SwiftUI

let ink = Color(red:0.12,green:0.22,blue:0.26)
let teal = Color(red:0.02,green:0.40,blue:0.37)
let paper = Color(red:1,green:0.965,blue:0.86)
let coral = Color(red:0.76,green:0.24,blue:0.16)
let mint = Color(red:0.81,green:0.92,blue:0.83)

struct FleaCalendar: DockWidget {
    let id = "flea-calendar"
    let name = "Flea Calendar"
    let symbol = "pawprint.fill"
    var tileWidth:TileWidth { .extraWide }
    var tileChrome:TileChrome { .fullBleed }
    var handlesGlyphTier:Bool { true }
    var previewStates:[PreviewState] { [.empty,.loading,.failed] }
    var previewExamples:[String] { ["History","Add"] }
    var popupSizing:PopupSizing {
        let s = CGSize(width:500,height:535)
        return PopupSizing(preferred:s,min:s,max:s)
    }
    func model(_ preview:Bool,_ state:PreviewState?,_ example:String?) -> Ledger {
        guard preview else {return .shared}
        return Ledger(sample:state == .empty ? "empty" : state == .failed ? "failed" : state == .loading ? "loading" : example ?? "normal")
    }
    func tile(_ c:TileContext) -> some View { Face(c:c,m:model(c.isPreview,c.previewState,c.previewExample)) }
    func popup(_ c:PopupContext) -> some View { Pages(c:c,m:model(c.isPreview,c.previewState,c.previewExample)) }
}

struct Seal:View {
    var size:CGFloat
    var color:Color = teal
    var check = false
    var body:some View {
        ZStack {
            Circle().fill(color)
            Circle().strokeBorder(paper,lineWidth:size*0.035).padding(size*0.06)
            Image(systemName:check ? "checkmark" : "pawprint.fill")
                .font(.system(size:size*0.52,weight:.heavy)).foregroundStyle(paper)
        }.frame(width:size,height:size).rotationEffect(.degrees(-13))
        .shadow(color:ink.opacity(0.23),radius:1,y:1)
    }
}
struct Face:View {
    let c:TileContext
    @ObservedObject var m:Ledger
    func dateText(_ value:String?) -> String {
        guard let day = Day.date(value ?? "") else {return "Pet"}
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier:"en_US")
        formatter.dateFormat = "MMM d"
        return formatter.string(from:day)
    }
    var body:some View {
        let w = c.size.width, h = c.size.height
        let r = m.book.pending.first
        let title = m.failed ? "Retry" : !m.ready ? "Loading" : m.unsaved ? "Unsaved" : r == nil ? (m.book.pets.isEmpty ? "Add pet" : "Add care") : Day.label(Day.distance(m.today,r?.due ?? ""))
        let spine:CGFloat = min(13,max(4,h*0.14))
        let bottom = c.edge == .bottom
        let full = c.tier == .full
        let tiny = !bottom && c.tier == .glyph
        let color:Color = (r?.due ?? "z") <= m.today ? coral : teal
        return content
        .padding(.horizontal,tiny ? 0 : 2)
        .frame(maxWidth:.infinity,maxHeight:.infinity)
        .background(paper.opacity(bottom ? 0.72 : 0.80),in:RoundedRectangle(cornerRadius:4))
        .overlay(RoundedRectangle(cornerRadius:4).strokeBorder(color.opacity(bottom ? 0 : 0.5),lineWidth:0.8))
        .padding(tiny ? 1 : full ? 3 : 2).padding(.leading,spine+1)
        .frame(width:w,height:h)
        .background(Leaf(spine:spine,tint:c.isPopupOpen ? coral : teal))
        .overlay(c.isPressed ? teal.opacity(0.18) : c.isHovered ? Color.white.opacity(0.22) : Color.clear)
        .clipShape(RoundedRectangle(cornerRadius:h*0.12))
        .overlay(RoundedRectangle(cornerRadius:h*0.12).strokeBorder(c.isPopupOpen ? coral : teal.opacity(0.4),lineWidth:c.isPopupOpen ? 2 : 1))
        .scaleEffect(c.isPressed ? 0.94 : 1)
        .tileValue([r?.pet,r?.kind,title].compactMap{$0}.joined(separator:", "))
        .task { if !c.isPreview {await m.load()} }
    }
    @ViewBuilder var content:some View {
        let h = c.size.height
        let r = m.book.pending.first
        let n = Day.distance(m.today,r?.due ?? "")
        let color = n <= 0 && r != nil ? coral : teal
        let bottom = c.edge == .bottom
        let full = c.tier == .full
        let title = m.failed ? "Retry" : !m.ready ? "Loading" : m.unsaved ? "Unsaved" : r == nil ? (m.book.pets.isEmpty ? "Add pet" : "Add care") : Day.label(n)

        let tiny = !bottom && c.tier == .glyph
        let date = dateText(r?.due)
        let compactTitle = !bottom && !full && n < 0 && r != nil && !m.unsaved ? "\(abs(n)) late" : title
        let main = Text(compactTitle).font(.system(size:r == nil || m.unsaved ? 14 : min(h*0.36,32),weight:.heavy,design:.rounded)).foregroundStyle(color).minimumScaleFactor(0.55)
        let pet = Text(r?.pet ?? "Flea Calendar").font(.system(size:min(16,max(10,h*0.20)),weight:.bold,design:.rounded))
        let kind = Text(r?.kind ?? "Records").font(.system(size:min(14,max(10,h*0.17)),weight:.semibold))
        Group {
            if bottom {
                HStack(spacing:h*0.07) {
                    VStack(spacing:1) {
                        Seat(size:h*(full ? 0.45 : 0.59))
                        if full && r != nil { Text(date).font(.system(size:min(15,max(10,h*0.18)),weight:.bold)) }
                    }.frame(width:h*(full ? 0.86 : 0.75),height:h*0.84).modifier(Ticket(color:color))
                    VStack(alignment:.leading,spacing:0) {
                        if full { pet }
                        main
                        if full { kind }
                        else if c.tier == .compact { pet }
                    }.frame(maxWidth:.infinity,alignment:.leading)
                }
            } else if full {
                VStack(spacing:0) {
                    HStack(spacing:3) { Seat(size:h*0.28); pet }
                    main
                    kind
                }
            } else if !tiny {
                VStack(spacing:0) {
                    Seat(size:h*0.42)
                    main
                }
            } else {
                VStack(spacing:-1) {
                    HStack(spacing:1) {
                        Seat(size:11)
                        if r != nil && n != 0 && abs(n)<100 {Text("\(abs(n))").font(.system(size:11,weight:.heavy))}
                    }
                    Text(r == nil ? (m.failed ? "Retry" : !m.ready ? "Wait" : "Pets") : n == 0 ? "Due" : n < 0 ? "late" : n >= 100 ? "Later" : n == 1 ? "day" : "days").font(.system(size:10,weight:.bold))
                }
            }
        }.lineLimit(1).foregroundStyle(ink)

    }
}

struct BookButton:ButtonStyle {
    @Environment(\.isEnabled) var enabled
    func makeBody(configuration:Configuration) -> some View {
        configuration.label.font(.system(size:13,weight:.bold,design:.rounded))
            .padding(.horizontal,10).padding(.vertical,6).foregroundStyle(paper)
            .background(enabled ? teal : ink.opacity(0.65),in:RoundedRectangle(cornerRadius:7))
            .opacity(configuration.isPressed ? 0.7 : 1)
    }
}

struct Pages:View {
    let c:PopupContext
    @ObservedObject var m:Ledger
    @State private var stamp:UUID?
    @State private var order:[UUID] = []
    var cards:[Record] {
        let all = m.book.pending + m.book.records.filter{$0.stopped == true}
        guard !order.isEmpty else { return all }
        let rank = Dictionary(uniqueKeysWithValues:order.enumerated().map{($0.element,$0.offset)})
        return all.sorted { (rank[$0.id] ?? Int.max) < (rank[$1.id] ?? Int.max) }
    }
    @State private var copied = ""
    @State private var error = ""
    var body:some View {
        VStack(spacing:12) {
            HStack {
                Seal(size:39,color:coral)
                VStack(alignment:.leading,spacing:1) {
                    Text("Flea Calendar").font(.system(size:23,weight:.bold,design:.serif))
                    Text("PET HEALTH RECORD").tracking(1.6).font(.system(size:10,weight:.bold)).foregroundStyle(teal)
                }
                Spacer()
            }
            if !m.ready {
                Spacer()
                Seal(size:54)
                Text(m.failed ? "Couldn’t read your booklet. Records are untouched." : "Opening your booklet…")
                if m.failed { Button("Try again"){Task{await m.load()}} }
                Spacer()
            } else {
                HStack(spacing:4) {
                    ForEach(["Due","History","Add"],id:\.self) { tab in
                        Button {
                            m.book.form.page = tab
                            copied = ""; error = ""; order = []
                        } label:{
                            Text(tab).bold().frame(maxWidth:.infinity).padding(.vertical,7)
                                .foregroundStyle(m.book.form.page == tab ? paper : ink)
                                .background(m.book.form.page == tab ? teal : mint,in:RoundedRectangle(cornerRadius:8))
                        }.buttonStyle(.plain)
                    }
                }
                if m.unsaved || !m.notice.isEmpty {
                    HStack {
                        Text(m.unsaved ? "Changes unsaved. Check storage before closing." : m.notice).foregroundStyle(coral)
                        Button("Retry"){m.save()}
                    }
                }
                ScrollView {
                    VStack(alignment:.leading,spacing:10) {
                        switch m.book.form.page {
                        case "Add": editor
                        case "History": history
                        default: due
                        }
                    }.frame(maxWidth:.infinity,alignment:.leading).padding(3)
                }
            }
        }.padding(18).padding(.leading,7).frame(maxWidth:.infinity,maxHeight:.infinity)
        .background(Leaf(spine:12))
        .foregroundStyle(ink).font(.system(size:14,design:.rounded))
        .tint(teal).environment(\.colorScheme,.light).environment(\.locale,Locale(identifier:"en_US"))
        .onChange(of:m.today){_,_ in stamp = nil; order = []}
        .task {if !c.isPreview {await m.load()}}
    }
    var empty:some View {
        VStack(spacing:14) {
            Seal(size:72,color:teal)
            Text(m.book.pets.isEmpty ? "Start a pet record" : "No treatments here yet").font(.title3.bold())
            Text("Add a pet, then enter the product, date given and interval from your vet.").multilineTextAlignment(.center)
            Button(m.book.pets.isEmpty ? "Add first pet" : "Add treatment"){m.book.form.page = "Add"}.buttonStyle(BookButton())
        }.padding(30).frame(maxWidth:.infinity).background(.white.opacity(0.55),in:RoundedRectangle(cornerRadius:14))
    }
    @ViewBuilder var due:some View {
        if m.book.records.isEmpty { empty }
        else {
            Text("Reminders arrive at 9 AM on the due date. Open or keep the widget running within 30 days before it to queue them.").font(.caption).background(paper)
            ForEach(cards) { r in
                card(r)
            }
        }
    }
    func change(_ id:UUID,_ action:(inout Record)->Void) {
        if let i = m.book.records.firstIndex(where:{$0.id == id}) { action(&m.book.records[i]) }
    }
    func undo(_ r:Record) {
        change(r.id){if $0.dates.count > 1 && $0.dates.last == m.today { $0.dates.removeLast() }}
        stamp = nil
    }
    func card(_ r:Record) -> some View {
        let due = r.due ?? ""
        let days = Day.distance(m.today,due)
        let paused = r.stopped == true
        let done = r.dates.last == m.today
        let art = Art(r.kind)
        return VStack(spacing:6) {
            HStack(spacing:14) {
                GivenBox(day:r.dates.last ?? "",kind:r.kind,animate:stamp == r.id && done)
                VStack(alignment:.leading,spacing:1) {
                    HStack {
                        Text(r.pet).font(.system(size:18,weight:.bold,design:.serif))
                        Spacer()
                        Text(r.kind).bold().foregroundStyle(art.color).fixedSize()
                    }.ruled()
                    Text(r.product).textSelection(.enabled).ruled()
                    HStack {
                        Text("Every " + r.period)
                        Spacer()
                        Text(paused ? "Paused" : Day.label(days)).bold().foregroundStyle(days <= 0 ? coral : teal)
                    }.ruled()
                }
            }
            HStack(spacing:12) {
                if !paused {
                    Text("Due " + due).font(.system(size:13,weight:.bold,design:.rounded))
                    Spacer()
                    Button {
                        change(r.id){ $0.reminder = $0.reminder != true }
                    } label: {
                        Label(r.reminder == true ? "On" : "Remind",systemImage:r.reminder == true ? "bell.fill" : "bell")
                            .foregroundStyle(r.reminder == true ? teal : ink)
                    }.buttonStyle(.plain).help("Toggle the due date reminder")
                }
                Button(paused ? "Resume" : "Pause"){order = []; change(r.id){$0.stopped = !paused}}
                    .buttonStyle(.plain).foregroundStyle(teal).frame(minHeight:24)
                if done && r.dates.count > 1 {
                    Button("Undo today"){undo(r)}.buttonStyle(BookButton())
                } else if !paused {
                    Button(done ? "Given today" : "Done today"){
                        order = cards.map(\.id)
                        change(r.id){ if $0.finish(Day.key(Date())) { stamp = r.id } }
                    }.buttonStyle(BookButton()).disabled(done || (r.dates.last ?? "") > m.today || Day.next(m.today,r.interval,r.unit) == nil)
                }
            }.font(.system(size:13,weight:.semibold,design:.rounded))
        }.sheet(art.color)
    }
    @ViewBuilder var history:some View {
        if m.book.records.isEmpty { empty }
        else {
            HStack {
                Button("Copy full history"){
                    let lines = m.book.history.joined(separator:"\n")
                    Task {
                        do {try await DM.copy("Flea Calendar — treatment history\n" + lines); copied = "Copied"}
                        catch {copied = "Copy failed. Try again."}
                    }
                }.buttonStyle(BookButton())
                Text(copied)
            }
            VStack(spacing:2) {
                HStack(spacing:8) {
                    Text("Date").frame(width:96)
                    Text("Pet").frame(width:72,alignment:.leading)
                    Text("Treatment").frame(width:88,alignment:.leading)
                    Text("Product").frame(maxWidth:.infinity,alignment:.leading)
                }.bold().foregroundStyle(teal).ruled()
                ForEach(m.book.rows) { row in
                    let r = row.record
                    HStack(spacing:8) {
                        GivenBox(day:row.day,kind:r.kind,compact:true,animate:stamp == r.id && row.day == m.today)
                        Text(r.pet).bold().frame(width:72,alignment:.leading)
                        Text(r.kind).foregroundStyle(Art(r.kind).color).frame(width:88,alignment:.leading)
                        Text(r.product).textSelection(.enabled).frame(maxWidth:.infinity,alignment:.leading)
                    }.ruled()
                }
            }.font(.system(size:13,design:.rounded)).sheet()
        }
    }
    var editor:some View {
        let f = m.book.form
        return VStack(alignment:.leading,spacing:12) {
            Text("New pet").font(.system(size:18,weight:.bold,design:.serif))
            HStack {
                TextField("Pet name",text:$m.book.form.name)
                Button("Add pet"){
                    error = m.book.addPet(f.name) ? "" : "Enter a unique pet name."
                }
                .buttonStyle(BookButton())
            }.ruled()
            if !m.book.pets.isEmpty {
                HStack {
                    VStack(alignment:.leading,spacing:10) {
                        Text("Treatment record").font(.system(size:18,weight:.bold,design:.serif))
                HStack { Picker("Pet",selection:$m.book.form.pet) {
                    ForEach(m.book.pets,id:\.self){Text($0).tag($0)}
                }; Image(systemName:"chevron.down").font(.caption).foregroundStyle(teal) }
                HStack { Picker("Treatment",selection:$m.book.form.kind) {
                    ForEach(["Flea drops","Worming","Vaccine","Other"],id:\.self){Text($0).tag($0)}
                }; Image(systemName:"chevron.down").font(.caption).foregroundStyle(teal) }
                    }
                    Seat(size:52,kind:f.kind).padding(14).modifier(Ticket(color:Art(f.kind).color))
                }.ruled()
                TextField("Product name",text:$m.book.form.product).ruled()
                DatePicker("Date given",selection:Binding(get:{Day.date(f.given ?? m.today) ?? Date()},set:{m.book.form.given = Day.key($0)}),in:...(Day.date(m.today) ?? Date()),displayedComponents:.date).ruled()
                HStack {
                    TextField("Vet’s interval",text:$m.book.form.interval)
                    Picker("Unit",selection:$m.book.form.unit){
                        ForEach(Span.allCases,id:\.self){Text($0.rawValue).tag($0)}
                    }.frame(width:120)
                    Image(systemName:"chevron.down").font(.caption).foregroundStyle(teal)
                }.ruled()
                if let next = Day.next(f.given ?? m.today,f.interval,f.unit) {
                    Text("Next due \(next)").bold().foregroundStyle(teal)
                } else if !f.interval.isEmpty {Text("Use whole numbers above zero with a due date before year 10000.").foregroundStyle(coral)}
                Button("Save treatment"){
                    guard let r = f.record(today:m.today) else {error = "Check the product, date and interval."; return}
                    var b = m.book
                    b.records.append(r)
                    stamp = r.id
                    b.form = Draft(name:f.name,pet:f.pet)
                    m.book = b
                    error = ""
                }.buttonStyle(BookButton())
            }
            if !error.isEmpty {Text(error).foregroundStyle(coral)}
        }.textFieldStyle(.plain).pickerStyle(.menu).buttonStyle(.plain).sheet()
    }
}
