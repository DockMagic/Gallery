import DockMagicKit
import SwiftUI

struct SubmissionsPopup: View {
    let c: PopupContext
    @ObservedObject var model = PostOffice.shared
    @State var tab: SectionKind = .log
    @State var confirmWithdrawal: UUID?
    var data: MailViewData { MailViewData(model,preview:c.isPreview,state:c.previewState,example:c.previewExample) }
    var book: Book { data.book }

    func change(_ b: Book, delivery: Letter? = nil) {
        guard !c.isPreview else { return }
        model.update(b,delivery:delivery)
    }
    func edit(_ draft: Draft?) {
        var b = book
        b.draft = draft
        change(b)
    }
    func finish(_ draft: Draft, delete: Bool) {
        var b = book
        tab = draft.kind
        if delete {
            b.remove(draft)
            change(b)
        } else {
            let outcome = draft.letter.flatMap { l -> Letter? in
                let old = b.letters.first { $0.id == l.id }
                return old?.status != l.status ? l : nil
            }
            b.apply(draft,today:data.today)
            if draft.kind == .log || (draft.id == nil && draft.kind != .stamps && b.letters.isEmpty) { tab = .log }
            change(b,delivery:outcome)
        }
    }
    var next: SectionKind {
        if tab != .log { return tab }
        if book.pieces.isEmpty { return .pieces }
        if book.markets.isEmpty { return .markets }
        return .log
    }
    func begin() {
        if next == .log, let p = book.pieces.first, let m = book.markets.first {
            edit(Draft(kind:.log,letter:Letter(piece:p.id,market:m.id,sent:data.today,stamp:book.designs.first?.id)))
        } else { edit(Draft(kind:next)) }
    }
    var body: some View {
        let d = data
        VStack(spacing:0) {
            masthead(d)
            BorderTape().frame(height:7)
            if d.face == .unsaved {
                HStack {
                    Text(model.unsaved ?? "Save failed.").font(.system(size:12,weight:.semibold))
                    Spacer()
                    Button("Retry") { model.save() }.buttonStyle(PaperButton(tint:.vermilion,compact:true))
                }.padding(8).background(Color.coral.opacity(0.4))
            }
            if d.face == .loading || d.face == .failed {
                welcome(d.face)
            } else if let draft = book.draft {
                Editor(book:book,today:d.today,draft:Binding(get:{c.isPreview ? draft : (model.book.draft ?? draft)},set:{edit($0)}),
                       cancel:{ tab = draft.kind; edit(nil) },finish:finish,
                       choice:c.isPreview && c.previewExample == "Calendar" ? .sent : nil)
            } else {
                tools
                if isEmpty { welcome(.ready) }
                else {
                    ScrollView {
                        LazyVStack(alignment:.leading,spacing:0) {
                            if tab == .log { logRows }
                            else { library }
                        }.padding(.horizontal,21).padding(.bottom,16)
                    }.id(tab)
                }
            }
            BorderTape().frame(height:6)
        }
        .foregroundStyle(Color.ink)
        .frame(width:c.size.width,height:c.size.height)
        .background(LinearGradient(colors:[.paper,Color(red:0.955,green:0.902,blue:0.79)],startPoint:.topLeading,endPoint:.bottomTrailing))
        .environment(\.colorScheme,.light)
        .environment(\.locale,Locale(identifier:"en_US"))
        .tint(.blueMail)
        .task { if !c.isPreview { await model.load() } }
    }
    func masthead(_ d: MailViewData) -> some View {
        let waiting = book.waiting
        let late = book.lateCount(d.today)
        return ZStack {
            Color.desk
            if let f = d.delivery {
                MailFlight(flight:f,start:CGPoint(x:77,y:60),end:CGPoint(x:357,y:43),width:100,lift:9).id(f.id)
            } else {
                HStack(spacing:20) {
                    MailStack(letters:waiting,stamp:book.design(waiting.first?.stamp),urgent:late>0)
                        .frame(width:100,height:78)
                        .overlay(alignment:.bottomTrailing) {
                            if waiting.count>3 { Text("+\(waiting.count-3)").font(type(12)).padding(4).background(Color.blueMail,in:Capsule()) }
                        }
                    VStack(alignment:.leading,spacing:5) {
                        Text("Submissions").font(serif(33))
                        if book.letters.isEmpty {
                            Text("A writer’s mail log").font(.system(size:15,design:.serif)).italic()
                        } else {
                            HStack(spacing:9) {
                                Text("\(waiting.count) out")
                                Text("·")
                                Text(late>0 ? "\(late) overdue for query" : "None overdue").foregroundStyle(late>0 ? Color.coral : Color.paper)
                            }.font(.system(size:13,weight:.semibold))
                        }
                    }
                    Spacer(minLength:0)
                    if !book.letters.isEmpty {
                        VStack(spacing:1) {
                            Text("ACCEPTED").font(type(10)).tracking(0.4)
                            Text(book.rate).font(serif(20)).minimumScaleFactor(0.8).lineLimit(1)
                            Text("\(book.accepted) of \(book.decisions)").font(type(10)).lineLimit(1).minimumScaleFactor(0.7)
                        }.frame(width:76,height:76)
                        .overlay(Circle().stroke(lineWidth:1))
                        .padding(4).overlay(Circle().stroke(lineWidth:2.5))
                        .rotationEffect(.degrees(7)).foregroundStyle(Color.coral)
                        .help("Accepted divided by accepted and rejected submissions")
                    } else {
                        Postage().frame(width:59,height:59).rotationEffect(.degrees(9))
                    }
                }.padding(.horizontal,25).foregroundStyle(Color.paper)
            }
        }.frame(height:112)
    }
    var tools: some View {
        HStack(spacing:4) {
            ForEach(SectionKind.allCases,id:\.self) { kind in
                Button(kind.rawValue) { tab = kind; confirmWithdrawal = nil }
                    .buttonStyle(PaperButton(tint:.ink,filled:tab==kind,compact:true))
            }
            Spacer()
            if !isEmpty {
                Button("+ Add \(next.noun)") { begin() }.buttonStyle(PaperButton(tint:.vermilion,filled:true))
            }
        }.padding(.horizontal,19).padding(.vertical,14)
    }
    var isEmpty: Bool {
        switch tab {
        case .log: book.letters.isEmpty
        case .pieces: book.pieces.isEmpty
        case .markets: book.markets.isEmpty
        case .stamps: book.designs.isEmpty
        }
    }
    func welcome(_ face: Face) -> some View {
        let title = face == .loading ? "Opening your mail log" : face == .failed ? "Couldn’t open your mail log" :
            next == .pieces ? "What are you sending?" : next == .markets ? "Where is it going?" :
            next == .stamps ? "Make your own postage" : "Ready for your first submission"
        let explanation = face == .loading ? "Reading the entries saved on this Mac." :
            face == .failed ? "Your saved file is untouched. Try reading it again." :
            next == .pieces ? "Start with a title and a word or line count. Then add a magazine and log the date you sent your work." :
            next == .markets ? "Add a magazine, its usual reply time and its policy on simultaneous submissions." :
            next == .stamps ? "Draw a stamp in five ink colors and use it on your envelopes." :
            "Choose a piece, a market and the day you sent it."
        return VStack(spacing:16) {
            Spacer()
            if next == .stamps && face == .ready {
                Postage().frame(width:132,height:132).rotationEffect(.degrees(-7))
            } else {
                Envelope(status:face == .failed ? .rejected : .waiting)
                    .frame(width:201,height:134).rotationEffect(.degrees(-7)).shadow(color:.ink.opacity(0.28),radius:5,y:6)
            }
            Text(title).font(serif(23)).padding(.top,10)
            Text(explanation).font(.system(size:15)).multilineTextAlignment(.center).lineSpacing(3).frame(maxWidth:340)
            if face == .failed {
                Button("Try again") { Task { await model.load() } }.buttonStyle(PaperButton(tint:.vermilion,filled:true))
            } else if face == .ready {
                Button("Add \(next.noun)") { begin() }.buttonStyle(PaperButton(tint:.sea,filled:true))
            }
            Spacer()
        }.frame(maxWidth:.infinity,maxHeight:.infinity)
    }
    @ViewBuilder var logRows: some View {
        let pending = book.withdrawals
        if !pending.isEmpty {
            VStack(alignment:.leading,spacing:6) {
                FieldTitle("Accepted elsewhere · withdraw checklist")
                Text("Contact each market, then mark it withdrawn here.").font(.system(size:12))
                ForEach(pending) { l in
                    HStack {
                        Text("\(book.piece(l.piece)?.name ?? "")  ·  \(book.market(l.market)?.name ?? "")").font(.system(size:13,weight:.medium))
                        Spacer()
                        if confirmWithdrawal == l.id {
                            Button("Cancel") { confirmWithdrawal = nil }.buttonStyle(PaperButton(compact:true))
                            Button("Confirm withdrawn") {
                                var revised = l
                                revised.status = .withdrawn
                                revised.closed = data.today
                                finish(Draft(kind:.log,id:l.id,letter:revised),delete:false)
                                confirmWithdrawal = nil
                            }.buttonStyle(PaperButton(tint:.sea,filled:true,compact:true))
                        } else {
                            Button("□  Mark withdrawn") { confirmWithdrawal = l.id }.buttonStyle(PaperButton(tint:.sea,compact:true))
                        }
                    }
                }
            }.padding(11).background(Color.sea.opacity(0.10),in:RoundedRectangle(cornerRadius:9)).padding(.bottom,10)
        }
        let days = Dictionary(book.markets.map { ($0.id,$0.days) },uniquingKeysWith:{ a,_ in a })
        let sorted = book.waiting.sorted { a,b in
            a.sent.plus(days[a.market] ?? 0) < b.sent.plus(days[b.market] ?? 0)
        }
        if !sorted.isEmpty {
            FieldTitle("Waiting · \(sorted.count)").padding(.vertical,5)
            ForEach(sorted) { l in row(l) }
        }
        let done = book.letters.filter { $0.status != .waiting }.sorted { ($0.closed ?? $0.sent) > ($1.closed ?? $1.sent) }
        if !done.isEmpty {
            FieldTitle("Returned · \(done.count)").padding(.top,15).padding(.bottom,5)
            ForEach(done) { l in row(l) }
        }
        Text("Acceptance rate counts only accepted and rejected submissions.").font(.system(size:12)).padding(.top,12)
    }
    @ViewBuilder func row(_ l: Letter) -> some View {
        if let p = book.piece(l.piece), let m = book.market(l.market) {
            let late = l.late(data.today,m.days)
            let age = l.age(data.today)
            let open = l.status == .waiting
            let color = late>0 ? Color.vermilion : l.status.color
            let duration = age == 1 ? "1 day" : "\(age) days"
            let note = late>0 ? "Query · \(late) \(late == 1 ? "day" : "days") late" : open ? "Day \(age) of \(m.days)" : l.status.rawValue
            Rule()
            HStack(spacing:15) {
                VStack(spacing:4) {
                    Envelope(stamp:book.design(l.stamp),status:l.status,overdue:late>0)
                        .frame(width:50 + 26*p.lengthScale,height:51)
                        .rotationEffect(.degrees(-5)).shadow(color:.ink.opacity(0.2),radius:1,y:2)
                    Text(p.detail).font(.system(size:11,weight:.medium)).lineLimit(2).multilineTextAlignment(.center)
                }.frame(width:83)
                VStack(alignment:.leading,spacing:5) {
                    HStack(alignment:.top) {
                        VStack(alignment:.leading,spacing:2) {
                            Text(p.name).font(serif(17))
                            Text(m.name).font(.system(size:13))
                        }
                        Spacer()
                        Text(note).font(.system(size:12,weight:.bold)).foregroundStyle(color)
                            .padding(.vertical,4).padding(.horizontal,6).background(color.opacity(0.1),in:RoundedRectangle(cornerRadius:5))
                        Button("Edit") { edit(Draft(kind:.log,id:l.id,letter:l)) }.buttonStyle(PaperButton(compact:true))
                    }
                    GeometryReader { proxy in
                        let fraction = open ? min(1,Double(age)/Double(m.days)) : 1
                        Capsule().fill(color.opacity(0.16))
                        Capsule().fill(color).frame(width:proxy.size.width*fraction)
                        Circle().fill(color).frame(width:8,height:8).offset(x:(proxy.size.width-8)*fraction,y:-2)
                    }.frame(height:4).padding(.vertical,3)
                    HStack {
                        Text("Sent \(l.sent.label())")
                        Spacer()
                        Text(open ? "Due \(l.sent.plus(m.days).label())" : (l.closed.map { "\($0.label()) · \(duration)" } ?? "Date unknown"))
                    }.font(type(11)).foregroundStyle(Color.ink.opacity(0.8))
                }
            }.padding(.vertical,11)
        }
    }
    @ViewBuilder var library: some View {
        switch tab {
        case .pieces:
            ForEach(book.pieces) { p in
                item(p.name,p.detail,Draft(kind:.pieces,id:p.id,name:p.name,amount:String(p.count),flag:p.lines))
            }
        case .markets:
            ForEach(book.markets) { m in
                item(m.name,"\(m.days) \(m.days == 1 ? "day" : "days") · \(m.allows ? "Simultaneous submissions welcome" : "Exclusive submissions only")",Draft(kind:.markets,id:m.id,name:m.name,amount:String(m.days),flag:m.allows))
            }
        case .stamps:
            ForEach(book.designs) { s in
                item(s.name,"Custom postage",Draft(kind:.stamps,id:s.id,name:s.name,strokes:s.strokes))
            }
        case .log: EmptyView()
        }
    }
    func item(_ name: String,_ detail: String,_ draft: Draft) -> some View {
        VStack {
            Rule()
            HStack(spacing:14) {
                if draft.kind == .stamps {
                    Postage(stamp:book.design(draft.id)).frame(width:65,height:65)
                } else {
                    let n = book.linked(draft).filter { $0.status == .waiting }.count
                    Text("\(n) out").font(type(12)).foregroundStyle(Color.sea).padding(8).overlay(RoundedRectangle(cornerRadius:5).stroke(Color.sea,lineWidth:1.5)).rotationEffect(.degrees(-4))
                }
                VStack(alignment:.leading,spacing:4) {
                    Text(name).font(serif(17))
                    Text(detail).font(.system(size:13))
                }
                Spacer()
                Button("Edit") { edit(draft) }.buttonStyle(PaperButton(compact:true))
            }.padding(.vertical,10)
        }
    }
}
