import SwiftUI

enum Choice: String {
    case piece = "Piece", market = "Market", stamp = "Stamp", sent = "Date sent", closed = "Outcome date"
}
struct Editor: View {
    let book: Book
    let today: Day
    @Binding var draft: Draft
    var cancel: () -> Void
    var finish: (Draft,Bool) -> Void
    @State var choice: Choice?
    @State var deleting = false
    @State var overriding = false
    @State var error: String?
    var warnings: [String] { draft.letter.map { book.warnings($0) } ?? [] }
    var body: some View {
        VStack(alignment:.leading,spacing:12) {
            HStack {
                Text(choice?.rawValue ?? ((draft.id == nil ? "New " : "Edit ") + draft.kind.noun)).font(serif(24))
                Spacer()
                Button(choice == nil ? "Cancel" : "Back") {
                    if choice == nil { cancel() } else { choice = nil }
                }.buttonStyle(PaperButton(compact:true))
            }
            Rule()
            if let choice, let l = draft.letter {
                picker(choice,l)
            } else {
                ScrollView {
                    VStack(alignment:.leading,spacing:15) {
                        if let l = draft.letter { letterFields(l) }
                        else { fields }
                    }.padding(3).frame(maxWidth:.infinity,alignment:.leading)
                }
                if let error { Text(error).font(.system(size:13,weight:.semibold)).foregroundStyle(Color.vermilion) }
                Rule()
                if deleting {
                    HStack {
                        let count = book.linked(draft).count
                        let extra = count == 0 || draft.kind == .log ? "" : draft.kind == .stamps ? " \(count) linked envelopes will use standard postage." : " This also deletes \(count) linked \(count == 1 ? "submission" : "submissions")."
                        Text("Delete this \(draft.kind.noun)?\(extra)").font(.system(size:13,weight:.semibold))
                        Spacer()
                        Button("Keep") { deleting = false }.buttonStyle(PaperButton())
                        Button("Delete") { finish(draft,true) }.buttonStyle(PaperButton(tint:.vermilion,filled:true))
                    }
                } else {
                    HStack {
                        if draft.id != nil { Button("Delete…") { deleting = true }.buttonStyle(PaperButton(tint:.vermilion)) }
                        Spacer()
                        Button(overriding ? "Save anyway" : draft.kind == .log && draft.id == nil ? "Log submission" : "Save \(draft.kind.noun)") {
                            if let issue = book.problem(draft,today:today) { error = issue }
                            else if !warnings.isEmpty && !overriding && draft.letter?.status == .waiting {
                                overriding = true
                                error = "Check the submission warnings before saving."
                            } else { finish(draft,false) }
                        }.buttonStyle(PaperButton(tint:overriding ? .vermilion : .sea,filled:true))
                    }
                }
            }
        }
        .padding(.horizontal,23).padding(.vertical,17)
        .onChange(of:draft.letter?.piece) { _,_ in reset() }
        .onChange(of:draft.letter?.market) { _,_ in reset() }
        .onChange(of:draft.letter?.status) { _,_ in reset() }
        .onChange(of:draft.amount) { _,_ in reset() }
        .onChange(of:draft.name) { _,_ in reset() }
    }
    func reset() { overriding = false; error = nil; deleting = false }
    @ViewBuilder var fields: some View {
        if draft.kind == .stamps {
            Entry(title:"Stamp name",hint:"Name your drawing",text:$draft.name)
            Sketch(strokes:$draft.strokes)
        } else {
            let piece = draft.kind == .pieces
            Entry(title:piece ? "Piece title" : "Market name",hint:piece ? "Poem or story title" : "Magazine or journal",text:$draft.name)
            Entry(title:piece ? "Count" : "Typical reply time in days",hint:"Enter a whole number",text:$draft.amount)
            FieldTitle(piece ? "Count in" : "Simultaneous submissions")
            HStack {
                Button(piece ? "Words" : "Exclusive only") { draft.flag = false }.buttonStyle(PaperButton(filled:!draft.flag))
                Button(piece ? "Lines" : "Allowed") { draft.flag = true }.buttonStyle(PaperButton(filled:draft.flag))
                Spacer()
                Envelope().frame(width:86,height:58).rotationEffect(.degrees(-6))
            }
            if !piece {
                Text("A submission becomes overdue the day after this reply window ends. Changes also update waiting submissions.").font(.system(size:13))
            }
        }
    }
    func field(_ option: Choice,_ value: String) -> some View {
        VStack(alignment:.leading,spacing:5) {
            FieldTitle(option.rawValue)
            Button {
                choice = option
            } label: {
                HStack {
                    Text(value).multilineTextAlignment(.leading)
                    Spacer()
                    Text("▾")
                }
            }.buttonStyle(PaperButton())
        }.frame(maxWidth:.infinity,alignment:.leading)
    }
    @ViewBuilder func letterFields(_ l: Letter) -> some View {
        HStack(alignment:.top,spacing:14) {
            field(.piece,book.piece(l.piece)?.name ?? "Choose piece")
            field(.market,book.market(l.market)?.name ?? "Choose market")
        }
        if !warnings.isEmpty {
            VStack(alignment:.leading,spacing:4) {
                ForEach(warnings.indices,id:\.self) { i in
                    Text(warnings[i]).font(.system(size:13,weight:.semibold))
                }
            }.foregroundStyle(Color.vermilion).frame(maxWidth:.infinity,alignment:.leading)
                .padding(9).background(Color.vermilion.opacity(0.08),in:RoundedRectangle(cornerRadius:6))
        }
        VStack(alignment:.leading,spacing:6) {
            FieldTitle("Status")
            HStack {
                ForEach(Status.allCases,id:\.self) { s in
                    Button(s.rawValue) {
                        var copy = l
                        copy.status = s
                        copy.closed = s == .waiting ? nil : l.closed ?? today
                        draft.letter = copy
                    }.buttonStyle(PaperButton(tint:s.color,filled:l.status==s))
                }
            }
        }
        HStack(alignment:.top,spacing:14) {
            field(.sent,l.sent.label())
            if l.status != .waiting { field(.closed,(l.closed ?? today).label()) }
            else if let m = book.market(l.market) {
                VStack(alignment:.leading,spacing:8) {
                    FieldTitle("Expected reply")
                    Text(l.sent.plus(m.days).label()).font(type(13))
                }.frame(maxWidth:.infinity,alignment:.leading)
            }
        }
        HStack(spacing:18) {
            field(.stamp,book.design(l.stamp)?.name ?? "Standard postage")
            Envelope(stamp:book.design(l.stamp),status:l.status).frame(width:92,height:62).rotationEffect(.degrees(-4))
        }
    }
    func option(_ name: String,_ detail: String,stamp: Stamp? = nil,action:@escaping ()->Void) -> some View {
        Button {
            action()
            choice = nil
        } label: {
            HStack {
                if choice == .stamp { Postage(stamp:stamp).frame(width:43,height:43) }
                VStack(alignment:.leading,spacing:2) {
                    Text(name).font(serif(16))
                    if !detail.isEmpty { Text(detail).font(.system(size:12)) }
                }.multilineTextAlignment(.leading)
                Spacer()
                Text("Choose").font(type(12))
            }.padding(.vertical,7)
        }.buttonStyle(PaperButton())
    }
    @ViewBuilder func picker(_ what: Choice,_ l: Letter) -> some View {
        if what == .sent || what == .closed {
            DayPicker(selected:what == .sent ? l.sent : l.closed ?? today,today:today) { day in
                var copy = l
                if what == .sent { copy.sent = day }
                else { copy.closed = day }
                draft.letter = copy
                choice = nil
                reset()
            }
            Spacer()
        } else {
            ScrollView {
                LazyVStack(spacing:10) {
                    switch what {
                    case .piece:
                        ForEach(book.pieces) { p in option(p.name,p.detail) { draft.letter?.piece = p.id } }
                    case .market:
                        ForEach(book.markets) { m in option(m.name,"\(m.days) \(m.days == 1 ? "day" : "days") · " + (m.allows ? "Simultaneous allowed" : "Exclusive")) { draft.letter?.market = m.id } }
                    case .stamp:
                        option("Standard postage","") { draft.letter?.stamp = nil }
                        ForEach(book.designs) { s in option(s.name,"",stamp:s) { draft.letter?.stamp = s.id } }
                    default: EmptyView()
                    }
                }.padding(3)
            }
        }
    }
}
struct DayPicker: View {
    let selected,today: Day
    let pick: (Day)->Void
    @State var month: Day
    init(selected: Day,today: Day,pick:@escaping (Day)->Void) {
        self.selected = selected
        self.today = today
        self.pick = pick
        _month = State(initialValue:selected.first)
    }
    var body: some View {
        VStack(spacing:10) {
            HStack {
                shift(-12,"− Year")
                shift(-1,"‹")
                Spacer()
                Text(month.label("MMMM yyyy")).font(serif(19))
                Spacer()
                shift(1,"›")
                shift(12,"+ Year")
            }
            let first = month.plus(1-Day.calendar.component(.weekday,from:month.date))
            LazyVGrid(columns:Array(repeating:GridItem(.flexible()),count:7),spacing:5) {
                ForEach(["Sun","Mon","Tue","Wed","Thu","Fri","Sat"],id:\.self) { Text($0).font(type(12)) }
                ForEach(0..<42,id:\.self) { i in
                    let day = first.plus(i)
                    Button(day.label("d")) { pick(day) }
                        .buttonStyle(PaperButton(tint:day == today ? .vermilion : .blueMail,filled:day == selected))
                        .disabled(day > today || !Book.valid(day))
                        .opacity(day > today ? 0.25 : day.first == month ? 1 : 0.45)
                }
            }
            Button("Today · \(today.label())") { pick(today) }.buttonStyle(PaperButton(tint:.sea))
        }
    }
    func shift(_ n:Int,_ label:String) -> some View {
        let next = month.month(n)
        let blocked = next > today || !Book.valid(next)
        return Button(label) { month = next }.buttonStyle(PaperButton()).disabled(blocked).opacity(blocked ? 0.35 : 1)
    }
}
struct Sketch: View {
    @Binding var strokes: [Stroke]
    @State var color = 0
    @State var trail: [Dot] = []
    var body: some View {
        HStack(spacing:30) {
            let visible = strokes + (trail.isEmpty ? [] : [Stroke(color:color,points:trail)])
            Postage(stamp:Stamp(name:"",strokes:visible)).frame(width:246,height:246)
                .contentShape(Rectangle())
                .gesture(DragGesture(minimumDistance:0).onChanged { v in
                    let x = min(0.98,max(0.02,(v.location.x-22.14)/201.72))
                    let y = min(0.98,max(0.02,(v.location.y-22.14)/201.72))
                    if let prev = trail.last, hypot(prev.x-x,prev.y-y)<0.005 { return }
                    trail.append(Dot(x:x,y:y))
                }.onEnded { _ in
                    if !trail.isEmpty { strokes.append(Stroke(color:color,points:trail)) }
                    trail = []
                })
            VStack(alignment:.leading,spacing:14) {
                FieldTitle("Stamp inks")
                HStack(spacing:7) {
                    ForEach(inks.indices,id:\.self) { i in
                        Button { color = i } label: {
                            Circle().fill(inks[i]).frame(width:24,height:24).padding(3)
                                .overlay(Circle().stroke(Color.ink.opacity(color == i ? 1 : 0),lineWidth:2))
                        }.buttonStyle(.plain).accessibilityLabel(["Black","Red","Teal","Blue","Gold"][i])
                    }
                }
                Text("Drag inside the stamp to draw. Click to leave a dot.").font(.system(size:14)).fixedSize(horizontal:false,vertical:true)
                Button("Undo stroke") { if !strokes.isEmpty { strokes.removeLast() } }
                    .buttonStyle(PaperButton()).disabled(strokes.isEmpty).opacity(strokes.isEmpty ? 0.45 : 1)
            }
        }.padding(8).background(Color.kraft.opacity(0.32),in:RoundedRectangle(cornerRadius:10))
    }
}
