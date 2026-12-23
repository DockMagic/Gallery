import DockMagicKit
import SwiftUI
import AVFoundation

struct DueSlips: DockWidget {
    let id = "due-slips"
    let name = "Due Slips"
    let symbol = "books.vertical"
    var handlesGlyphTier:Bool { true }
    var tileChrome:TileChrome { .fullBleed }
    var tileWidth:TileWidth { .extraWide }
    var popupSizing:PopupSizing {
        let s = CGSize(width:450,height:552)
        return PopupSizing(preferred:s,min:s,max:s)
    }
    var previewStates:[PreviewState] { [.empty,.loading,.failed] }
    var previewExamples:[String] { ["Next date","New loan","Return stamp","At impact"] }
    func tile(_ c:TileContext)->some View { SlipView(tile:c) }
    func popup(_ c:PopupContext)->some View { SlipView(popup:c) }
}
let plum = Color(red:0.36,green:0.17,blue:0.48)
let redInk = Color(red:0.69,green:0.14,blue:0.12)
let leather = Color(red:0.09,green:0.27,blue:0.26)
let paper = Color(red:1,green:0.965,blue:0.85)
let brown = Color(red:0.30,green:0.16,blue:0.07)
let gold = Color(red:0.90,green:0.67,blue:0.37)
struct Pocket:Shape {
    var small = false
    func path(in r:CGRect)->Path {
        var p = Path()
        p.move(to:.zero)
        p.addLine(to:CGPoint(x:r.width*0.36,y:0))
        p.addCurve(to:CGPoint(x:r.width*0.64,y:0),control1:CGPoint(x:r.width*0.4,y:r.height*(small ? 0.10 : 0.32)),control2:CGPoint(x:r.width*0.6,y:r.height*(small ? 0.10 : 0.32)))
        p.addLine(to:CGPoint(x:r.width,y:0))
        p.addLine(to:CGPoint(x:r.width,y:r.height))
        p.addLine(to:CGPoint(x:0,y:r.height))
        p.closeSubpath()
        return p
    }
}
struct Cover:View {
    var large = false
    var body:some View {
        GeometryReader { g in
            let h = g.size.height
            let pad = large ? 13 : h*0.065
            ZStack(alignment:.bottom) {
                RoundedRectangle(cornerRadius:pad).fill(leather.gradient)
                RoundedRectangle(cornerRadius:pad*0.65).stroke(gold.opacity(0.7),lineWidth:0.8).padding(pad*0.45)
                RoundedRectangle(cornerRadius:2).fill(LinearGradient(colors:[paper,Color(red:0.95,green:0.88,blue:0.72)],startPoint:.top,endPoint:.bottom))
                    .shadow(color:.black.opacity(0.5),radius:2,y:1).padding(.horizontal,pad*1.65).padding(.vertical,pad)
                Pocket(small:h < 45).fill(LinearGradient(colors:[gold,Color(red:0.79,green:0.49,blue:0.24)],startPoint:.topLeading,endPoint:.bottomTrailing))
                    .overlay(Pocket(small:h < 45).stroke(brown.opacity(0.55),lineWidth:0.7))
                    .overlay(Pocket(small:h < 45).stroke(paper.opacity(large || h > 55 ? 0.8 : 0),style:StrokeStyle(lineWidth:0.8,dash:[3,2])).padding(large ? 4 : 1.5))
                    .shadow(color:.black.opacity(0.27),radius:1,y:-1)
                    .frame(height:large ? 77 : h*0.33).padding(pad)
            }
        }
    }
}

struct SlipView:View {
    var tile:TileContext?
    var popup:PopupContext?
    @ObservedObject var desk = Desk.shared
    var preview:Bool {tile?.isPreview ?? popup?.isPreview ?? false}
    var example:String? {tile?.previewExample ?? popup?.previewExample}
    var body:some View {
        let mode = tile?.previewState ?? popup?.previewState
        let phase = preview ? (mode == .failed ? "Retry" : mode == .loading ? "Loading" : "") : desk.phase
        let now = desk.now
        let sample = preview ? Ledger.sample(now) : Ledger()
        let ledger = !preview ? desk.state : mode == .empty ? Ledger() : example == "Next date" ? Ledger(books:Array(sample.books.suffix(1))) : example == "New loan" ? Ledger(draft:Draft.fresh(now)) : sample
        Group {
            if let tile { face(tile,ledger,now,phase) }
            else { FileCard(ledger:ledger,now:now,phase:phase,showReturn:example == "Return stamp",impact:example == "At impact") }
        }
        .task { if !preview { await desk.load() } }
        .onReceive(NotificationCenter.default.publisher(for:.NSCalendarDayChanged)){ _ in if !preview {desk.refresh()} }
        .onReceive(NotificationCenter.default.publisher(for:NSNotification.Name.NSSystemTimeZoneDidChange)){ _ in if !preview {desk.refresh()} }
        .onAppear { if !preview && popup != nil {desk.refresh()} }
    }
    func face(_ c:TileContext,_ l:Ledger,_ now:Date,_ phase:String)->some View {
        let h = c.size.height
        let wide = c.size.width > h*1.65
        let full = c.tier == .full
        let count = l.soon(now)
        let empty = l.books.isEmpty
        let date = l.earliest ?? now
        let late = date < Rules.cal.startOfDay(for:now)
        let status = phase == "Reading" ? "Loading" : phase
        let next = count == 0 && !empty
        let tiny = !wide && c.tier == .glyph
        let value = !status.isEmpty ? (tiny && status == "Loading" ? "Wait" : status) : empty ? (wide ? "Add book" : "Add") : next ? Rules.format(date,tiny ? "MMM" : "MMM d") : String(count)
        let label = empty || !status.isEmpty ? (wide ? "Due Slips" : "Books") : next ? "Next due" : late ? "Due or late" : (wide ? "Due by "+Rules.format(Rules.add(3,to:now),"MMM d") : "Books due")
        let tint = late && status.isEmpty ? redInk : plum
        return ZStack {
            Cover()
            VStack(spacing:h*0.06) {
                HStack(spacing:full && wide ? h*0.16 : 3) {
                    if full && !empty && status.isEmpty {
                        Impression(words:Rules.format(date,"MMM d").uppercased(),tint:tint,size:h*(wide ? 0.275 : 0.215))
                        if count > 0 {
                            Text(String(count)).font(.system(size:h*(wide ? 0.40 : 0.30),weight:.heavy,design:.serif))
                                .foregroundStyle(leather).minimumScaleFactor(0.52).lineLimit(1).layoutPriority(1)
                        }
                    } else {
                    if full && wide {
                        Image(systemName:"books.vertical.fill").font(.system(size:h*(wide ? 0.35 : 0.24))).foregroundStyle(leather)
                    }
                    Text(value).font(.system(size:!status.isEmpty ? 11 : next || empty ? max(12,h*0.30) : max(11,h*0.40),weight:.heavy,design:.monospaced))
                        .minimumScaleFactor(0.48).lineLimit(1).foregroundStyle(tint)
                        .padding(.horizontal,full ? 4 : 1)
                        .overlay(RoundedRectangle(cornerRadius:2).stroke(tint.opacity(full ? 0.85 : 0),lineWidth:1.4))
                        .rotationEffect(.degrees(full ? -3 : 0))
                    }
                }.frame(height:h*0.50)
                Text(full && status.isEmpty && !empty ? (next ? "Next due" : wide ? "Books due by "+Rules.format(Rules.add(3,to:now),"MMM d") : "Books due") : tiny && next && status.isEmpty ? Rules.format(date,"d") : wide || full ? label : empty ? "Book" : "Due")
                    .font(.system(size:max(10,h*0.165),weight:.bold,design:.serif)).minimumScaleFactor(0.78)
                    .foregroundStyle(brown).frame(height:h*0.25)
            }.padding(.horizontal,h*0.13)
        }.overlay(RoundedRectangle(cornerRadius:5).strokeBorder(c.isPopupOpen ? gold : c.isHovered ? paper : .clear,lineWidth:2))
        .brightness(c.isHovered ? 0.07 : 0).scaleEffect(c.isPressed ? 0.90 : 1)
        .tileValue(full && !empty && status.isEmpty ? "Earliest due "+Rules.format(date,"MMM d")+", "+String(count)+" due within three days or overdue" : (tiny && next ? Rules.format(date,"MMM d") : value)+" "+label)
    }
}

struct InkButton:ButtonStyle {
    var solid = false
    func makeBody(configuration:Configuration)->some View {
        configuration.label.font(.system(size:13,weight:.bold,design:.serif))
            .padding(.horizontal,9).frame(minHeight:26)
            .foregroundStyle(solid ? paper : plum)
            .background(solid ? plum : paper.opacity(0.55))
            .overlay(RoundedRectangle(cornerRadius:3).stroke(plum,lineWidth:1))
            .opacity(configuration.isPressed ? 0.55 : 1)
    }
}
struct FileCard:View {
    let ledger:Ledger
    let now:Date
    let phase:String
    var showReturn = false
    var impact = false
    @ObservedObject var desk = Desk.shared
    @State var selected:Set<UUID> = []
    @State var issue = ""
    @State var player:AVAudioPlayer?
    @Environment(\.accessibilityReduceMotion) var reduce
    @State var snapshot:[Loan]?
    @State var targets:Set<UUID> = []
    @State var lift:CGFloat = -92
    @State var shift:CGFloat = 0
    @State var pressed = false
    @State var landed = false
    @State var strikeTask:Task<Void,Never>?
    var visible:[Loan] {snapshot ?? ledger.books}
    var groups:[String:[Loan]] { Dictionary(grouping:visible,by:{$0.library}) }
    func commit(_ copy:Ledger,_ book:Loan) {
        desk.save(copy)
        issue = ""
        strike([book.id],returning:false)
    }
    func strike(_ ids:Set<UUID>,returning:Bool) {
        targets = ids
        landed = reduce
        lift = -92
        shift = 0
        pressed = false
        if reduce && !returning { targets = []; return }
        strikeTask = Task { @MainActor in
            do {
                if !reduce {
                    try await Task.sleep(for:.milliseconds(45))
                    withAnimation(.easeIn(duration:0.20)){ lift = 0 }
                    try await Task.sleep(for:.milliseconds(200))
                    landed = true
                    if let url = DMResources.url("thump.wav") {
                        player = try? AVAudioPlayer(contentsOf:url)
                        player?.play()
                    }
                    withAnimation(.easeOut(duration:0.04)){pressed = true; shift = -1.8}
                    try await Task.sleep(for:.milliseconds(45))
                    withAnimation(.linear(duration:0.05)){shift = 1.5}
                    try await Task.sleep(for:.milliseconds(55))
                    withAnimation(.easeOut(duration:0.06)){shift = 0; pressed = false}
                    try await Task.sleep(for:.milliseconds(55))
                    withAnimation(.easeOut(duration:0.20)){ lift = -92 }
                    try await Task.sleep(for:.milliseconds(210))
                }
                if returning {try await Task.sleep(for:.milliseconds(340))}
                targets = []
                snapshot = nil
                if returning {selected = []}
                strikeTask = nil
            } catch {return}
        }
    }
    var body:some View {
        VStack(spacing:7) {
            HStack {
                Image(systemName:"books.vertical.fill")
                Text("Due Slips").font(.custom("Georgia-Bold",size:25))
                Spacer()
                if phase.isEmpty && ledger.draft == nil {
                    Button("+ Add book"){ var l = ledger; l.draft = Draft.fresh(Date()); desk.save(l,update:false) }.buttonStyle(InkButton(solid:true))
                }
            }.foregroundStyle(leather)
            Rectangle().fill(redInk.opacity(0.7)).frame(height:1)
            if !desk.warning.isEmpty {
                HStack { Text(desk.warning); Button("Retry"){desk.save(ledger)} }.foregroundStyle(redInk)
            }
            if !phase.isEmpty {
                Spacer()
                Text(phase == "Retry" ? "Couldn’t read your slips" : "Opening the library pocket…").font(.headline)
                if phase == "Retry" { Button("Try again"){Task {await desk.load()}} }
                Spacer()
            } else if let draft = ledger.draft {
                form(draft)
            } else if visible.isEmpty {
                Spacer()
                Text("NO BOOKS OUT").font(.system(size:19,weight:.bold,design:.monospaced)).foregroundStyle(plum).padding(9).border(plum,width:2).rotationEffect(.degrees(-5))
                Text("Add a book to file your first due slip.").padding(.top,15)
                Spacer()
            } else {
                HStack {
                    Text("\(visible.count) borrowed")
                    Spacer()
                    Text("Possible fines  "+Rules.money(visible.reduce(Decimal.zero){$0+$1.charge(now)})).foregroundStyle(redInk)
                }.font(.system(size:13,weight:.semibold,design:.monospaced))
                ScrollViewReader { proxy in
                    ScrollView {
                        VStack(spacing:8) {
                            ForEach(groups.keys.sorted(),id:\.self){ name in
                                Text(name).font(.custom("Georgia-Bold",size:17)).frame(maxWidth:.infinity,alignment:.leading)
                                    .padding(5).foregroundStyle(paper).background(leather)
                                ForEach((groups[name] ?? []).sorted{$0.due < $1.due}){ b in row(b).id(b.id).zIndex(targets.contains(b.id) ? 1 : 0) }
                            }
                        }.padding(.vertical,3)
                    }.onAppear {if let id = targets.first {proxy.scrollTo(id,anchor:.center)}}
                    .onChange(of:targets.first){_,id in if let id {proxy.scrollTo(id,anchor:.center)}}
                }
            }
            if !issue.isEmpty {Text(issue).foregroundStyle(redInk)}
            if !desk.notice.isEmpty { HStack {Text(desk.notice); Button("Retry"){desk.refresh()} } }
            HStack {
                if phase.isEmpty {
                    Button {var l = ledger; l.alerts = !ledger.enabled; desk.save(l)} label:{
                        Label(ledger.enabled ? "Reminders on" : "Reminders off",systemImage:ledger.enabled ? "bell.fill":"bell.slash")
                    }
                    Spacer()
                    if ledger.draft != nil {
                        Button("Cancel"){var l = ledger; l.draft = nil; issue = ""; desk.save(l,update:false)}
                        Button("Stamp date"){
                            do {
                                let b = try desk.state.draft?.loan()
                                if let b {var l = desk.state; l.books.append(b); l.draft = nil; commit(l,b)}
                            } catch {issue = (error as? Issue)?.message ?? "Check the fields."}
                        }.buttonStyle(InkButton(solid:true))
                    } else if !selected.isEmpty {
                        Button("Return selected (\(selected.count))"){
                            var l = ledger
                            snapshot = ledger.books
                            l.returnBooks(selected)
                            desk.save(l)
                            strike(selected,returning:true)
                        }.buttonStyle(InkButton(solid:true))
                    } else { Text(ledger.books.isEmpty ? "Local records" : "Tick books to return").italic() }
                }
            }.frame(height:42).padding(.top,34)
        }.font(.system(size:14,design:.serif)).foregroundStyle(brown)
        .buttonStyle(InkButton()).padding(.horizontal,35).padding(.top,26).padding(.bottom,15)
        .background(Cover(large:true))
        .overlayPreferenceValue(StampPosition.self){ positions in
            GeometryReader { geometry in
                ForEach(visible.filter{positions[$0.id] != nil}) { book in
                    if let anchor = positions[book.id] {
                        let rect = geometry[anchor]
                        if rect.midY > 95 && rect.midY < geometry.size.height-90 {
                            RubberStamp(height:impact ? 0 : lift,shake:shift,pressed:impact || pressed,tint:snapshot != nil || book.date < Rules.cal.startOfDay(for:now) ? redInk : plum)
                                .opacity(impact || lift == 0 ? 1 : 0)
                                .position(x:rect.midX,y:rect.midY)
                        }
                    }
                }
            }.allowsHitTesting(false)
        }
        .disabled(!targets.isEmpty)
        .onDisappear {strikeTask?.cancel()}

    }
    func row(_ b:Loan)->some View {
        let days = Rules.distance(now,b.date)
        let tint = days < 0 ? redInk : plum
        return VStack(spacing:5) {
            HStack {
                Button {if !selected.insert(b.id).inserted {selected.remove(b.id)}} label:{
                    Image(systemName:selected.contains(b.id) || (showReturn && b.id == ledger.books.first?.id) ? "checkmark.square.fill":"square").font(.system(size:19)).foregroundStyle(plum).frame(width:23,height:26)
                }.buttonStyle(.plain).accessibilityLabel("Select "+b.title)
                VStack(alignment:.leading,spacing:3) {
                    Text(b.title).font(.custom("Georgia-Bold",size:15)).fixedSize(horizontal:false,vertical:true)
                    Text(b.borrower).fixedSize(horizontal:false,vertical:true)
                }
                Spacer()
                VStack(spacing:5) {
                    let active = targets.contains(b.id)
                    let returned = (showReturn && b.id == ledger.books.first?.id) || (active && snapshot != nil && (landed || reduce))
                    Impression(words:returned ? "RETURNED" : Rules.format(b.date,"MMM dd yyyy").uppercased(),tint:returned ? redInk : tint,size:returned ? 15 : 13)
                        .frame(width:108,height:24)
                        .opacity(active && snapshot == nil && !landed && !reduce ? 0 : 1)
                        .anchorPreference(key:StampPosition.self,value:.bounds){ anchor in
                            (active && !reduce || impact && b.id == ledger.books.first?.id) ? [b.id:anchor] : [:]
                        }
                    Text(days < 0 ? "\(-days) day\(days == -1 ? "" : "s") late · "+Rules.money(b.charge(now)) : days == 0 ? "Due today" : "Due in \(days) "+(days == 1 ? "day":"days")).font(.system(size:12,weight:.semibold))
                }.foregroundStyle(tint).fixedSize().padding(.trailing,4)
            }
            HStack {
                Text("Renewed \(b.used)/\(b.limit) · "+Rules.money(Decimal(b.fine))+"/day").font(.system(size:12))
                Spacer()
                if let next = b.renewed() {
                    Button("Renew +\(b.length) days"){
                        var l = ledger
                        if let i = l.books.firstIndex(where:{$0.id == b.id}) {l.books[i] = next; selected.remove(b.id); commit(l,next)}
                    }
                } else { Text(b.used == b.limit ? "No renewals left":"Date out of range").italic() }
            }.padding(.leading,30)
            Rectangle().fill(leather.opacity(0.32)).frame(height:1)
        }
    }
    func form(_ draft:Draft)->some View {
        ScrollView {
            VStack(alignment:.leading,spacing:8) {
                Text("New loan").font(.custom("Georgia-Bold",size:19)).foregroundStyle(plum)
                field("Book title",\.title)
                field("Borrowed by",\.borrower)
                field("Library",\.library)
                HStack {
                    Text("Due date").font(.system(size:13,weight:.bold,design:.serif))
                    Spacer()
                    DatePicker("Due date",selection:Binding(get:{
                        Rules.parse(draft.due) ?? now
                    },set:{ date in
                        var l = desk.state
                        l.draft?.due = Rules.format(date)
                        desk.save(l,update:false)
                    }),in:(Rules.parse("1900-01-01") ?? now)...(Rules.parse("9999-12-31") ?? now),displayedComponents:.date)
                    .labelsHidden().datePickerStyle(.compact).tint(plum)
                    .environment(\.locale,Locale(identifier:"en_US"))
                    .environment(\.colorScheme,.light)
                }.padding(5).background(paper)
                .overlay(alignment:.bottom){Rectangle().fill(leather.opacity(0.5)).frame(height:1)}
                .onAppear {
                    if Rules.parse(draft.due) == nil, desk.state.draft != nil {
                        var l = desk.state
                        l.draft?.due = Rules.format(now)
                        desk.save(l,update:false)
                    }
                }
                HStack {field("Loan days",\.length); field("Renewals allowed",\.limit)}
                field("Daily fine · optional",\.fine)
                Text("Use one currency for all books. Reminders arrive at 9 AM two days before and on the due date.").font(.system(size:12))
            }.padding(3)
        }
    }
    func field(_ label:String,_ path:WritableKeyPath<Draft,String>)->some View {
        VStack(alignment:.leading,spacing:2) {
            Text(label).font(.system(size:12,weight:.bold,design:.serif))
            TextField("",text:Binding(get:{(desk.state.draft ?? ledger.draft)?[keyPath:path] ?? ""},set:{ value in
                var l = desk.state
                l.draft?[keyPath:path] = value
                desk.save(l,update:false)
            })).accessibilityLabel(label).textFieldStyle(.plain).foregroundStyle(plum).tint(plum)
                .font(.system(size:15,design:.monospaced)).padding(5).background(paper)
                .overlay(alignment:.bottom){Rectangle().fill(leather.opacity(0.5)).frame(height:1)}
        }
    }
}
