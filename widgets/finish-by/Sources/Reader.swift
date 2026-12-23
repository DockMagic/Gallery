import SwiftUI
import DockMagicKit

struct Pace:View {
    let book:Reading
    let today:Int
    var body:some View {
        VStack(spacing:3) {
        HStack {
            Text(pages(book.total))
            Spacer()
            Text("● Today · page " + String(book.page)).foregroundStyle(mint)
        }
        Canvas { ctx,size in
            let end = max(book.last,today,book.due)
            func point(_ day:Int,_ page:Int)->CGPoint {
                CGPoint(x:size.width*Double(day-book.start+1)/Double(end-book.start+1),y:size.height*(1-Double(page)/Double(book.total)))
            }
            for f in [0.0,0.5,1.0] {
                let y = size.height*f
                ctx.fill(Path(CGRect(x:0,y:y,width:size.width,height:0.75)),with:.color(paper.opacity(0.22)))
            }
            let marker = point(max(today,book.start),0).x
            ctx.fill(Path(CGRect(x:marker-0.75,y:0,width:1.5,height:size.height)),with:.color(mint.opacity(0.55)))
            var plan = Path()
            plan.move(to:point(book.start-1,book.initial))
            for (offset,page) in book.planPages().enumerated() { plan.addLine(to:point(book.start+offset,page)) }
            ctx.stroke(plan,with:.color(gold),style:StrokeStyle(lineWidth:2,dash:[5,4]))
            var actual = Path()
            actual.move(to:point(book.start-1,book.initial))
            for d in book.log.keys.sorted() { actual.addLine(to:point(d,book.log[d] ?? 0)) }
            let last = point(max(today,book.last),book.page)
            actual.addLine(to:last)
            ctx.stroke(actual,with:.color(mint),lineWidth:2.5)
            ctx.fill(Path(ellipseIn:CGRect(x:last.x-4,y:last.y-4,width:8,height:8)),with:.color(mint))
        }.frame(height:92).padding(.vertical,4)
        HStack {
            Text("Start " + Day.label(book.start))
            Spacer()
            Text("Due " + Day.label(book.due))
        }
        }.font(.system(size:11,weight:.medium)).padding(8).background(.black.opacity(0.12),in:RoundedRectangle(cornerRadius:6))
    }
}
struct Reader:View {
    let c:PopupContext
    @ObservedObject var store = Library.shared
    @State private var restDate = Day.today
    var d:Int { store.today }
    var s:Shelf { c.isPreview ? sample(c.previewState,c.previewExample,d) : store.shelf }
    var current:[Reading] { s.books.filter { !$0.done } }
    var finished:[Reading] { s.books.filter { $0.done }.sorted { $0.last > $1.last } }
    func edit(_ change:(inout Shelf)->Void) {
        guard !c.isPreview else { return }
        var copy = store.shelf
        change(&copy)
        store.set(copy)
    }
    func field(_ path:WritableKeyPath<Draft,String>) -> Binding<String> {
        Binding(get:{ s.draft?[keyPath:path] ?? "" },set:{ value in
            edit { $0.draft?[keyPath:path] = String(value.prefix(200)) }
        })
    }
    func picker(_ label:String,_ day:Int,_ end:Int,_ set:@escaping(Int)->Void) -> some View {
        DatePicker(label,selection:Binding(get:{ Day.date(max(d,min(day,end))) },set:{ set(Day.number($0)) }),
                   in:Day.bounds(d,end),displayedComponents:.date)
    }
    func form(_ draft:Draft) -> some View {
        let due = max(d,min(draft.due,d+730))
        var normalized = draft
        normalized.due = due
        let ready = normalized.make(d)
        return VStack(alignment:.leading,spacing:14) {
            Text("New book").font(.title2.bold())
            TextField("Book title",text:field(\.title))
            HStack {
                VStack(alignment:.leading) { Text("Total pages"); TextField("1 to 9999",text:field(\.total)) }
                VStack(alignment:.leading) { Text("Current page"); TextField("0 if unread",text:field(\.page)) }
            }
            picker("Finish by",due,d+730) { day in
                edit { $0.draft?.due = day; $0.draft?.rest = draft.rest.filter { $0 <= day } }
            }
            Divider()
            HStack {
                picker("Rest date",restDate,due) { restDate = $0 }
                Button("Mark rest day") { edit { $0.draft?.rest.insert(max(d,min(restDate,due))) } }
            }
            ForEach(draft.rest.filter { d...due ~= $0 }.sorted(),id:\.self) { day in
                HStack {
                    Text(Day.label(day))
                    Spacer()
                    Button("Remove") { edit { $0.draft?.rest.remove(day) } }
                }
            }
            Text(ready.map { "\(days($0.count(d,due))) of reading · \(pages($0.total-$0.page)) left" } ?? "Use a short title, whole pages within the book and at least one reading day.").foregroundStyle(gold)
            HStack {
                Button("Cancel") { edit { $0.draft = nil } }
                Spacer()
                Button("Add book") {
                    if let ready { edit { $0.books.insert(ready,at:0); $0.entry = nil; $0.draft = nil } }
                }.buttonStyle(.borderedProminent).disabled(ready == nil)
            }
        }.padding(16).background(.white.opacity(0.06),in:RoundedRectangle(cornerRadius:14))
    }
    func detail(_ b:Reading) -> some View {
        let value = s.entry ?? String(b.page)
        let valid = (Draft.parse(value) ?? 10000) <= b.total && d >= b.last
        let gap = abs(b.page-b.planned(d-1))
        return VStack(alignment:.leading,spacing:9) {
            HStack(spacing:15) {
                Volume(fraction:Double(b.page)/Double(b.total)).frame(width:106,height:56)
                VStack(alignment:.leading,spacing:4) {
                    Text(b.title).font(.system(size:20,weight:.bold,design:.serif)).lineLimit(2)
                    Text("Page \(b.page) of \(b.total)  ·  Due \(Day.label(b.due))").font(.system(size:12))
                }
            }
            HStack {
                Text(b.goal(d,expanded:true)).font(.system(size:17,weight:.bold))
                Spacer()
                Text(gap==0 ? "On pace" : pages(gap)+" "+b.status(d).lowercased()).foregroundStyle(b.status(d)=="Behind" ? gold : mint)
            }
            HStack {
                Text("Current page")
                TextField("Page",text:Binding(get:{ value },set:{ v in edit { $0.entry = String(v.prefix(12)) } })).frame(width:75)
                Spacer()
                Button(Draft.parse(value)==b.total ? "Finish book":"Update page") {
                    edit { shelf in
                        if let i = shelf.books.firstIndex(where:{ $0.id==b.id }), shelf.books[i].record(value,d) { shelf.entry = nil }
                    }
                }.buttonStyle(.borderedProminent).disabled(!valid || Draft.parse(value)==b.page)
            }
            if !valid { Text(d<b.last ? "Check your system date." : "Enter 0 to \(b.total) in whole pages.").foregroundStyle(gold) }
            Pace(book:b,today:d)
            HStack {
                Text("━  Actual").foregroundStyle(mint)
                Text("┄  Plan").foregroundStyle(gold)
                Spacer()
                Text("Through yesterday · page \(b.planned(d-1))")
            }.font(.system(size:12))
            if d <= b.due {
                let date = max(d,min(restDate,b.due))
                let marked = b.rest?.contains(date) == true
                HStack {
                    picker("Schedule",date,b.due) { restDate = $0 }
                    Spacer()
                    Button(marked ? "Make reading day":"Mark rest day") {
                        edit { shelf in
                            guard let i = shelf.books.firstIndex(where:{ $0.id==b.id }) else { return }
                            var rest = b.rest ?? []
                            if marked { rest.remove(date) } else { rest.insert(date) }
                            shelf.books[i].rest = rest
                        }
                    }.disabled(!marked && b.count(d,b.due)<=1)
                }
                let dates = (b.rest ?? []).filter { $0>=d }.sorted()
                if !dates.isEmpty { Text("Rest · "+dates.map(Day.label).joined(separator:", ")).font(.caption) }
            }
        }.padding(14).background(.white.opacity(0.065),in:RoundedRectangle(cornerRadius:14))
    }
    var body:some View {
        let error = c.isPreview ? message(c.previewState) : store.state
        VStack(spacing:12) {
            HStack {
                Text("Finish Line").font(.system(size:26,weight:.bold,design:.serif))
                Spacer()
                if s.draft == nil && !current.isEmpty && error.isEmpty {
                    Button("Add book") { edit { $0.draft = Draft() } }
                }
            }
            if error=="Loading" || error=="Read error" {
                Spacer()
                Volume(fraction:0.24).frame(width:145,height:75)
                Text(error=="Loading" ? "Opening your bookshelf" : "Your bookshelf couldn’t be read.")
                if error != "Loading" { Button("Try again") { store.load(preview:c.isPreview,retry:true) } }
                Spacer()
            } else {
                if !error.isEmpty {
                    HStack {
                        Text(error=="Unsaved" ? "Changes aren’t saved." : "Shelf full. Last change skipped.")
                        Button("Retry save") { store.save() }
                    }.foregroundStyle(gold)
                }
                ScrollView {
                    LazyVStack(alignment:.leading,spacing:12) {
                        if let draft = s.draft { form(draft) }
                        else {
                            if let b = current.first {
                                detail(b)
                                if current.count>1 {
                                    Text("Also reading").font(.headline).foregroundStyle(gold)
                                    ForEach(current.dropFirst()) { other in
                                        HStack {
                                            Text(other.title).lineLimit(1)
                                            Spacer()
                                            Text("\(other.page) of \(other.total)")
                                            Button("Show on Dock") {
                                                edit { shelf in
                                                    shelf.books.removeAll { $0.id==other.id }
                                                    shelf.books.insert(other,at:0)
                                                    shelf.entry = nil
                                                }
                                            }
                                        }
                                    }
                                }
                            } else {
                                VStack(spacing:16) {
                                    Volume(fraction:finished.isEmpty ? 0.22:1).frame(width:198,height:98)
                                    Text(finished.isEmpty ? "What are you reading?" : "All caught up").font(.title2.bold())
                                    Text("Set a finish date to see how much to read each day.")
                                    Button("Add book") { edit { $0.draft = Draft() } }.buttonStyle(.borderedProminent)
                                }.padding(.vertical,46).frame(maxWidth:.infinity)
                            }
                            Divider()
                            Text("Finished").font(.headline).foregroundStyle(gold)
                            if finished.isEmpty { Text("Completed books and reading times will appear here.").font(.callout) }
                            ForEach(finished) { book in
                                HStack {
                                    Image(systemName:"checkmark.seal.fill").foregroundStyle(mint)
                                    Text(book.title)
                                    Spacer()
                                    Text(days(book.duration)).monospacedDigit()
                                }
                            }
                        }
                    }.padding(2)
                }
            }
        }.padding(16).frame(maxWidth:.infinity,maxHeight:.infinity)
        .foregroundStyle(paper).background(LinearGradient(colors:[ink,Color(red:0.025,green:0.10,blue:0.12)],startPoint:.topLeading,endPoint:.bottomTrailing))
        .environment(\.locale,Locale(identifier:"en_US")).tint(Color(red:0.06,green:0.46,blue:0.41)).textFieldStyle(.roundedBorder)
        .onAppear { store.load(preview:c.isPreview) }
    }
}
