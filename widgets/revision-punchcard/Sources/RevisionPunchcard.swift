import DockMagicKit
import SwiftUI

struct RevisionPunchcard: DockWidget {
    let id = "revision-punchcard"
    let name = "Revision Punchcard"
    let symbol = "ticket"
    var handlesGlyphTier: Bool { true }
    var tileChrome: TileChrome { .fullBleed }
    var tileWidth: TileWidth { .wide }
    var previewStates: [PreviewState] { [.empty, .loading, .failed] }
    var previewExamples: [String] { ["Extra", "Stack"] }
    var popupSizing: PopupSizing {
        let s = CGSize(width: 440, height: 530)
        return PopupSizing(preferred: s, min: s, max: s)
    }
    func tile(_ c: TileContext) -> some View { Ticket(c: c) }
    func popup(_ c: PopupContext) -> some View { Desk(c: c) }
}

struct WideTicket:View {
    let job:Job
    let w:CGFloat
    let h:CGFloat
    var body:some View {
        let count = min(max(job.included,job.count),max(1,min(9,Int((w-14)/(job.count >= 10 ? 29 : 21)))))
        let start = max(0,job.count-count)
        let large = h >= 82
        let diameter = min(large ? 20 : 14,(w-16)/CGFloat(max(1,count))-13)
        let total = "+" + job.money(job.total)
        let compact = "+" + (Decimal(job.total)/100).formatted(.number.notation(.compactName).precision(.significantDigits(1...3)))
        VStack(spacing:large ? 5 : 3) {
            if large {
                ViewThatFits(in:.horizontal) {
                    Text(verbatim:job.client).fixedSize()
                    Text("Revision rounds")
                }.font(.system(size:13,weight:.bold,design:.serif))
            }
            HStack(spacing:3) {
                if !large && !job.used {
                    ViewThatFits(in:.horizontal) {
                        Text(verbatim:job.client).fixedSize()
                        Text("Rounds")
                    }.font(.system(size:10,weight:.bold)).fontWidth(.condensed)
                    Spacer(minLength:0)
                }
                ViewThatFits(in:.horizontal) {
                    Text("\(job.count) of \(job.included)").fixedSize()
                    Text("\(job.count)/\(job.included)").fixedSize()
                }.font(.system(size:large ? min(32,h*0.30) : 17,weight:.heavy,design:.rounded))
                if job.used {
                    ViewThatFits(in:.horizontal) {
                        Text(verbatim:total).fixedSize()
                        Text(verbatim:compact).minimumScaleFactor(0.85)
                    }.font(.system(size:large ? 15 : 11,weight:.bold)).fontWidth(.condensed)
                }
            }
            Rule()
            HStack(spacing:large ? 5 : 3) {
                ForEach(start..<(start+count),id:\.self) { i in
                    HStack(spacing:1) {
                        Text("\(i+1)").font(.system(size:10,weight:.bold,design:.monospaced))
                        Spot(number:i+1,cut:i < job.count,size:max(5,diameter - (i >= 9 ? 6 : 0)),showNumber:false)
                    }
                }
            }
        }.padding(.horizontal,7).frame(maxWidth:.infinity,maxHeight:.infinity)
    }
}

struct Ticket: View {
    let c: TileContext
    @ObservedObject var book = Book.live
    @Environment(\.dmTheme) var t
    var body: some View {
        let job = c.isPreview ? (c.previewState == .empty ? nil : Ledger.example(c.previewExample).busiest) : book.data.busiest
        let wait = c.isPreview ? c.previewState == .loading : book.loading
        let error = c.isPreview ? c.previewState == .failed : book.failed || book.unsaved
        let red = error || (!wait && job?.used == true)
        let full = c.tier == .full
        let tiny = c.tier == .glyph
        let w = c.size.width
        let h = c.size.height
        let active = !wait && !error ? job : nil
        let status = error ? "Retry" : wait ? "Wait" : "New job"
        let label = active.map { "\($0.count) of \($0.included)" } ?? status
        let short = active.map { "\($0.count)/\($0.included)" } ?? (error ? "Fix" : wait ? "Wait" : "New")
        let sideStrip = !tiny && (!full || h < 79)
        let n = min(max(active?.included ?? 3,active?.count ?? 0),sideStrip ? max(3,Int((h-6)/7)) : 9)
        let diameter = sideStrip ? min(13,(h-10)/CGFloat(n)-2) : min(17,(w-10)/CGFloat(n)-3)
        let charge = active.map { "+" + $0.money($0.total) } ?? ""
        let big = full ? min(32,h*0.33) : tiny ? min(15,w*0.31) : min(19,h*0.4)
        let layout = sideStrip ? AnyLayout(VStackLayout(spacing:2)) : AnyLayout(HStackLayout(spacing:3))
        let spots = layout {
            ForEach(0..<n,id:\.self) { i in
                Spot(number:i+1,cut:i < (active?.count ?? 0),size:max(3,diameter))
            }
        }
        Group {
        if full && c.edge == .bottom, let active {
            WideTicket(job:active,w:w,h:h)
        } else {
        HStack(spacing:sideStrip ? 3 : 0) {
            VStack(spacing:full ? 2 : 0) {
                if full && (!red || h >= 67), let active {
                    ViewThatFits(in:.horizontal) {
                        Text(verbatim:active.client).font(.system(size:10,weight:.bold)).fontWidth(.condensed).fixedSize()
                        Text("Rounds")
                    }.font(.system(size:10.5,weight:.bold,design:.serif))
                    Rectangle().frame(height:1).opacity(0.55)
                }
                ViewThatFits(in:.horizontal) {
                    Text(verbatim:label).fixedSize()
                    Text(verbatim:short).minimumScaleFactor(0.76)
                }.font(.system(size:max(11,big),weight:.heavy,design:.rounded)).monospacedDigit()
                if red && !tiny, let active {
                    ViewThatFits(in:.horizontal) {
                        Text(verbatim:charge).fixedSize()
                        Text(verbatim:"+" + String(active.currency) + active.money(active.total).dropFirst(4)).fixedSize()
                        Text(verbatim:"+" + (Decimal(active.total)/100).formatted(.number.notation(.compactName).precision(.significantDigits(1...3)))).minimumScaleFactor(0.85)
                    }.font(.system(size:full ? 13 : 10,weight:.bold)).fontWidth(.condensed)
                }
                if !sideStrip && !tiny { spots }
            }.frame(maxWidth:.infinity)
            if sideStrip {
                Rectangle().frame(width:1).opacity(0.4).padding(.vertical,4)
                spots
            }
        }.lineLimit(1).padding(.horizontal,tiny ? 3 : full ? 7 : 4)
        .frame(maxWidth:.infinity,maxHeight:.infinity)
        }
        }
        .stock(red,radius:tiny ? 2 : full ? 5 : 3)
        .overlay(RoundedRectangle(cornerRadius:4).strokeBorder(cream,lineWidth:c.isPopupOpen ? 2 : 0))
        .brightness(c.isHovered ? 0.08 : 0).scaleEffect(c.isPressed ? 0.92 : 1)
        .padding(1).tileValue(label + (red ? " " + charge : ""))
    }
}

struct Desk: View {
    let c: PopupContext
    @ObservedObject var book = Book.live
    @Environment(\.dmTheme) var t
    @Environment(\.accessibilityReduceMotion) var reduce
    @State var selected: UUID?
    @State var adding = false
    @State var stack = false
    @State var copied = false
    @State var copyFailed = false
    @State var punched: Int?
    var paperTint: Color { cream }
    var data: Ledger {
        c.isPreview ? (c.previewState == .empty ? Ledger() : Ledger.example(c.previewExample)) : book.data
    }
    var body: some View {
        let current = data.jobs.first { $0.id == selected } ?? data.busiest
        VStack(alignment: .leading,spacing: 14) {
            HStack {
                Label("Revision Punchcard",systemImage:"ticket").font(DMDesign.popupTitle)
                Spacer()
                if !data.jobs.isEmpty && (c.isPreview ? (c.previewState != .failed && c.previewState != .loading) : !book.failed && !book.loading && !book.unsaved) {
                    Button("Jobs") { stack = true; adding = false; punched = nil }
                    if !adding && (stack || current != nil) { Button("New job") { adding = true; stack = false; punched = nil } }
                }
            }
            if c.isPreview ? c.previewState == .loading : book.loading {
                notice("Opening your cards", "Reading jobs saved on this Mac.", "tray")
            } else if c.isPreview ? c.previewState == .failed : book.failed {
                notice("Can’t open your cards", "Editing is paused to protect saved rounds.", "exclamationmark.triangle")
                Button("Retry") { Task { await book.load() } }.buttonStyle(Stamp(primary:true))
            } else if !c.isPreview && book.unsaved {
                notice("Changes haven’t been saved", "Keep the app running and retry saving.", "exclamationmark.triangle")
                Button("Retry save") { book.save() }
            } else if stack || (c.isPreview && c.previewExample == "Stack") {
                list
            } else if adding || current == nil {
                form
            } else if let current {
                card(current)
            }
        }.padding(16).frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.topLeading)
        .background(Color(red:0.105,green:0.105,blue:0.112)).buttonStyle(Stamp()).foregroundStyle(cream).tint(cream)
        .overlay(alignment:.bottom) {
            if book.limit && !c.isPreview {
                HStack {
                    Text("Storage limit reached. Last edit declined.")
                    Button("OK") { book.limit = false }
                }.padding().background(t.raised,in:RoundedRectangle(cornerRadius:12))
            }
        }
    }
    func notice(_ title:String,_ subtitle:String,_ icon:String) -> some View {
        VStack(spacing:12) {
            Image(systemName:icon).font(.system(size:26)).foregroundStyle(paperTint)
            Text(title).font(DMDesign.popupTitle)
            Text(subtitle).foregroundStyle(t.secondaryText)
        }.frame(maxWidth:.infinity,maxHeight:.infinity).background(paperTint.opacity(0.08),in:RoundedRectangle(cornerRadius:12))
    }
    func open(_ id:UUID?) {
        selected = id
        adding = false
        stack = false
        copied = false
        punched = nil
    }
    var list: some View {
        ScrollView {
            VStack(alignment:.leading,spacing:12) {
                ForEach([false,true],id:\.self) { done in
                    let jobs = data.jobs.filter { ($0.finished == true) == done }
                    Label(done ? "Finished stack" : "Active jobs",systemImage:done ? "square.stack.3d.up" : "ticket").font(.headline).foregroundStyle(paperTint)
                    if jobs.isEmpty { Text(done ? "No finished jobs yet." : "No active jobs.") }
                    ForEach(jobs) { job in
                        Button { open(job.id) } label: {
                            HStack {
                                Text(verbatim:job.client).multilineTextAlignment(.leading)
                                Spacer()
                                Text("\(job.count) of \(job.included)").bold().fixedSize()
                                Image(systemName:"chevron.right")
                            }.font(.system(size:15,weight:.bold,design:.serif)).padding(16).stock(job.used)
                            .background {
                                if done {
                                    ForEach([8,4],id:\.self) { d in
                                        Rectangle().fill(cream.opacity(d == 8 ? 0.5 : 0.8)).padding(.horizontal,CGFloat(d)).offset(y:CGFloat(d))
                                    }
                                }
                            }.padding(.bottom,done ? 8 : 0)
                        }.buttonStyle(.plain)
                    }
                }
            }.frame(maxWidth:.infinity,alignment:.leading)
        }
    }
    func field<V>(_ key: WritableKeyPath<Quote,V>) -> Binding<V> {
        Binding(get:{ (data.quote ?? Quote())[keyPath:key] },set:{ v in
            book.edit { ledger in
                var q = ledger.quote ?? Quote()
                q[keyPath:key] = v
                ledger.quote = q
            }
        })
    }
    func ruledField(_ label:String, _ hint:String, _ key:WritableKeyPath<Quote,String>) -> some View {
        VStack(alignment:.leading,spacing:4) {
            Text(verbatim:label).font(.system(size:11,weight:.bold,design:.monospaced)).tracking(1.2)
            TextField(label,text:field(key),prompt:Text(verbatim:hint).foregroundColor(printInk.opacity(0.63)))
                .textFieldStyle(.plain).font(.system(size:18,weight:.medium,design:.serif))
                .frame(height:26)
            Rectangle().frame(height:1).opacity(0.7)
        }
    }
    func adjust(_ increase:Bool, _ q:Quote) -> some View {
        Button {
            book.edit { ledger in
                var quote = ledger.quote ?? Quote()
                quote.adjust(increase)
                ledger.quote = quote
            }
        } label: {
            Image(systemName:increase ? "plus" : "minus").frame(width:34,height:34).contentShape(Rectangle())
        }.accessibilityLabel(increase ? "Add included round" : "Remove included round")
            .disabled(increase ? q.included >= 9 : q.included <= 1)
    }
    var form: some View {
        let q = data.quote ?? Quote()
        return VStack(alignment:.leading,spacing:16) {
            HStack {
                Text(data.jobs.isEmpty ? "Start your first card" : "Start a new card").font(.system(size:22,weight:.bold,design:.serif))
                Spacer()
                Text("QUOTE").font(.system(size:11,weight:.bold,design:.monospaced)).tracking(2)
            }
            Rectangle().frame(height:2)
            ruledField("CLIENT","Client name",\.client)
            HStack(spacing:10) {
                Text("Included rounds").font(.system(size:17,weight:.bold,design:.serif))
                Spacer()
                adjust(false,q)
                Text("\(q.included)").font(.system(size:22,weight:.heavy)).monospacedDigit().frame(width:24)
                adjust(true,q)
            }
            HStack(spacing:8) {
                ForEach(1...q.included,id:\.self) { i in
                    Spot(number:i,cut:false,size:26)
                }
            }.frame(maxWidth:.infinity)
            Rule()
            HStack(spacing:18) {
                ruledField("CURRENCY","Code",\.currency).frame(width:92)
                ruledField("PRICE PER EXTRA ROUND","Amount",\.price)
            }
            Text(q.client.count > 60 ? "Use up to 60 characters for the client." : q.job.map { "Each extra round costs \($0.money($0.rate))." } ?? "Enter a client, a currency code and a price below one billion with up to two decimal places.")
                .font(.system(size:13)).fixedSize(horizontal:false,vertical:true)
            Spacer(minLength:0)
            Button {
                if let job = q.job, book.edit({ $0.jobs.insert(job,at:0); $0.quote = Quote(currency:q.currency.uppercased()) }) { open(job.id) }
            } label: {
                Label("Create card",systemImage:"ticket").frame(maxWidth:.infinity,minHeight:39).contentShape(Rectangle())
            }.disabled(q.job == nil)
        }.buttonStyle(InkStamp()).tint(printInk).environment(\.colorScheme,.light).padding(22).stock(radius:11)
    }
    @discardableResult func update(_ job: Job,_ change:(inout Job)->Void) -> Bool {
        book.edit { ledger in
            if let i = ledger.jobs.firstIndex(where:{$0.id == job.id}) { change(&ledger.jobs[i]) }
        }
    }
    func card(_ j:Job) -> some View {
        let done = j.finished == true
        return VStack(alignment:.leading,spacing:10) {
            PaperCard(job:j, punched:reduce ? nil : punched).id(j.id).zIndex(2)
            if !done {
                if j.count == 99 { Text("Card full at 99 rounds.") }
                else {
                    HStack {
                        TextField("What changed?",text:Binding(get:{ j.draft ?? "" },set:{ value in update(j){ $0.draft = value } }))
                        Button {
                            if update(j,{ $0.punch() }) { punched = j.count; copied = false }
                        } label: { Label(j.used ? "Punch extra" : "Punch round",systemImage:"circle.dashed") }.buttonStyle(Stamp(primary:true)).disabled(!j.canPunch)
                    }.controlSize(.large)
                    if (j.draft ?? "").count > 160 { Text("Use up to 160 characters.").foregroundStyle(t.critical) }
                }
            }
            Stub(job:j)
            HStack {
                Button(copied ? "Copied" : copyFailed ? "Retry copy" : "Copy client note") { Task { do { try await DM.copy(j.note); copied = true; copyFailed = false } catch { copied = false; copyFailed = true } } }.disabled(j.count == 0)
                Spacer()
                if !done && j.count > 0 {
                    Button("Undo last") {
                        update(j) { $0.draft = $0.entries.popLast()?.change }
                        punched = nil
                        copied = false
                    }.disabled(!(j.draft ?? "").isEmpty)
                }
                Button(done ? "Reopen" : "Finish job") {
                    if update(j,{ $0.finished = !done }) { open(done ? j.id : nil); stack = !done }
                }
            }
        }
    }
}
