import DockMagicKit
import SwiftUI

struct BookButton:ButtonStyle {
    var fill:Color = .ink
    var text:Color = .vellum
    func makeBody(configuration:Configuration) -> some View {
        configuration.label.font(.system(size:13,weight:.semibold))
            .padding(.horizontal,12).frame(height:31)
            .foregroundStyle(text)
            .background {
                RoundedRectangle(cornerRadius:6)
                    .fill(fill.gradient)
                    .overlay(RoundedRectangle(cornerRadius:6).strokeBorder(text.opacity(0.22),lineWidth:1))
                    .shadow(color:.black.opacity(0.18),radius:1,y:1)
            }
            .brightness(configuration.isPressed ? -0.1:0)
    }
}
struct DraftPopup:View {
    let c:PopupContext
    @ObservedObject var model:Ledger
    @State private var deleting = false
    @State private var torn:Invoice?
    @Environment(\.accessibilityReduceMotion) var reduce
    init(c:PopupContext) {
        self.c = c
        model = c.isPreview ? Ledger(preview:true,state:c.previewState,example:c.previewExample) : Ledger.shared
    }
    var book:Book { model.book }
    var body:some View {
        ZStack {
            HideCover()
            VStack(spacing:9) {
                header
                if let draft = book.draft {
                    Editor(model:model,draft:draft,calendar:c.previewExample == "Calendar")
                } else if let row = book.current {
                    Draft(row:row,model:model,preview:c.isPreview)
                    register(row)
                } else {
                    blank
                }
                footer
            }.padding(.horizontal,15).padding(.vertical,14)
            if let torn {
                VStack(spacing:0) {
                    TornDraft(row:torn,model:model) { self.torn = nil }
                    Spacer(minLength:0)
                }.padding(.top,59).padding(.horizontal,15)
            }
            if deleting, let row = book.current {
                Color.binding.opacity(0.68)
                VStack(spacing:15) {
                    Text("Delete draft № \(row.reference)?").font(.roman(19))
                    Text("This removes the invoice and its rate history.")
                    HStack {
                        Button("Keep invoice") { deleting = false }.buttonStyle(BookButton())
                        Button("Delete invoice") { deleting = false; if !reduce { torn = row }; model.delete(row.id) }.buttonStyle(BookButton(fill:.rust))
                    }
                }.padding(30).background(SecurityPaper()).clipShape(RoundedRectangle(cornerRadius:8))
            }
        }.font(.system(size:13)).foregroundStyle(Color.ink)
        .environment(\.locale,Locale(identifier:"en_US"))
        .environment(\.colorScheme,.light)
        .frame(width:c.size.width,height:c.size.height)
        .task { await model.load() }
        .onDisappear { model.stamped = nil; model.event = 0 }
    }
    var header:some View {
        HStack(spacing:10) {
            Stud().frame(width:10,height:10)
            Text("Rate Lock").font(.roman(25)).foregroundStyle(Color.gilt)
            Spacer()
            if book.draft != nil {
                Text("DRAFT BOOK").font(.serial(12)).tracking(2).foregroundStyle(Color.gilt)
            } else if !book.rows.isEmpty {
                Button { Task { await model.refresh() } } label:{
                    Label(model.busy ? "Checking":"Refresh",systemImage:"arrow.clockwise")
                }.buttonStyle(BookButton(fill:.binding)).disabled(model.busy)
                Button { var d = Entry(); d.home = book.home; if d.home == d.foreign { d.foreign = "EUR" }; model.edit(d) } label:{
                    Label("New invoice",systemImage:"plus")
                }.buttonStyle(BookButton(fill:.gilt,text:.ink))
            }
            Stud().frame(width:10,height:10)
        }.padding(.horizontal,6).frame(height:36)
    }
    var footer:some View {
        HStack {
            if !model.saveError.isEmpty {
                Text(model.saveError)
                Button("Retry"){model.save()}.buttonStyle(.plain).underline()
            } else if !model.failure.isEmpty && !book.rows.isEmpty {
                Text(model.failure)
                Spacer()
                Text("ECB reference rates only")
            } else {
                Text("ECB reference rates only · Your bank’s rate may differ.")
                Spacer()
                if let d = book.oldest { Text("Rates from " + Day.label(d,"d MMM")) }
            }
        }.font(.system(size:11.5,weight:.medium)).foregroundStyle(Color.vellum)
            .padding(.horizontal,6).frame(height:18)
    }
    var blank:some View {
        VStack(spacing:15) {
            Text("B A N K   D R A F T").font(.roman(15)).foregroundStyle(Color.pine)
            ZStack {
                Rosette()
                Circle().fill(Color.vellum).padding(21)
                Circle().stroke(Color.pine,lineWidth:1.6).padding(24)
                Image(systemName:"arrow.left.arrow.right").font(.system(size:32,weight:.medium)).foregroundStyle(Color.pine)
            }.frame(width:116,height:116)
            Text(model.reading ? "Opening the book" : model.readError ? "Couldn’t read the book":"Your first invoice")
                .font(.roman(25))
            Text(model.reading ? "Looking for saved invoices and rates." : model.readError ? "Your saved book is untouched.\nTry opening it again.":"Compare the value on the issue date with today’s\nreference value, then record what you received.")
                .multilineTextAlignment(.center).lineSpacing(3).font(.system(size:14)).foregroundStyle(Color.faded)
            if !model.reading {
                Button(model.readError ? "Try again":"Add an invoice") {
                    if model.readError { Task { await model.load() } } else { model.edit(Entry()) }
                }.buttonStyle(BookButton(fill:.pine))
            }
            HStack(alignment:.bottom) {
                Text("ISSUE DATE     ______________").font(.serial(12))
                Spacer()
                Signature().stroke(Color.ink,lineWidth:1.9).frame(width:117,height:36)
            }.padding(.top,12)
            Rectangle().fill(Color.pine).frame(height:1)
        }.padding(34).frame(maxWidth:.infinity,maxHeight:.infinity)
            .background(SecurityPaper()).clipShape(RoundedRectangle(cornerRadius:7))
    }
    func register(_ current:Invoice) -> some View {
        let rows = book.rows.filter{$0.open == current.open}
        return VStack(spacing:0) {
            HStack(spacing:8) {
                ForEach([true,false],id:\.self) { open in
                    let count = book.rows.filter{$0.open == open}.count
                    Button((open ? "Open  ":"Paid  ") + "\(count)") {
                        if let first = book.rows.first(where:{$0.open == open}) { model.choose(first) }
                    }.buttonStyle(BookButton(fill:current.open == open ? .ink:.vellum,text:current.open == open ? .vellum:.ink)).disabled(count == 0)
                }
                Spacer()
                if let net = book.net {
                    VStack(alignment:.trailing,spacing:1) {
                        Text(book.homes.count > 1 ? "Open net · \(book.home) only · \(book.homes.count) currencies":"Open net").font(.system(size:11))
                        Text(Money.show(net,book.home,signed:true)).font(.system(size:16,weight:.bold)).monospacedDigit().foregroundStyle(Color.balance(net))
                    }.lineLimit(1).minimumScaleFactor(0.65)
                } else { Text(book.active.isEmpty ? "All paid":"Net pending").font(.roman(14)) }
            }.padding(.horizontal,14).frame(height:46)
            Rectangle().fill(Color.ink.opacity(0.3)).frame(height:1)
            ScrollViewReader { reader in
                ScrollView {
                    LazyVStack(spacing:0) {
                        ForEach(rows) { r in
                            Button { model.choose(r) } label:{
                                HStack(spacing:7) {
                                    Text("№ "+r.reference).font(.serial(12))
                                    Text(Day.label(r.issued)).foregroundStyle(Color.faded)
                                    Spacer(minLength:2)
                                    Text(Money.show(r.amount,r.foreign)).fontWeight(.medium)
                                    Image(systemName:"arrow.right").font(.system(size:11))
                                    Text(r.difference.map{Money.show($0,r.home,signed:true)} ?? "Pending · \(r.home)")
                                        .fontWeight(.bold).foregroundStyle(Color.balance(r.difference ?? 0)).frame(width:145,alignment:.trailing)
                                }.lineLimit(1).minimumScaleFactor(0.68).monospacedDigit()
                                    .padding(.horizontal,15).frame(height:31)
                                    .background(current.id == r.id ? Color.pine.opacity(0.14):.clear)
                                    .overlay(alignment:.leading) { if current.id == r.id { Rectangle().fill(Color.pine).frame(width:5) } }
                                    .overlay(alignment:.bottom) { Rectangle().fill(Color.faded.opacity(0.23)).frame(height:0.7) }
                                    .contentShape(Rectangle())
                            }.buttonStyle(.plain).id(r.id)
                        }
                    }
                }.onAppear {reader.scrollTo(current.id)}
                .onChange(of:current.id){_,id in reader.scrollTo(id)}
            }
            HStack {
                Button("Delete") { deleting = true }.buttonStyle(BookButton(fill:.vellum,text:.rust))
                Button("Edit") { model.edit(Entry(current)) }.buttonStyle(BookButton(fill:.vellum,text:.ink))
                Spacer()
                if current.open {
                    Button("Record payment") { var d = Entry(current); d.paid = model.today; model.edit(d) }
                        .buttonStyle(BookButton(fill:.pine))
                } else {
                    Button("Reopen invoice") { var d = Entry(current); d.paid = nil; d.bank = ""; model.edit(d) }
                        .buttonStyle(BookButton())
                }
            }.padding(.horizontal,14).frame(height:47)
        }.background(Color.vellum).clipShape(RoundedRectangle(cornerRadius:7))
    }
}

struct Draft:View {
    let row:Invoice
    @ObservedObject var model:Ledger
    var preview:Bool
    @State private var slide:CGFloat = 1
    @State private var trace:CGFloat = 1
    @Environment(\.accessibilityReduceMotion) var reduce
    var body:some View {
        ZStack {
            SecurityPaper().clipShape(RoundedRectangle(cornerRadius:7))
            HStack(spacing:0) {
                details
                Perforation(vertical:true).stroke(Color.faded,style:StrokeStyle(lineWidth:1.3,dash:[4,3])).frame(width:1)
                stub
            }
        }.frame(height:268).offset(y:(1-slide)*90)
            .mask(Rectangle().padding(.top,-38))
            .background(Color.vellum.opacity(0.6),in:RoundedRectangle(cornerRadius:7))
            .task(id:model.event) { if model.event > 0 { await play() } }
            .onChange(of:row.rates) { old,new in
                if !new.isEmpty && (old.isEmpty || slide == 1) { draw() }
            }
    }
    var details:some View {
        VStack(alignment:.leading,spacing:8) {
            HStack {
                Text("BANK DRAFT").font(.roman(14)).tracking(2)
                Spacer()
                Text("№ \(row.reference)").font(.serial(14)).foregroundStyle(Color.rust)
            }
            HStack(alignment:.lastTextBaseline) {
                Text(Money.show(row.amount,row.foreign)).font(.roman(25)).lineLimit(1).minimumScaleFactor(0.51)
                Spacer()
                Text(Day.label(row.issued)).font(.serial(12)).fixedSize()
            }
            Rectangle().fill(Color.pine.opacity(0.6)).frame(height:1)
            HStack(spacing:9) {
                column("At issue",row.original,row.first?.caption ?? "No rate yet",issue:true)
                column(row.open ? "Latest value":row.received != nil ? "Bank received":"Paid value",row.value,row.valueRateCaption)
            }
            HStack {
                let period = row.rates.count > 1 ? "Since issue" : "At issue"
                Text("ECB  \(row.foreign) → \(row.home)   ·   \(period)")
                    .font(.system(size:11,weight:.medium))
                Spacer()
                if let paid = row.paid { Text("Paid " + Day.label(paid)).font(.serial(11)) }
            }
            if !row.rates.isEmpty {
                Plot(values:row.rates.map(\.number),color:.pine,progress:trace)
                    .background(LinearGradient(colors:[Color.pine.opacity(0.09),.clear],startPoint:.bottom,endPoint:.top))
                    .frame(height:41)
            } else {
                Text(model.busy ? "Fetching reference rates…":"Waiting for reference rates").frame(height:41)
            }
            Text(notes).font(.system(size:11.5,weight:.medium)).foregroundStyle(Color.faded)
                .lineLimit(2).minimumScaleFactor(0.85).frame(height:30,alignment:.topLeading)
        }.padding(.horizontal,22).frame(width:377)
    }
    var stub:some View {
        VStack(spacing:9) {
            Seal(paid:!row.open,animate:!preview && model.stamped == row.id).id(model.event)
            Text(row.open ? "Open change":"Final change").font(.system(size:12,weight:.semibold))
            if let n = row.difference {
                VStack(spacing:2) {
                    Text(Money.sign(n)+Money.digits(abs(n),grouped:abs(n)<1000000000000)).font(.system(size:22,weight:.bold,design:.rounded)).monospacedDigit()
                        .lineLimit(1).minimumScaleFactor(0.42).frame(width:115)
                    Text(row.home).font(.serial(13))
                }.foregroundStyle(Color.balance(n))
            } else { Text("Pending").font(.roman(16)) }
            Signature().stroke(Color.ink,style:StrokeStyle(lineWidth:1.7,lineCap:.round)).frame(width:88,height:31)
            Rectangle().fill(Color.faded).frame(height:1)
        }.padding(.leading,10).padding(.trailing,17).frame(maxWidth:.infinity)
    }
    var notes:String {
        var notes:[String] = []
        if let a = row.first, a.day != row.issued { notes.append("Issue · "+Day.note(row.issued,a.day)) }
        if let b = row.last, let checked = row.checked {
            if checked < row.end { notes.append("Saved rate · " + Day.label(b.day) + " · " + Day.age(b.day)) }
            else {
                let reference = row.received == nil ? "" : " · " + b.caption
                notes.append((row.open ? "Latest":"Payment") + " · " + Day.note(row.end,b.day) + reference)
            }
        } else { notes.append("Refresh to get missing rates.") }
        return notes.joined(separator:"\n")
    }
    func column(_ title:String,_ amount:Decimal?,_ caption:String,issue:Bool = false) -> some View {
        HStack(spacing:4) {
            if issue {
                let arrival = model.arrival
                IssuePadlock(locked:row.first != nil,
                             arrival:!preview && arrival?.ids.contains(row.id) == true ? arrival?.time : nil,
                             height:36).id(row.id)
            }
            VStack(alignment:.leading,spacing:3) {
                Text(title).font(.system(size:12,weight:.medium)).foregroundStyle(Color.faded)
                Text(amount.map{Money.show($0,row.home)} ?? "Pending").font(.system(size:16,weight:.bold)).monospacedDigit()
                Text(caption).font(.serial(11)).foregroundStyle(Color.faded)
            }
        }.lineLimit(1).minimumScaleFactor(0.56).frame(width:162,alignment:.leading)
    }
    func draw(_ delay:Double = 0) {
        guard !preview,!reduce else { return }
        trace = 0
        withAnimation(.easeInOut(duration:0.6).delay(delay)) { trace = 1 }
    }
    func play() async {
        guard !preview,!reduce, model.stamped != row.id else { return }
        slide = 0
        trace = 0
        try? await Task.sleep(for:.milliseconds(20))
        guard !Task.isCancelled else { return }
        withAnimation(.easeOut(duration:0.4)) { slide = 1 }
        draw(0.4)
    }
}
