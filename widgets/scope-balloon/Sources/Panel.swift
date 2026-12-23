import SwiftUI
import DockMagicKit

struct Ticket: ButtonStyle {
    var primary = false
    func makeBody(configuration:Configuration) -> some View {
        configuration.label.font(.system(size:13,weight:.semibold,design:.rounded))
            .padding(.horizontal,10).frame(minHeight:29)
            .foregroundStyle(primary ? paper:ink)
            .background(RoundedRectangle(cornerRadius:8).fill(primary ? rust:gold.opacity(0.48)))
            .opacity(configuration.isPressed ? 0.6:1)
    }
}
struct Panel: View {
    let c: PopupContext
    @ObservedObject var store = Store.shared
    @State private var confirming = false
    @State private var choosing = false
    @State private var ids = Set<UUID>()
    @State private var review = false
    @State private var message = ""
    var book: Ledger { c.isPreview ? (c.previewState == .empty ? Ledger() : .example(c.previewExample)) : store.book }
    var status: String { state(c.isPreview,c.previewState,store.status) }
    func change(_ edit:(inout Ledger)->Void) {
        var l = book
        edit(&l)
        apply(l)
        message = ""
    }
    func apply(_ next: Ledger) {
        let previous = book.current?.id
        store.set(next)
        ids = store.book.retainedSelection(ids, from:previous)
        if previous != store.book.current?.id { review = false }
    }
    func start(_ d: Draft) {
        choosing = false
        change{$0.draft = d}
    }
    func field(_ title:String,_ key:WritableKeyPath<Draft,String>) -> some View {
        VStack(alignment:.leading,spacing:4) {
            Text(title).font(.caption.bold())
            TextField("",text:Binding(get:{book.draft?[keyPath:key] ?? ""},set:{ v in change{$0.draft?[keyPath:key] = v} }))
                .textFieldStyle(.plain).padding(9).background(.white.opacity(0.62),in:RoundedRectangle(cornerRadius:8))
                .overlay(RoundedRectangle(cornerRadius:8).stroke(rust.opacity(0.32)))
        }
    }
    func form(_ d:Draft) -> some View {
        VStack(alignment:.leading,spacing:12) {
            Text((d.editing == nil ? "New ":"Edit ") + (d.project ? "project":"extra")).font(.title2.bold())
            field(d.project ? "Project name":"Requested work",\.name)
            HStack {
                if d.project {
                    field("Agreed price",\.amount)
                    field("Currency",\.currency).frame(width:78)
                }
                field(d.project ? "Estimated hours":"Extra hours",\.hours)
            }
            if !d.project {
                HStack {
                    ForEach(Charge.allCases,id:\.self) { ch in
                        Button(ch.rawValue) { change{$0.draft?.charge = ch} }.buttonStyle(Ticket(primary:d.charge == ch))
                    }
                }
            }
            Text(message.isEmpty ? "Use positive amounts up to 999,999,999 with up to two decimals." : message)
                .font(.caption).foregroundStyle(rust)
            HStack {
                if d.editing != nil {
                    Button(d.project ? "Delete project":"Delete extra") { confirming = true }
                }
                Spacer()
                Button("Cancel"){change{$0.draft = nil}}
                Button("Save "+(d.project ? "project":"extra")) {
                    var l = book
                    if l.commit() { apply(l); message = "" }
                    else { message = "Check the name (1–200 characters), positive amounts and three-letter currency." }
                }.buttonStyle(Ticket(primary:true))
            }
        }
    }
    func confirmation(_ d: Draft) -> some View {
        let p = book.current
        let title = d.project ? p?.name : p?.extras.first { $0.id == d.editing }?.name
        return VStack(spacing:14) {
            Text(d.project ? "Delete project?" : "Delete extra?").font(.title2.bold())
            Text(title ?? d.name).bold().lineLimit(3)
            Text(d.project ? "This will permanently remove the project and all its extras." : "This will permanently remove the extra from this project.")
                .multilineTextAlignment(.center)
            HStack {
                Button("Cancel") { confirming = false }
                Button(d.project ? "Delete project" : "Delete extra") {
                    change { $0.deleteEditedItem() }
                    confirming = false
                }.buttonStyle(Ticket(primary:true))
            }
        }.frame(maxWidth:.infinity,maxHeight:.infinity)
    }
    func header(_ p:Project?) -> some View {
        HStack(spacing:12) {
            Flight(load:p?.ratio ?? 0).frame(width:154)
            VStack(alignment:.leading,spacing:6) {
                Text("SCOPE BALLOON").tracking(2).font(.caption.bold()).foregroundStyle(gold)
                if let p {
                    Text(p.name).font(.title2.bold()).lineLimit(1)
                    Text(p.percent + " creep").font(.system(size:30,weight:.bold,design:.serif)).foregroundStyle(gold)
                    Text("\(digits(p.free)) h free / \(digits(p.estimate)) h planned")
                    Text("Effective  \(p.money(p.effective))/h").bold()
                    Text("Planned    \(p.money(p.planned))/h")
                } else {
                    Text(status.isEmpty ? "Ready for takeoff" : status).font(.title.bold())
                    Text(status.isEmpty ? "See what each favour costs you." : status == "Loading" ? "Opening your projects…" : "Your saved projects are untouched.")
                }
            }.lineLimit(1).minimumScaleFactor(0.66).frame(maxWidth:.infinity,alignment:.leading)
        }.padding(12).frame(height:211).foregroundStyle(paper).background(Dusk())
    }
    func list(_ p:Project) -> some View {
        VStack(spacing:10) {
            HStack {
                Button("Projects ▾"){ choosing = true }
                Button("Edit project"){start(Draft(project:true,editing:p.id,name:p.name,amount:digits(p.price),hours:digits(p.estimate),currency:p.currency ?? "USD"))}
                Spacer()
                Button("Add extra"){start(Draft(project:false))}.buttonStyle(Ticket(primary:true))
            }
            HStack {
                Text("EXTRAS").tracking(1.5).bold()
                Spacer()
                Text("Select to quote · Click work to edit")
            }.font(.caption).foregroundStyle(rust)
            if p.extras.isEmpty {
                Spacer()
                Text("No extras yet").font(.title3.bold())
                Text("Add a request and mark it free, billed or declined.")
                Spacer()
            } else {
                ScrollView {
                    LazyVStack(spacing:0) {
                        ForEach(p.extras) { e in
                            HStack {
                                Button {
                                    if !ids.insert(e.id).inserted { ids.remove(e.id) }
                                } label: {
                                    Image(systemName:ids.contains(e.id) ? "checkmark.square.fill":"square").font(.title3).frame(width:24,height:30).foregroundStyle(rust)
                                }.buttonStyle(.plain).accessibilityLabel("Select "+e.name)
                                Button {start(Draft(project:false,editing:e.id,name:e.name,hours:digits(e.hours),charge:e.charge))} label: {
                                    HStack {
                                        Text(e.name).lineLimit(2)
                                        Spacer()
                                        Text(digits(e.hours)+" h").bold().fixedSize()
                                        Text(e.charge.rawValue).font(.caption.bold()).frame(width:72,height:24)
                                            .background(e.charge == .free ? gold.opacity(0.6):ink.opacity(0.08),in:Capsule())
                                    }.contentShape(Rectangle())
                                }.buttonStyle(.plain)
                            }.padding(.vertical,6)
                            Divider()
                        }
                    }
                }
                HStack {
                    Text("\(ids.count) selected")
                    Spacer()
                    Button("Change request"){review = true; message = ""}.buttonStyle(Ticket(primary:true)).disabled(ids.isEmpty).opacity(ids.isEmpty ? 0.5:1)
                }
            }
        }
    }
    var body: some View {
        VStack(spacing:0) {
            header(status.isEmpty ? book.current:nil)
            VStack(alignment:.leading,spacing:10) {
                if !store.warning.isEmpty && !c.isPreview {
                    HStack { Text(store.warning); Button("Retry"){store.flush()} }
                }
                if !status.isEmpty {
                    VStack(spacing:16) {
                        Text(status == "Loading" ? "Reading the local ledger…" : "Couldn’t open the local ledger.").font(.title3.bold())
                        if status != "Loading" { Button("Try again"){store.load()} }
                    }.frame(maxWidth:.infinity,maxHeight:.infinity)
                } else if let d = book.draft {
                    if confirming || (c.isPreview && c.previewExample == "Delete project") {
                        confirmation(d)
                    } else { ScrollView {form(d)} }
                }
                else if choosing {
                    HStack {
                        Button("Back"){choosing = false}
                        Spacer()
                        Button("New project"){start(Draft(project:true))}.buttonStyle(Ticket(primary:true))
                    }
                    ScrollView {
                        ForEach(book.projects) { p in
                            Button { change{$0.selected = p.id}; choosing = false } label: {
                                HStack {Text(p.name); Spacer(); Text(p.percent+" creep").fixedSize()}
                            }
                        }
                    }
                } else if let p = book.current {
                    if review, let quote = p.request(ids) {
                        Text("Change request").font(.title2.bold())
                        ScrollView {Text(quote).frame(maxWidth:.infinity,alignment:.leading).textSelection(.enabled)}
                        HStack {
                            Button("Back"){review = false; message = ""}
                            Text(message)
                            Spacer()
                            Button("Copy request"){ Task {
                                do { try await DM.copy(quote); message = "Copied" }
                                catch { message = "Copy failed" }
                            }}.buttonStyle(Ticket(primary:true))
                        }
                    } else { list(p) }
                } else {
                    VStack(spacing:18) {
                        Text("Start with the agreed scope").font(.system(size:24,weight:.bold,design:.serif))
                        Text("Enter the price and estimated hours. As you add free work, watch your hourly rate change.").multilineTextAlignment(.center).frame(width:308)
                        Button("Add first project"){start(Draft(project:true))}.buttonStyle(Ticket(primary:true))
                    }.frame(maxWidth:.infinity,maxHeight:.infinity)
                }
            }.padding(18).frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.topLeading)
        }.background(paper).foregroundStyle(ink).font(.system(size:14,design:.rounded)).buttonStyle(Ticket()).environment(\.colorScheme,.light)
    }
}
