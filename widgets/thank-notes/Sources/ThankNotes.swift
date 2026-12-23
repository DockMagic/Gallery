import DockMagicKit
import SwiftUI
import Combine

struct ThankNotes: DockWidget {
    let id = "thank-notes"
    let name = "Thank Notes"
    let symbol = "envelope"
    var tileWidth: TileWidth { .wide }
    var handlesGlyphTier: Bool { true }
    var tileChrome: TileChrome { .fullBleed }
    var previewStates: [PreviewState] { [.empty,.loading,.failed] }
    var previewExamples: [String] { ["Finished","Offline"] }
    var popupSizing: PopupSizing {
        let s = CGSize(width:500,height:520)
        return PopupSizing(preferred:s,min:s,max:s)
    }
    func tile(_ c: TileContext) -> some View {
        TileHost(c:c)
    }
    func popup(_ c: PopupContext) -> some View {
        DeskHost(c:c)
    }
}
let cream = Color(red:1,green:0.95,blue:0.82)
let ink = Color(red:0.21,green:0.115,blue:0.09)
let wax = Color(red:0.63,green:0.12,blue:0.15)
let gold = Color(red:0.97,green:0.75,blue:0.44)

struct Wood: View {
    var body: some View {
        LinearGradient(colors:[Color(red:0.49,green:0.25,blue:0.16),ink],startPoint:.topLeading,endPoint:.bottomTrailing)
            .overlay(Canvas { ctx,s in
                for i in 0..<50 {
                    let y = CGFloat(i)*3
                    var p = Path()
                    p.move(to:CGPoint(x:0,y:y))
                    p.addCurve(to:CGPoint(x:s.width,y:y-8),control1:CGPoint(x:s.width*0.35,y:y+sin(y)*4),control2:CGPoint(x:s.width*0.65,y:y-12))
                    ctx.stroke(p,with:.color(gold.opacity(0.08)),lineWidth:0.7)
                }
            }).clipped()
    }
}
struct Seal: View {
    var body: some View {
        Circle().fill(wax.gradient).overlay(Circle().strokeBorder(.pink.opacity(0.6),lineWidth:1).padding(2))
            .overlay(Image(systemName:"heart.fill").resizable().scaledToFit().foregroundStyle(gold).padding(5))
            .shadow(color:.black.opacity(0.4),radius:1,y:1)
    }
}
struct Envelope: View {
    var body: some View {
        Canvas { ctx,s in
            let w = s.width, h = s.height
            ctx.fill(Path(roundedRect:CGRect(origin:.zero,size:s),cornerRadius:2),with:.color(cream))
            for i in [1.0,0.0] {
                var p = Path()
                p.move(to:CGPoint(x:0,y:h*i))
                p.addLine(to:CGPoint(x:w/2,y:h*(i == 0 ? 0.59 : 0.38)))
                p.addLine(to:CGPoint(x:w,y:h*i))
                ctx.fill(p,with:.color(i == 0 ? Color.white.opacity(0.94) : cream))
                ctx.stroke(p,with:.color(.brown.opacity(0.65)),lineWidth:1)
            }
        }.shadow(color:.black.opacity(0.4),radius:1,y:2)
    }
}
struct StackArt: View {
    var sealed = false
    var posted = false
    var body: some View {
        ZStack {
            Envelope().rotationEffect(.degrees(-9)).offset(y:3)
            Envelope().rotationEffect(.degrees(5)).offset(y:2)
            Envelope().overlay { if sealed { Seal().frame(width:21,height:21) } }
                .offset(x:posted ? 125 : 0)
        }.aspectRatio(1.55,contentMode:.fit)
    }
}
struct Stationery: View {
    let finished, sealed, posted: Bool
    var body: some View {
        ZStack {
            HStack(spacing:0) {
                Image(systemName:"pencil.tip").rotationEffect(.degrees(-90)).foregroundStyle(gold)
                Capsule().fill(LinearGradient(colors:[.black,.gray,.black],startPoint:.top,endPoint:.bottom)).frame(width:80,height:9)
                    .overlay(Rectangle().fill(gold).frame(width:4).offset(x:20))
            }.rotationEffect(.degrees(-33)).offset(x:finished ? 0 : -136)
            if !finished {
                RoundedRectangle(cornerRadius:6).fill(ink).overlay(RoundedRectangle(cornerRadius:6).stroke(gold,lineWidth:2))
                    .frame(width:100,height:70).offset(x:86)
                StackArt(sealed:sealed,posted:posted).frame(width:78).offset(x:-39)
                Text("POST").font(.system(size:10,weight:.bold)).tracking(2).foregroundStyle(ink)
                    .frame(width:98,height:16).background(gold.gradient).offset(x:86,y:27)
                Seal().frame(width:26,height:26).offset(x:-91,y:24)
            }
        }.frame(width:335,height:98)
    }
}
struct Tile: View {
    let c: TileContext
    @ObservedObject var m: Ledger
    var body: some View {
        let w = c.size.width, h = c.size.height
        let count = m.book.pending.count
        let full = h >= 50
        let label = !m.status.isEmpty ? m.status : m.book.notes.isEmpty ? "Add" : count == 0 ? "Done" : ""
        let name = m.book.oldest?.name ?? ""
        HStack(spacing:4) {
            if w >= 98 && full && (count < 10 || w >= 150 && count < 100) {
                if count > 0 {
                    StackArt().frame(width:w*0.34).overlay(alignment:.bottomTrailing){Seal().frame(width:14,height:14).offset(y:6)}
                } else { Image(systemName:"pencil.and.outline").font(.title2).foregroundStyle(gold) }
            }
            VStack(spacing:0) {
                if label.isEmpty {
                    HStack(alignment:.firstTextBaseline,spacing:3) {
                        Text(String(count)).font(.system(size:min(h*0.48, count > 99 ? (w-8)*0.46 : count > 9 && w >= 47 ? (w-32)*0.73 : h),weight:.bold,design:.serif)).monospacedDigit()
                        if w >= 47 && count < 100 { Text("left").font(.system(size:11,weight:.medium)) }
                    }
                    if h >= 42 { Text(name).font(.system(size:full ? 13 : 11,weight:.medium)).foregroundStyle(gold) }
                } else if w < 48 && label.count > 4 {
                    Image(systemName:label == "Loading" ? "hourglass" : "exclamationmark.triangle")
                } else {
                    Text(label).font(.system(size:full ? 17 : 12,weight:.bold,design:.serif))
                    if full { Text(label == "Add" ? "names" : label == "Done" ? "All sent" : label == "Retry" ? "Open list" : "notes").font(.system(size:11)) }
                }
            }.lineLimit(1).minimumScaleFactor(0.85)
        }.padding(4).frame(width:w,height:h).foregroundStyle(cream)
            .background(Wood()).clipShape(RoundedRectangle(cornerRadius:8))
            .overlay(RoundedRectangle(cornerRadius:8).strokeBorder(gold.opacity(c.isPopupOpen ? 1 : c.isHovered ? 0.85 : 0.35),lineWidth:c.isPopupOpen ? 3 : 1))
            .brightness(c.isPressed ? -0.15 : c.isHovered ? 0.08 : 0)
            .tileValue(label.isEmpty ? "\(count) left, oldest is \(name)" : label)
            .onAppear { if !c.isPreview { m.load() } }
    }
}
struct TileHost: View {
    let c: TileContext
    var body: some View { Tile(c:c,m:c.isPreview ? Ledger.sample(c.previewState,c.previewExample) : .shared) }
}
struct DeskHost: View {
    let c: PopupContext
    var body: some View { Desk(m:c.isPreview ? Ledger.sample(c.previewState,c.previewExample) : .shared,preview:c.isPreview) }
}
struct Desk: View {
    @ObservedObject var m: Ledger
    let preview: Bool
    @Environment(\.accessibilityReduceMotion) var reduced
    @State private var chosen: String?
    @State private var selected: UUID?
    @State private var adding = false
    @State private var method = "Card"
    @State private var sealed = false
    @State private var posted = false
    @State private var copied: UUID?
    @State private var today = Date()
    var event: String { chosen ?? m.book.oldest?.occasion ?? m.book.notes.first?.occasion ?? "" }
    var group: [Letter] { m.book.notes.filter { $0.occasion == event } }
    var current: Letter? { group.first { $0.id == selected } ?? group.first { $0.method == nil } ?? group.first }
    var finished: Bool { !group.isEmpty && group.allSatisfy { $0.method != nil } }
    var form: Bool { adding || m.book.notes.isEmpty }
    var body: some View {
        VStack(spacing:0) {
            HStack {
                VStack(alignment:.leading,spacing:5) {
                    Text("Thank Notes").font(.system(size:23,weight:.semibold,design:.serif))
                    Text(m.status.isEmpty ? "\(m.book.pending.count) left" : m.status).foregroundStyle(gold)
                }.frame(width:145)
                Stationery(finished:finished && !sealed && !form,sealed:sealed,posted:posted)
            }.frame(maxWidth:.infinity).foregroundStyle(cream).background(Wood())
            VStack(alignment:.leading,spacing:10) {
                if m.status == "Loading" || m.status == "Retry" {
                    Spacer()
                    VStack(spacing:16) {
                        Image(systemName:"envelope.open").font(.largeTitle)
                        Text(m.status == "Loading" ? "Opening your notes…" : "Couldn’t open your notes. Saved data is untouched.")
                        if m.status == "Retry" { Button("Try again") { m.load() } }
                    }.frame(maxWidth:.infinity)
                    Spacer()
                } else {
                    if m.status == "Unsaved" {
                        HStack { Text("Changes are in memory only."); Button("Retry save") { m.save() } }
                    }
                    if !m.warning.isEmpty { Text(m.warning).foregroundStyle(wax) }
                    if form { entry } else {
                        HStack(alignment:.top,spacing:14) {
                            sidebar.frame(width:158)
                            if let n = current { editor(n).id(n.id) }
                        }
                    }
                }
            }.padding(16).frame(maxWidth:.infinity,maxHeight:.infinity).disabled(sealed)
        }.background(cream).foregroundStyle(ink).tint(wax).environment(\.colorScheme,.light)
            .environment(\.locale,Locale(identifier:"en_US"))
            .onAppear { if !preview { m.load() }; today = Date() }
            .onReceive(NotificationCenter.default.publisher(for:.NSCalendarDayChanged)) { _ in today = Date() }
            .onReceive(NotificationCenter.default.publisher(for:.NSSystemTimeZoneDidChange)) { _ in today = Date() }
    }
    func field(_ key: WritableKeyPath<Book,String?>) -> Binding<String> {
        Binding(get:{m.book[keyPath:key] ?? ""},set:{ value in
            if value.utf8.count > 100000 { m.warning = "Too long. Paste a smaller batch." }
            else { m.update { $0[keyPath:key] = value } }
        })
    }
    var entry: some View {
        VStack(alignment:.leading,spacing:12) {
            Text(m.book.notes.isEmpty ? "Who would you like to thank?" : "Add names").font(.title2.bold())
            Text("Occasion").bold()
            TextField("Occasion name",text:field(\.event)).textFieldStyle(.roundedBorder)
            Text("Name, gift or favour").bold()
            Text("Type or paste one person per line. Separate the name and gift with a comma or tab. Gifts are optional.").fixedSize(horizontal:false,vertical:true)
            TextEditor(text:field(\.lines)).padding(6).background(.white,in:RoundedRectangle(cornerRadius:6)).accessibilityLabel("Names and gifts")
            HStack {
                if !m.book.notes.isEmpty { Button("Back") { adding = false; m.warning = "" } }
                Spacer()
                Button("Add to list") {
                    let start = m.book.notes.count
                    if m.update({ try $0.add() }), let first = m.book.notes.dropFirst(start).first {
                        chosen = first.occasion
                        selected = first.id
                        adding = false
                    }
                }.buttonStyle(Primary())
            }
        }
    }
    var sidebar: some View {
        let activeID = current?.id
        let groups = Dictionary(grouping:m.book.notes,by:{$0.occasion})
        return VStack(alignment:.leading,spacing:8) {
            Button("Add names") { adding = true; m.warning = "" }.frame(maxWidth:.infinity)
            ScrollView {
                LazyVStack(spacing:4) {
                    ForEach(groups.keys.sorted(),id:\.self) { key in
                        let rows = groups[key] ?? []
                        let done = rows.filter { $0.method != nil }.count
                        Button { chosen = key; selected = nil; m.warning = "" } label:{
                            VStack(alignment:.leading,spacing:4) {
                                Text(key).bold().lineLimit(1)
                                Text("\(done) of \(rows.count) sent").font(.caption)
                                GeometryReader { geo in Capsule().fill(wax.opacity(0.14)).overlay(alignment:.leading) { Capsule().fill(wax).frame(width:geo.size.width * CGFloat(done) / CGFloat(max(1,rows.count))) } }.frame(height:5)
                            }.padding(8).background(wax.opacity(key == event ? 0.13 : 0.04),in:RoundedRectangle(cornerRadius:7))
                        }.buttonStyle(.plain).help(key)
                    }
                }
            }.frame(maxHeight:148)
            Divider()
            ScrollView {
                LazyVStack(spacing:3) {
                    ForEach(group) { n in
                        Button { selected = n.id; m.warning = "" } label:{
                            HStack {
                                Image(systemName:n.method != nil ? "checkmark.circle.fill" : n.due(today) ? "heart" : "envelope")
                                Text(n.name).lineLimit(1)
                                Spacer(minLength:0)
                            }.padding(7).foregroundStyle(n.id == activeID ? cream : ink)
                                .background(n.id == activeID ? wax : .clear,in:RoundedRectangle(cornerRadius:6))
                        }.buttonStyle(.plain).help(n.due(today) ? "Over three weeks · \(n.name)" : n.name)
                    }
                }
            }
        }
    }
    func edit(_ id: UUID, _ change: (inout Letter)->Void) -> Bool {
        m.update { b in
            guard let i = b.notes.firstIndex(where:{$0.id == id}) else { throw Book.Problem.invalid }
            change(&b.notes[i])
        }
    }
    func send(_ n: Letter) {
        chosen = n.occasion
        guard edit(n.id,{ $0.method = method }) else { return }
        selected = group.first { $0.method == nil }?.id ?? n.id
        guard !reduced else { return }
        sealed = true
        Task { @MainActor in
            try? await Task.sleep(for:.milliseconds(210))
            withAnimation(.easeInOut(duration:0.39)) { posted = true }
            try? await Task.sleep(for:.milliseconds(560))
            sealed = false
            posted = false
        }
    }
    func editor(_ n: Letter) -> some View {
        VStack(alignment:.leading,spacing:10) {
            if finished { Text("All thanked!").font(.headline).foregroundStyle(wax) }
            ScrollView {
                VStack(alignment:.leading,spacing:5) {
                    Text(n.name).font(.system(size:22,weight:.semibold,design:.serif))
                    Label(n.gift.isEmpty ? "No gift listed" : n.gift,systemImage:"gift")
                }.frame(maxWidth:.infinity,alignment:.leading)
            }.frame(height:64)
            if n.due(today) { Text("Over three weeks · A little hello still counts.").font(.caption).foregroundStyle(wax) }
            HStack {
                Text("Your note").bold()
                Spacer()
                Button(copied == n.id ? "Copied" : "Copy note") {
                    Task {
                        do { try await DM.copy(n.draft ?? ""); copied = n.id }
                        catch { m.warning = "Couldn’t copy. Please try again." }
                    }
                }.disabled((n.draft ?? "").clean.isEmpty)
            }
            TextEditor(text:Binding(get:{m.book.notes.first{$0.id == n.id}?.draft ?? ""},set:{ value in
                copied = nil
                if value.utf8.count > 32000 { m.warning = "Note too long. Shorten it before pasting." }
                else { _ = edit(n.id) { $0.draft = value } }
            })).font(.system(size:16,design:.serif)).scrollContentBackground(.hidden).padding(9)
                .background(.white.opacity(0.76),in:RoundedRectangle(cornerRadius:7)).disabled(n.method != nil)
            if let via = n.method {
                HStack { Text("Sent · \(via)"); Spacer(); Button("Reopen") { _ = edit(n.id){$0.method = nil} } }
            } else {
                HStack {
                    Picker("Via",selection:$method) {
                        ForEach(["Card","Email","Text","Phone","In person","Other"],id:\.self) { Text($0) }
                    }
                    Button("Mark sent") { send(n) }.buttonStyle(Primary())
                }
            }
        }
    }
}
struct Primary: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.fontWeight(.semibold).foregroundStyle(Color.white)
            .padding(.horizontal,12).padding(.vertical,7)
            .background(configuration.isPressed ? ink : wax,in:RoundedRectangle(cornerRadius:7))
    }
}
