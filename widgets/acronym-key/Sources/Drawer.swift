import SwiftUI
import DockMagicKit

struct TabKey: ButtonStyle {
    var active = false
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.font(.system(size:13,weight:.bold,design:.serif))
            .padding(.horizontal,12).frame(height:29)
            .foregroundStyle(active ? cream : ink)
            .background(RoundedRectangle(cornerRadius:4).fill(active ? pine : cream)
                .overlay(RoundedRectangle(cornerRadius:4).strokeBorder(.brown.opacity(0.55)))
                .shadow(color:ink.opacity(0.6),radius:1,y:2))
            .brightness(configuration.isPressed ? -0.16 : 0)
    }
}
struct Drawer: View {
    let c: PopupContext
    @ObservedObject var store = Cabinet.shared
    @State var mode = "Catalogue"
    @State var search = ""
    @Environment(\.accessibilityReduceMotion) var reduce
    @State var filed: Card?
    @State var moving: UUID?
    @State var rise: CGFloat = 0
    @State var depth: CGFloat = 0
    @State var deleting = false
    @State var round: [Card] = []
    @State var index = 0
    @State var revealed = false
    @State var right = 0
    @FocusState var focused: Bool
    var book: Catalog { store.display(c.isPreview,c.previewState) }
    var tab: String { c.previewExample ?? mode }
    var draft: Card? { tab == "New card" ? Card() : book.draft }
    var today: Card? { c.isPreview ? book.known.first : book.today(store.date) }
    var game: [Card] { c.isPreview ? book.quiz : round }
    var loading: Bool { c.isPreview ? c.previewState == .loading : store.loading }
    var broken: Bool { c.isPreview ? c.previewState == .failed : store.failed }
    func start() { round = book.quiz; index = 0; right = 0; revealed = false }
    func edit(_ item: Card?) {
        var next = book
        next.draft = item
        deleting = false
        store.save(next)
    }
    func field(_ title: String, _ path: WritableKeyPath<Card,String>) -> some View {
        HStack {
            Text(title).foregroundStyle(rust).frame(width:112,alignment:.leading)
            TextField("",text:Binding(get:{ draft?[keyPath:path] ?? "" }, set:{ value in
                if var card = draft { card[keyPath:path] = value; edit(card) }
            })).textFieldStyle(.plain).padding(7).background(.white.opacity(0.45))
        }.overlay(alignment:.bottom) { Rectangle().fill(pine.opacity(0.35)).frame(height:1) }
    }
    func commit(_ card: Card?) {
        var next = book
        if let card { next.put(card) }
        else { next.cards.removeAll { $0.id == draft?.id } }
        next.draft = nil
        if store.save(next) {
            filed = card
            deleting = false; search = ""; mode = card?.unknown == true ? "Find out" : "Catalogue"
        }
    }
    func editor(_ card: Card) -> some View {
        VStack(alignment:.leading,spacing:12) {
            let existing = book.cards.contains { $0.id == card.id }
            HStack {
                Text(existing ? "Edit card" : "New card").font(.system(size:22,weight:.bold,design:.serif))
                Spacer()
                Button("Cancel") { edit(nil) }
            }
            field("Acronym",\.term)
            field("Full words",\.words)
            field("Plain meaning",\.note)
            field("Team",\.team)
            Text("File all four fields, or save just the acronym to find out later.").font(.system(size:12,design:.serif))
            HStack {
                if deleting {
                    Text("Delete this card?")
                    Button("Keep") { deleting = false }
                    Button("Delete") { commit(nil) }.buttonStyle(TabKey(active:true))
                } else {
                    if existing { Button("Delete…") { deleting = true }.foregroundStyle(rust) }
                    Spacer()
                    Button("Find out later") { if let v = card.filed(true) { commit(v) } }.disabled(card.filed(true) == nil).opacity(card.filed(true) == nil ? 0.5 : 1)
                    Button("File card") { if let v = card.filed(false) { commit(v) } }.buttonStyle(TabKey(active:true)).disabled(card.filed(false) == nil).opacity(card.filed(false) == nil ? 0.5 : 1)
                }
            }
        }.padding(19).background(Paper())
    }
    func message(_ title: String, _ detail: String) -> some View {
        VStack(spacing:15) {
            Text("ACRONYM KEY").tracking(3).foregroundStyle(rust).bold()
            Rectangle().fill(rust.opacity(0.65)).frame(height:2)
            Text(title).font(.system(size:24,weight:.bold,design:.serif))
            Text(detail).multilineTextAlignment(.center).lineSpacing(4)
            Circle().fill(ink).frame(width:11,height:11).padding(3).background(metal,in:Circle())
        }.padding(22).frame(maxWidth:.infinity).background(Paper())
    }
    func entry(_ card: Card, featured: UUID?, shadow: CGFloat) -> some View {
        VStack(alignment:.leading,spacing:7) {
            HStack {
                Text(card.term).font(.system(size:22,weight:.bold,design:.monospaced))
                if card.id == featured { Text("TODAY").font(.caption.bold()).foregroundStyle(rust) }
                Spacer()
                Button("Edit") { edit(card) }
            }
            Rectangle().fill(rust.opacity(0.6)).frame(height:1.5)
            if card.unknown { Text("Find out").foregroundStyle(rust).bold() }
            if !card.words.isEmpty { Text(card.words).bold() }
            if !card.note.isEmpty { Text(card.note).font(.system(size:15,design:.serif)) }
        }.fixedSize(horizontal:false,vertical:true).padding(14).background(
            Paper().shadow(color:.black.opacity(0.65 * shadow),radius:6 * shadow,y:8 * shadow)
        )
    }
    func lift(_ id: UUID?) async {
        moving = nil
        rise = 0
        depth = 0
        guard let id, !reduce, !c.isPreview else { return }
        moving = id
        rise = 15
        do {
            try await Task.sleep(for:.milliseconds(20))
            withAnimation(.easeOut(duration:0.2)) { rise = -3; depth = 1 }
            try await Task.sleep(for:.milliseconds(200))
            withAnimation(.easeInOut(duration:0.1)) { rise = 0; depth = 0 }
        } catch { return }
    }
    @ViewBuilder func listing(_ groups: [[Card]], top: UUID?) -> some View {
        let priority = today
        if book.cards.isEmpty && search.isEmpty {
            message("Welcome to your drawer","Choose New card and type an acronym.\nAdd the full words, a plain meaning and a team, then choose File card.\n\nStill guessing? Choose Find out later.")
        } else if groups.isEmpty {
            message(search.isEmpty ? "All caught up" : "No matching cards",search.isEmpty ? "Use New card to save a question for later." : "Try fewer letters or file a new card.")
        } else {
            ForEach(groups.indices,id:\.self) { i in
                let group = groups[i]
                ForEach(group) { card in
                    let lifting = card.id == top && moving == card.id && !reduce
                    VStack(alignment:.leading,spacing:-2) {
                        if card.id == group.first?.id {
                            Text(card.group).bold().foregroundStyle(cream).padding(.horizontal,12).padding(.vertical,5).background(pine,in:RoundedRectangle(cornerRadius:4)).padding(.horizontal,10)
                        }
                        entry(card,featured:priority?.id,shadow:lifting ? depth : 0)
                    }
                    .offset(y:lifting ? rise : 0)
                    .zIndex(lifting ? 1 : 0)
                }
            }
        }
    }
    func grade(_ yes: Bool) {
        guard game.indices.contains(index) else { return }
        if !yes {
            var card = game[index]
            card.miss()
            var next = book
            next.put(card)
            guard store.save(next) else { return }
        } else { right += 1 }
        index += 1; revealed = false
    }
    @ViewBuilder var quiz: some View {
        if game.isEmpty { message("No quiz cards yet","File a meaning to start practising.") }
        else if game.indices.contains(index) {
            let item = game[index]
            VStack(spacing:14) {
                Text("Card \(index+1) of \(game.count)  ·  \(item.score) missed").foregroundStyle(rust)
                Text(item.group).bold()
                Text(item.term).font(.system(size:28,weight:.bold,design:.monospaced))
                if revealed {
                    Text(item.words).bold()
                    Text(item.note)
                    HStack {
                        Button("Missed it") { grade(false) }
                        Button("Got it") { grade(true) }.buttonStyle(TabKey(active:true))
                    }
                } else { Button("Show meaning") { revealed = true }.buttonStyle(TabKey(active:true)) }
            }.padding(24).frame(maxWidth:.infinity).background(Paper())
        } else {
            message("Quiz complete","You knew \(right) of \(game.count).")
            Button("Quiz again") { start() }
        }
    }
    var body: some View {
        VStack(spacing:10) {
            HStack {
                ForEach(["Catalogue","Find out","Quiz"],id:\.self) { name in
                    Button(name == "Find out" ? "Find out (\(book.waiting))" : name) {
                        filed = nil; mode = name; search = ""; if name == "Quiz" { start() }
                    }.buttonStyle(TabKey(active:tab == name))
                }
                Spacer()
                Button("New card") { edit(Card(term:search.clean)) }
            }.disabled(draft != nil || broken || loading).opacity(draft == nil ? 1 : 0.6)
            if !store.warning.isEmpty { HStack { Text(store.warning).foregroundStyle(cream); if store.queued != nil { Button("Retry") { store.flush() } } } }
            if draft == nil && tab != "Quiz" && !broken && !loading {
                HStack {
                    Image(systemName:"magnifyingglass")
                    TextField("",text:$search,prompt:Text("Search acronyms, meanings or teams").foregroundColor(ink.opacity(0.72))).textFieldStyle(.plain).focused($focused)
                    if !search.isEmpty { Button("Clear") { search = "" }.buttonStyle(.plain) }
                }.padding(10).background(Paper())
            }
            let showingCards = draft == nil && tab != "Quiz" && !broken && !loading
            let groups = showingCards ? book.groups(search,later:tab == "Find out",first:filed ?? today) : []
            let top = groups.first?.first?.id
            ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing:10) {
                    if broken {
                        message("Drawer unavailable","Your saved cards are untouched. Try reading them again.")
                        Button("Try again") { store.reload() }
                    } else if loading { message("Opening the drawer","Reading your cards…") }
                    else if let draft { editor(draft) }
                    else if tab == "Quiz" { quiz }
                    else { listing(groups,top:top) }
                }.padding(11).id("drawerTop")
            }
            .onChange(of:top) { _,_ in proxy.scrollTo("drawerTop",anchor:.top) }
            .task(id:top) { await lift(top) }
            }
            .onChange(of:search) { _,query in if !query.isEmpty { filed = nil } }
            .frame(maxWidth:.infinity,maxHeight:.infinity).background(ink.opacity(0.88))
            .overlay(RoundedRectangle(cornerRadius:5).strokeBorder(.black.opacity(0.5),lineWidth:3))
            HStack(spacing:32) {
                Text("Acronym Key").font(.system(size:19,weight:.bold,design:.serif)).padding(.horizontal,18).padding(.vertical,4).background(cream).padding(5).background(metal).padding(2).background(ink)
                Pull().frame(width:95,height:28)
            }.frame(maxWidth:.infinity).frame(height:64).background(Wood()).padding(.horizontal,-12).padding(.top,-10)
        }.padding([.top,.horizontal],12).frame(width:c.size.width,height:c.size.height)
        .background(Wood()).font(.system(size:13,design:.monospaced)).foregroundStyle(ink).buttonStyle(TabKey())
        .environment(\.colorScheme,.light)
        .onAppear { focused = draft == nil }
    }
}
