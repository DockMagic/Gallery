import SwiftUI
import DockMagicKit

enum Route: Equatable {
    case home, capture, edit(UUID), pass(UUID), snooze(UUID), remove(UUID), filter
    var id: UUID? {
        switch self {
        case .edit(let id),.pass(let id),.snooze(let id),.remove(let id): return id
        default: return nil
        }
    }
}

struct Kitchen:View {
    let c:PopupContext
    @ObservedObject var store:Pantry
    @Environment(\.accessibilityReduceMotion) var reduce
    @State var route = Route.home
    @State var tab = 0
    @State var person:String?
    @State var picking = false
    @State var note = ""
    @State var copied = false
    @State var recipient = ""
    @State var search = ""

    var book:Book { store.book }
    var today:Day { store.today }
    var current:Potato? { book.items.first { $0.id == route.id } }
    var shown:Route {
        if c.isPreview {
            if c.previewExample == "Passing" || c.previewExample == "Catch",let p = book.items.first { return .pass(p.id) }
            if c.previewExample == "Snooze",let p = book.items.first { return .snooze(p.id) }
            if c.previewExample == "Edit",let p = book.items.first { return .edit(p.id) }
            if c.previewExample == "Quick add" { return .capture }
        }
        return route
    }
    var section:Int { c.previewExample == "People" ? 2 : tab }
    var body:some View {
        ZStack {
            LinearGradient(colors:[Color(0x422931),.pan,Color(0x291e27)],startPoint:.topLeading,endPoint:.bottomTrailing)
            VStack(alignment:.leading,spacing:14) {
                header
                if let problem = store.problem {
                    HStack {
                        Text(problem).foregroundStyle(Color.ember)
                        Spacer()
                        Button("Retry") { store.retry() }.buttonLook()
                    }
                }
                if !note.isEmpty {
                    Text(note).fontWeight(.semibold).foregroundStyle(Color.ember).fixedSize(horizontal:false,vertical:true)
                }
                if store.phase != .ready {
                    welcome
                } else if picking {
                    picker
                } else {
                    switch shown {
                    case .home:
                        if book.items.isEmpty { welcome }
                        else { overview }
                    case .capture: form(nil)
                    case .filter: filterPage
                    default:
                        if let p = book.items.first(where:{ $0.id == shown.id }) {
                            switch shown {
                            case .pass: passPage(p)
                            case .snooze: snoozePage(p)
                            case .remove: confirm(p)
                            default: form(p)
                            }
                        }
                    }
                }
            }.padding(18).frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.topLeading)
        }
        .foregroundStyle(Color.milk).tint(Color.toast).colorScheme(.dark)
        .font(.system(size:14,weight:.medium,design:.rounded))
        .frame(width:c.size.width,height:c.size.height)
        .onAppear { store.checkDay() }
        .onChange(of:c.isKey) { _,_ in store.checkDay() }
        .onChange(of:store.flight) { old,new in
            if old != nil && new == nil && route.id == old?.potato.id { go(.home) }
        }
    }

    func go(_ destination:Route) {
        route = destination
        note = ""
        copied = false
        picking = false
        search = ""
    }
    var header:some View {
        HStack(spacing:12) {
            VStack(alignment:.leading,spacing:2) {
                Text("Hot Potato").font(.system(size:30,weight:.black,design:.serif)).foregroundStyle(Color.milk)
                if store.phase == .ready && !book.items.isEmpty {
                    HStack(spacing:6) {
                        Text("\(book.overdue(today)) overdue").foregroundStyle(book.overdue(today)>0 ? Color.ember : Color.mintLeaf)
                        Text("•  \(book.list().count) open across all meetings").foregroundStyle(Color.dim)
                    }.font(.system(size:12,weight:.semibold,design:.rounded))
                } else { Text("Meeting actions").caption() }
            }
            Spacer()
            if store.phase == .ready {
                if shown == .home && !book.items.isEmpty {
                    Button { go(.capture) } label:{
                        Label(book.draft == nil ? "Add actions" : "Resume draft",systemImage:"plus")
                    }.buttonLook(.gold,true)
                } else if shown != .home {
                    Button {
                        if picking { picking = false; note = "" }
                        else { go(.home) }
                    } label:{ Label("Back",systemImage:"chevron.left") }.buttonLook().disabled(store.flight != nil)
                }
            }
        }
    }

    var welcome:some View {
        let error = store.phase == .failed
        let waiting = store.phase == .loading
        return VStack(spacing:14) {
            Spacer()
            ZStack {
                Circle().fill(RadialGradient(colors:[.toast.opacity(0.28),.clear],center:.center,startRadius:20,endRadius:128))
                Portrait(heat:error ? .hot : waiting ? .idle : .cool,active:false).frame(width:210,height:196)
            }.frame(height:236)
            Text(error ? "Can’t read your actions" : waiting ? "Opening your actions" : "Who’s holding the potato?")
                .font(.system(size:24,weight:.bold,design:.serif))
            Text(error ? "Saved actions are untouched. Try reading them again." : waiting ? "Reading the list saved on this Mac." : "Name the meeting, then add one action per line.\nTry “Sam: send the quote by Friday”.")
                .foregroundStyle(Color.dim).multilineTextAlignment(.center).lineSpacing(4)
            if !waiting {
                Button(error ? "Try again" : book.draft == nil ? "Add actions" : "Resume draft") {
                    if error { Task { await store.load() } } else { go(.capture) }
                }.buttonLook(.gold,true).padding(.top,6)
            }
            Spacer()
        }.frame(maxWidth:.infinity,maxHeight:.infinity).tray(.toast)
    }

    var overview:some View {
        let selected = c.previewExample == "One-to-one" ? "Sam" : person
        let open = book.list(person:selected)
        let done = book.list(person:selected,done:true)
        let tasks = section == 0 ? open : done
        return VStack(spacing:12) {
            HStack(spacing:4) {
                ForEach(0..<3,id:\.self) { i in
                    Button(["Open \(open.count)","Done \(done.count)","People"][i]) { tab = i; copied = false; note = "" }
                        .buttonLook(section == i ? .gold : .quiet)
                }
                Spacer(minLength:0)
                if section != 2 {
                    Button { go(.filter) } label:{
                        HStack(spacing:6) {
                            Image(systemName:"person.crop.circle")
                            Text(selected ?? "Everyone").lineLimit(1)
                            Image(systemName:"chevron.down").font(.system(size:10,weight:.bold))
                        }
                    }.buttonLook()
                }
            }
            if section == 2 {
                peoplePage
            } else {
                if let name = selected {
                    HStack {
                        Text("\(book.onTime(name)) of \(done.count) done on time").caption()
                        Spacer()
                        Button(copied ? "Nudge copied" : "Copy nudge") { copy(name) }.buttonLook(.gold).disabled(open.isEmpty)
                        Button("Show all") { person = nil; copied = false }.buttonLook()
                    }
                }
                if tasks.isEmpty {
                    VStack(spacing:16) {
                        Portrait(heat:.finished).frame(width:158,height:150)
                        Text(section == 0 ? "No open actions" : "No finished actions yet")
                            .font(.system(size:21,weight:.bold,design:.serif))
                        if person != nil { Text("Filtered by holder").caption() }
                    }.frame(maxWidth:.infinity,maxHeight:.infinity).tray(.mintLeaf)
                } else {
                    ScrollView {
                        LazyVStack(spacing:10) {
                            ForEach(tasks) { p in row(p) }
                        }.padding(.bottom,6)
                    }.id("\(section)-\(person ?? "")")
                }
            }
        }
    }

    func row(_ p:Potato) -> some View {
        let heat = p.heat(today)
        let closed = p.finished != nil
        let date = p.finished ?? p.target
        return HStack(spacing:12) {
            VStack(spacing:2) {
                Portrait(heat:heat,active:!c.isPreview).frame(width:90,height:84)
                Button { person = p.owner; copied = false; note = "" } label:{
                    Text(p.owner).lineLimit(1).font(.system(size:14,weight:.bold,design:.rounded))
                }.buttonLook(.quiet).help("Filter by \(p.owner)")
            }.frame(width:94)
            VStack(alignment:.leading,spacing:6) {
                HStack(alignment:.top) {
                    Text(p.title).font(.system(size:17,weight:.bold,design:.rounded)).fixedSize(horizontal:false,vertical:true)
                    Spacer(minLength:0)
                    Button { startEdit(p) } label:{ Image(systemName:"pencil") }
                        .buttonLook().accessibilityLabel("Edit action and view history").help("Edit, view history or delete")
                }
                HStack(spacing:5) {
                    Image(systemName:"person.2.fill")
                    Text(p.meeting).lineLimit(2)
                }.caption()
                HStack(spacing:7) {
                    Text(p.status(today)).foregroundStyle(heat.tint).fontWeight(.bold)
                    Text((closed ? "Done " : p.deferred != nil ? "Snoozed to " : "Due ") + (date.year == today.year ? date.short : date.full)).caption()
                }
                HStack(spacing:6) {
                    if !closed {
                        Button { startPass(p) } label:{ Label("Pass",systemImage:"arrow.up.forward") }.buttonLook()
                        Button { go(.snooze(p.id)) } label:{ Label("Snooze",systemImage:"clock") }.buttonLook()
                    }
                    Spacer()
                    Button {
                        if store.change({ b in
                            if let i = b.items.firstIndex(where:{ $0.id == p.id }) {
                                b.items[i].finished = closed ? nil : today
                            }
                        }) { copied = false }
                    } label:{ Label(closed ? "Reopen" : "Done",systemImage:closed ? "arrow.uturn.backward" : "checkmark") }
                        .buttonLook(closed ? .clay : .green)
                }.padding(.top,3)
            }
        }.padding(12).tray(heat.tint)
    }

    var peoplePage:some View {
        ScrollView {
            LazyVStack(alignment:.leading,spacing:10) {
                Text("On time means finished by the original due date, even after a snooze. Credit goes to the final holder.")
                    .caption().fixedSize(horizontal:false,vertical:true)
                ForEach(book.people,id:\.self) { name in
                    let tasks = book.list(person:name)
                    let done = book.list(person:name,done:true)
                    HStack(spacing:12) {
                        Portrait(heat:tasks.first?.heat(today) ?? .finished,active:false).frame(width:60,height:58)
                        VStack(alignment:.leading,spacing:4) {
                            Text(name).font(.headline)
                            Text("\(book.onTime(name)) of \(done.count) done on time").foregroundStyle(Color.mintLeaf)
                        }
                        Spacer()
                        Button("\(tasks.count) open") { person = name; tab = 0; copied = false }.buttonLook()
                    }.padding(12).tray()
                }
            }
        }
    }
    var filterPage:some View {
        VStack(alignment:.leading,spacing:12) {
            Text("Filter by holder").font(.title2.bold())
            Field(hint:"Find a person",value:$search)
            ScrollView {
                LazyVStack(spacing:6) {
                    Button("Everyone") { person = nil; go(.home) }.buttonLook(.gold)
                    ForEach(book.people.filter { search.isEmpty || $0.personKey.contains(search.personKey) },id:\.self) { name in
                        Button { person = name; go(.home) } label:{
                            HStack { Text(name); Spacer(); Text("\(book.list(person:name).count) open") }.padding(6)
                        }.buttonLook()
                    }
                }
            }
        }
    }
    func copy(_ name:String) {
        guard let message = book.nudge(name) else { return }
        Task {
            do { try await DM.copy(message); if person == name { copied = true; note = "" } }
            catch { note = "Couldn’t copy the nudge. Try again." }
        }
    }
}
