import SwiftUI
import DockMagicKit
func people(_ a:Int,_ b:Int)->String {
    "\(a) " + (a == 1 ? "adult" : "adults") + ", " + String(b) + (b == 1 ? " child" : " children")
}
struct Board:View {
    let c:PopupContext
    @ObservedObject var book = Book.shared
    @State private var swing = Swing()
    @State var filtering = false
    @State var picking = false
    var p:Party {
        if !c.isPreview { return book.party }
        if c.previewState == .failed || c.previewState == .loading || c.previewState == .empty { return Party() }
        var sample = Party.sample
        if c.previewExample == "Edit" { sample.draft = sample.houses.first }
        if c.previewExample == "Late" { sample.due = cal.dateComponents([.year,.month,.day],from:Date().addingTimeInterval(-172800)) }
        return sample
    }
    var link:Binding<Party> { Binding(get:{p},set:{ if $0.houses != book.party.houses { filtering = false }; book.party = $0 }) }
    func column(_ i:Int)->some View {
        let current = p
        let rows = current.houses.filter{ $0.reply.column == i && (!filtering || $0.reply == .waiting) }
        return VStack(spacing:0) {
            Text("\(["Yes","No","Waiting"][i])  ·  \(rows.count)").font(.headline).foregroundStyle(paper)
                .frame(maxWidth:.infinity).padding(.vertical,5).background([pine,redInk,Reply.waiting.color][i]).zIndex(3)
            ScrollView {
                LazyVStack(spacing:14) {
                    if rows.isEmpty { Text("No cards").bold().padding() }
                    ForEach(rows) { h in
                        Button { book.message = ""; book.party.draft = h } label:{
                            Slip(color:h.reply.color,pin:13) {
                                VStack(alignment:.leading,spacing:5) {
                                    Text(h.name).font(.system(size:17,weight:.bold,design:.serif)).lineLimit(2)
                                    Text("Invited · \(people(countValue(h.invited) ?? 0,countValue(h.kids) ?? 0))")
                                    if h.reply.attending { Text("Coming · \(people(h.a,h.b))").bold() }
                                    HStack {
                                        if !h.needs.isEmpty && h.reply.attending { Text(h.dietString).lineLimit(2) }
                                        Spacer(minLength:0)
                                        Stamp(r:h.reply)
                                    }
                                }.font(.system(size:12)).frame(maxWidth:.infinity,alignment:.leading).padding(10)
                            }
                        }.buttonStyle(.plain).swingCard(swing,active:swing.move?.id == h.id,pitch:(c.size.width-42)/3)
                    }
                }.padding(.horizontal,5).padding(.vertical,14)
            }.scrollClipDisabled(swing.move?.to == i).id(rows.first?.id)
        }.background(ink.opacity(0.09)).zIndex(swing.move?.to == i ? 1 : 0)
    }
    func copyReminder() {
        let by = p.date.map { days(Date(),$0) >= 0 ? " by " + dateText($0) : "" } ?? ""
        Task {
            do {
                try await DM.copy("Hello! We’d love to see you at our garden party. Could you let us know\(by) whether you can come, how many adults and children to expect and any dietary needs? Thank you!")
                book.message = "Reminder copied"
            } catch { book.message = "Couldn’t copy. Try again." }
        }
    }
    func export() {
        let data = Data(p.csv.utf8)
        Task {
            do {
                _ = try await DM.saveFile(name:"Garden Party.csv",data:data)
                book.message = "CSV requested · Yes and Maybe"
            } catch { book.message = "CSV not saved. Check file access." }
        }
    }
    var body:some View {
        let totals = p.diets
        let state = face(c.isPreview,c.previewState,book)
        VStack(spacing:11) {
            HStack {
                Text("Reply Count").font(.system(size:27,weight:.bold,design:.serif))
                Spacer()
                if state == nil || state == "Add", let date = p.date {
                    let n = days(Date(),date)
                    Text(deadline(n)).bold().underline(n <= 1)
                }
                if (state == nil || state == "Add") && p.draft == nil && !picking {
                    Button(p.date.map{dateText($0)} ?? "Set deadline"){ picking = true }
                    Button("+ Household"){ filtering = false; book.message = ""; book.party.draft = House() }.buttonStyle(TagStyle(active:true))
                }
            }
            if picking || c.previewExample == "Deadline" {
                PickerPage(party:link,open:$picking,month:p.date ?? Date())
            } else if p.draft != nil {
                Editor(party:link)
            } else if let state {
                Slip(color:pine,pin:18) {
                    VStack(spacing:18) {
                        HStack(spacing:15){ Stamp(r:.yes); Stamp(r:.no); Stamp(r:.maybe) }
                        Text("Garden party").font(.system(size:32,weight:.bold,design:.serif))
                        Text(state == "Retry" ? "Couldn’t read your cards. Saved data is untouched." : state == "Wait" ? "Opening your reply cards…" : "Pin a household now and add their reply when it arrives.")
                        if state == "Retry" { Button("Retry"){Task{await book.load()}} }
                        if state == "Add" { Button("Add first household"){book.party.draft = House()}.buttonStyle(TagStyle(active:true)) }
                    }.frame(maxWidth:.infinity,maxHeight:.infinity)
                }.rotationEffect(.degrees(-1)).padding(32)
            } else {
                HStack {
                    Button(filtering ? "Show all" : "Unanswered (\(p.waiting))"){ filtering.toggle() }.buttonStyle(TagStyle(active:filtering))
                    Button("Copy reminder",action:copyReminder)
                    Spacer()
                    Button("Save CSV · Yes + Maybe",action:export)
                }
                HStack(alignment:.top,spacing:10) {
                    if !filtering { column(0); column(1) }
                    column(2)
                }.mask(Rectangle().padding(.horizontal,-15))
                VStack(alignment:.leading,spacing:6) {
                    HStack {
                        Text("\(p.guests) confirmed · \(people(p.adults,p.children))")
                        Spacer()
                        Text("\(p.expected) expected")
                    }.font(.headline)
                    ScrollView {
                        Text("Confirmed dietary needs · " + (totals.isEmpty ? "None recorded" : totals.keys.sorted().map{"\($0) × \(totals[$0] ?? 0)"}.joined(separator:"   •   "))).frame(maxWidth:.infinity,alignment:.leading)
                    }.frame(height:34)
                }.padding(10).background(paper)
                if !book.message.isEmpty { Text(book.message).bold() }
            }
            if book.unsaved { Button("Changes unsaved · Retry saving"){ book.save() } }
        }.padding(16).frame(maxWidth:.infinity,maxHeight:.infinity).background(Cork())
        .buttonStyle(TagStyle()).foregroundStyle(ink).environment(\.colorScheme,.light)
        .modifier(ReplyChanges(houses:c.isPreview ? [] : book.party.houses,swing:$swing))
        .onReceive(NotificationCenter.default.publisher(for:.NSCalendarDayChanged)) { _ in book.objectWillChange.send() }
        .task { if !c.isPreview { await book.load() } }
    }
}
