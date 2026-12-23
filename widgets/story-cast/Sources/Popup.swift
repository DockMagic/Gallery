import SwiftUI
import DockMagicKit

struct CastListPopup: View {
    let c: PopupContext
    @ObservedObject private var model = Archive.shared
    @State private var focus: UUID?
    @State private var shelf = false
    @State private var threads = false
    @State private var search = false
    @State private var query = ""
    @State private var picking: Bool?
    @State private var confirm = false

    var phase: Phase { Phase.get(c.isPreview,c.previewState,model) }
    var book: Volume? {
        guard phase == .live else { return nil }
        return c.isPreview ? SampleCast.preview(c.previewExample) : model.library.current
    }
    var person: Person? { book?.person(c.isPreview && c.previewExample == "Profile" ? book?.people.first?.id : focus) }
    var draft: Draft? {
        if c.isPreview {
            if c.previewExample == "New character" { return Draft(type:.person,text:"Rosamund",chapter:"12",face:2) }
            if c.previewExample == "New thread" {
                return Draft(type:.link,owner:book?.people.first?.id,other:book?.people.last?.id,text:"Friend",chapter:"12")
            }
            return nil
        }
        return model.library.draft
    }
    var chapter: String { String(book?.chapter ?? 1) }
    func close() {
        confirm = false
        picking = nil
        focus = nil
        search = false
        query = ""
        shelf = false
        threads = false
    }
    func write(_ d: Draft?) {
        model.change { $0.draft = d }
    }
    func new(_ type: Entry, owner: UUID? = nil) {
        write(Draft(type:type,owner:owner,chapter:chapter,face:(book?.people.count ?? 0)%6))
    }
    func edit(_ t:ThreadLink) {
        write(Draft(type:.link,editing:t.id,owner:t.from,other:t.to,text:t.label,chapter:String(t.chapter)))
    }
    func save(_ d: Draft) {
        var saved: UUID?
        model.change { data in
            saved = data.commit()
            if d.type == .person, data.current?.person(saved) != nil { model.signal(pin:saved) }
            if d.type == .link, data.current?.links.contains(where:{ $0.id == saved }) == true {
                model.signal(pin:d.other,link:saved)
            }
        }
        close()
        if d.type == .nickname || d.type == .note { focus = d.owner }
    }
    func step(_ delta:Int) {
        model.change { data in
            guard let i = data.index else { return }
            let next = data.books[i].chapter.addingReportingOverflow(delta)
            if !next.overflow && next.partialValue > 0 { data.books[i].chapter = next.partialValue }
        }
    }
    var body: some View {
        ZStack {
            Wall()
            if let v = book {
                VStack(spacing:0) {
                    header(v)
                    if v.people.isEmpty {
                        welcome(.live).frame(maxWidth:.infinity,maxHeight:.infinity)
                    } else {
                        Board(volume:v,motion:model.motion,movingPin:model.movingPin,movingLink:model.movingLink,
                              select:{ focus = $0.id },edit:edit) { id, point in
                            model.signal(pin:id)
                            model.change { data in
                                if let i = data.index { data.books[i].move(id,to:point) }
                            }
                        }.id(v.id)
                    }
                    footer(v)
                }
            } else { welcome(phase) }
            if draft != nil || person != nil || search || shelf || threads {
                Color.black.opacity(0.52).contentShape(Rectangle()).onTapGesture { if draft == nil { close() } }
                if let d = draft {
                    if confirm { deletion(d) }
                    else if let picking, let v = book { directory(v,source:picking) }
                    else { editor(d) }
                } else if let v = book {
                    if shelf { library(v) }
                    else if search { directory(v,source:nil) }
                    else if threads { linkList(v) }
                    else if let person { profile(person,v) }
                }
            }
            if model.unsaved && !c.isPreview {
                VStack {
                    HStack {
                        Text("Changes aren’t saved. Check storage and retry.").font(.type(12))
                        Button("Retry") { model.save() }.buttonStyle(SlipButton())
                    }.padding(6).background(Color.rust)
                    Spacer()
                }
            }
        }.frame(width:c.size.width,height:c.size.height)
            .foregroundStyle(Color.paper)
            .task { if !c.isPreview { await model.load() } }
    }
    func header(_ v:Volume) -> some View {
        HStack(spacing:12) {
            Button { shelf = true } label: {
                HStack(spacing:14) {
                    Image(systemName:"books.vertical.fill").font(.system(size:25)).foregroundStyle(Color.brass)
                    VStack(alignment:.leading,spacing:3) {
                        Text("CAST LIST").tracking(3).font(.type(11)).foregroundStyle(Color.brass)
                        Text(v.title).font(.book(23)).lineLimit(1)
                    }
                    Image(systemName:"chevron.down").font(.system(size:13,weight:.bold))
                }.contentShape(Rectangle())
            }.buttonStyle(.plain).help("Switch, edit or add books")
            Spacer(minLength:0)
            Button("−") { step(-1) }.disabled(v.chapter == 1).accessibilityLabel("Previous chapter")
            Button { new(.chapter) } label: {
                Text("Chapter \(chapter)").font(.book(16)).lineLimit(1).foregroundStyle(Color.brass)
            }.buttonStyle(.plain).layoutPriority(1)
            Button("+") { step(1) }.disabled(v.chapter == Int.max).accessibilityLabel("Next chapter")
        }.buttonStyle(SlipButton()).padding(.horizontal,24).frame(height:76)
            .background(Color(0x0e292a).opacity(0.84))
            .overlay(alignment:.bottom) { Rectangle().fill(Color.brass.opacity(0.66)).frame(height:2) }
    }
    func footer(_ v:Volume) -> some View {
        HStack(spacing:12) {
            Text("\(v.people.count) met").font(.book(18)).foregroundStyle(Color.ink)
            Spacer()
            Button { search = true } label: { Label("Find a name",systemImage:"magnifyingglass") }
            Button("Threads (\(v.links.count))") { threads = true }
            Button("New thread") { new(.link) }.disabled(v.people.count < 2).opacity(v.people.count < 2 ? 0.48 : 1)
            Button("+ Character") { new(.person) }.buttonStyle(SlipButton(shade:.rust))
        }.buttonStyle(SlipButton()).padding(.horizontal,24).frame(height:72)
            .background(Stock())
    }
    func welcome(_ state:Phase) -> some View {
        VStack(spacing:32) {
            ZStack {
                Stock().frame(width:116,height:143).rotationEffect(.degrees(14))
                Portrait(person:Person(name:"Who?",chapter:1,face:0,x:0,y:0))
                    .frame(width:116,height:143).rotationEffect(.degrees(-8))
            }
            Sheet(title:state == .live ? "No one met yet" : "Cast List",width:410) {
                switch state {
                case .live:
                    Text("No portraits at this chapter. Change the chapter above or pin a character to the wall.")
                case .loading: Text("Opening your books and arranging the portraits.")
                case .failed:
                    Text("Your books couldn’t be opened. Your saved copy is protected.")
                    Button("Try again") { Task { await model.load() } }
                case .empty:
                    Text("Start with a book. Pin each name, note and connection to the chapter where you learned it.")
                    Button("Add your first book") { new(.book) }
                }
            }
        }
    }

    func library(_ v:Volume) -> some View {
        Sheet(title:"Books") {
            ScrollView {
                VStack(spacing:10) {
                    ForEach(model.library.books) { b in
                        HStack {
                            Button {
                                model.change { $0.selected = b.id }
                                close()
                            } label: {
                                VStack(alignment:.leading) {
                                    Text(b.title).font(.book(16)).fixedSize(horizontal:false,vertical:true)
                                    Text("Chapter \(String(b.chapter))\(v.id == b.id ? "  •  Open" : "")").font(.type(12))
                                }.frame(maxWidth:.infinity,alignment:.leading).contentShape(Rectangle())
                            }.buttonStyle(.plain)
                            if v.id == b.id {
                                Button("Edit") { write(Draft(type:.book,editing:v.id,text:v.title)) }
                            }
                        }
                        Divider()
                    }
                }
            }.frame(height:280)
            HStack {
                Button("Add book") { new(.book) }
                Spacer()
                Button("Close") { close() }
            }
        }
    }
    func directory(_ v:Volume,source:Bool?) -> some View {
        let results = v.people.filter { $0.matches(query) }
        return Sheet(title:source == nil ? "Find a character" : "Choose a character") {
            LedgerField(hint:"Name or nickname",value:$query)
            ScrollView {
                LazyVStack(alignment:.leading,spacing:8) {
                    if results.isEmpty { Text("No matches at this chapter.").font(.book(15)) }
                    ForEach(results) { p in
                        Button {
                            if let source, var d = draft {
                                if source { d.owner = p.id } else { d.other = p.id }
                                write(d)
                                picking = nil
                            } else { search = false; focus = p.id }
                            query = ""
                        } label: {
                            HStack {
                                Cameo(face:p.face).frame(width:36,height:38)
                                VStack(alignment:.leading) {
                                    Text(p.name).font(.book(15))
                                    let names = p.facts.filter(\.alias).map(\.text)
                                    if !names.isEmpty { Text(names.joined(separator:", ")) }
                                }
                                Spacer()
                                Text("Ch. \(String(p.chapter))").font(.type(11))
                            }.contentShape(Rectangle())
                        }.buttonStyle(.plain)
                        Divider()
                    }
                }
            }.frame(height:290)
            Button("Back") { query = ""; picking = nil; search = false }
        }
    }
    func linkRow(_ t:ThreadLink,_ v:Volume) -> some View {
        Button { edit(t) } label: {
            HStack {
                Circle().fill(t.color).frame(width:12,height:12).overlay(Circle().stroke(Color.ink.opacity(0.5)))
                Text("\(v.person(t.from)?.name ?? "")  •  \(t.label)  →  \(v.person(t.to)?.name ?? "")")
                    .fixedSize(horizontal:false,vertical:true)
                Spacer()
                Text("Ch. \(String(t.chapter))").font(.type(11))
                Image(systemName:"pencil")
            }.padding(.vertical,5).contentShape(Rectangle())
        }.buttonStyle(.plain)
    }
    func linkList(_ v:Volume) -> some View {
        Sheet(title:"Threads") {
            Text("Each thread runs from the first name to the second. Crowded labels stay here.")
            ScrollView {
                VStack {
                    if v.links.isEmpty { Text(v.people.count < 2 ? "Meet two people to connect them with a thread." : "Choose New thread to connect two portraits.").font(.script(16)) }
                    ForEach(v.links) { t in linkRow(t,v); Divider() }
                }
            }.frame(height:250)
            HStack {
                if v.people.count >= 2 { Button("New thread") { new(.link) } }
                Spacer()
                Button("Close") { close() }
            }
        }
    }
    func profile(_ p:Person,_ v:Volume) -> some View {
        Sheet(title:"Character file",width:490) {
            ScrollView {
                VStack(alignment:.leading,spacing:12) {
                    HStack(spacing:14) {
                        Cameo(face:p.face).frame(width:72,height:78)
                        VStack(alignment:.leading,spacing:6) {
                            Text(p.name).font(.book(20)).fixedSize(horizontal:false,vertical:true)
                            Text("Met in chapter \(String(p.chapter))").font(.type(12))
                        }
                        Spacer()
                        Button("Edit") { write(Draft(type:.person,editing:p.id,text:p.name,chapter:String(p.chapter),face:p.face)) }
                    }
                    Divider()
                    ForEach(p.facts.sorted { $0.chapter < $1.chapter }) { f in
                        Button {
                            write(Draft(type:f.alias ? .nickname : .note,editing:f.id,owner:p.id,text:f.text,chapter:String(f.chapter)))
                        } label: {
                            HStack {
                                VStack(alignment:.leading,spacing:4) {
                                    Text("\(f.alias ? "NICKNAME" : "NOTE")  /  Chapter \(String(f.chapter))").font(.type(12)).foregroundStyle(Color.rust)
                                    Text(f.text).font(.system(size:16,design:.serif)).fixedSize(horizontal:false,vertical:true)
                                }
                                Spacer()
                                Image(systemName:"pencil")
                            }.contentShape(Rectangle())
                        }.buttonStyle(.plain)
                        Divider()
                    }
                    ForEach(v.links.filter { $0.touches(p.id) }) { t in linkRow(t,v); Divider() }
                    if p.facts.isEmpty { Text("Add a nickname or note as you read.").font(.script(16)) }
                }
            }.frame(height:330)
            HStack {
                Button("+ Nickname") { new(.nickname,owner:p.id) }
                Button("+ Note") { new(.note,owner:p.id) }
                if v.people.count >= 2 { Button("+ Thread") { new(.link,owner:p.id) } }
                Spacer()
                Button("Done") { close() }
            }
        }
    }
    func binding<T>(_ d:Draft,_ key:WritableKeyPath<Draft,T>) -> Binding<T> {
        Binding(get:{ d[keyPath:key] },set:{ value in
            guard var latest = draft, latest.type == d.type else { return }
            latest[keyPath:key] = value
            write(latest)
        })
    }
    func editor(_ d:Draft) -> some View {
        let name = d.type == .link ? "thread" : d.type.rawValue
        let title = d.type == .chapter ? "Reading chapter" : (d.editing == nil ? "New " : "Edit ") + name
        return Sheet(title:title,width:500) {
            if d.type == .person {
                Text("Choose a silhouette").font(.type(12))
                HStack(spacing:12) {
                    ForEach(0..<6,id:\.self) { i in
                        Button { binding(d,\.face).wrappedValue = i } label: {
                            Cameo(face:i).frame(width:62,height:67)
                                .overlay(Rectangle().strokeBorder(d.face == i ? Color.rust : Color.ink.opacity(0.25),lineWidth:d.face == i ? 4 : 1))
                        }.buttonStyle(.plain).accessibilityLabel("Portrait \(i+1)")
                    }
                }
            }
            if d.type == .link {
                HStack {
                    Button(book?.person(d.owner)?.name ?? "From…") { picking = true }
                    Image(systemName:"arrow.right")
                    Button(book?.person(d.other)?.name ?? "To…") { picking = false }
                }
                HStack(spacing:8) {
                    ForEach(["Married","Parent of","Rival","Friend"],id:\.self) { kind in
                        Button(kind) { binding(d,\.text).wrappedValue = kind }
                            .buttonStyle(SlipButton(shade:kind == d.text ? .rust : .greenInk))
                    }
                }
            }
            if d.type != .chapter {
                let hint = d.type == .book ? "Book title" : d.type == .person ? "Character name" : d.type == .link ? "Relationship" : name.capitalized
                Text(hint).font(.type(12))
                LedgerField(hint:d.type == .link ? "Pick above or write your own" : hint,value:binding(d,\.text),multiline:d.type == .note)
            }
            if d.type != .book {
                HStack {
                    Text(d.type == .chapter ? "Show through chapter" : d.type == .person ? "First met in chapter" : "Learned in chapter")
                    LedgerField(hint:"Chapter",value:binding(d,\.chapter))
                }
            }
            if let error = d.validation {
                Text(error).font(.type(12)).foregroundStyle(Color.rust)
            } else if let n = d.chapter.number, n > (book?.chapter ?? 1), d.type != .chapter && d.type != .book {
                Text("Hidden until chapter \(String(n)).").font(.type(12))
            } else if d.type == .chapter { Text("Later discoveries will stay hidden.").font(.type(12)) }
            HStack {
                if d.editing != nil { Button("Delete") { confirm = true }.buttonStyle(SlipButton(shade:.rust)) }
                Spacer()
                Button("Cancel") { write(nil) }
                Button(d.type == .chapter ? "Set chapter" : "Save") { save(d) }
                    .disabled(d.validation != nil).opacity(d.validation == nil ? 1 : 0.45)
            }
        }
    }
    func deletion(_ d:Draft) -> some View {
        Sheet(title:"Delete this \(d.type == .link ? "thread" : d.type.rawValue)?") {
            Text(d.type == .book ? "The whole cast, all notes and threads across every chapter will be removed." : d.type == .person ? "This character, their facts and all their threads will be removed across every chapter." : "This entry will be permanently removed.")
            HStack {
                Button("Keep") { confirm = false }
                Spacer()
                Button("Delete permanently") { model.change { $0.delete(d) }; close() }.buttonStyle(SlipButton(shade:.rust))
            }
        }
    }
}
