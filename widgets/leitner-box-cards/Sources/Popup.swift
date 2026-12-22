import DockMagicKit
import SwiftUI

enum SectionName: String, CaseIterable {
    case study = "Study", cards = "Cards", progress = "Progress"
    var icon: String {
        switch self {
        case .study: return "rectangle.on.rectangle"
        case .cards: return "list.bullet"
        case .progress: return "chart.bar.fill"
        }
    }
}

struct DeskButton: ButtonStyle {
    var primary = false
    var light = false
    @Environment(\.isEnabled) private var enabled
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.font(.system(size:13,weight:.semibold))
            .padding(.horizontal,14).frame(height:34)
            .foregroundStyle(primary ? (light ? cream : ink) : (light ? forest : cream))
            .background(primary ? (light ? forest : gold) : (light ? forest.opacity(0.07) : cream.opacity(0.07)), in:RoundedRectangle(cornerRadius:7))
            .overlay(RoundedRectangle(cornerRadius:7).strokeBorder((light ? forest : gold).opacity(0.42)))
            .opacity(enabled ? (configuration.isPressed ? 0.65 : 1) : 0.5)
            .contentShape(Rectangle())
    }
}

struct Stationery: View {
    var body: some View {
        let shape = RoundedRectangle(cornerRadius:10)
        ZStack {
            shape.fill(Color(0xD4BC90)).padding(.horizontal,8).offset(y:7)
            shape.fill(Color(0xEAD9B8)).padding(.horizontal,4).offset(y:4)
                .shadow(color:.black.opacity(0.25),radius:1,y:1)
            shape.fill(LinearGradient(colors:[Color(0xFFF9E9),Color(0xFFF6E1),Color(0xF6E7C6)],startPoint:.topLeading,endPoint:.bottomTrailing))
                .overlay(shape.strokeBorder(Color(0xD3B983)))
                .shadow(color:.black.opacity(0.25),radius:1,y:1)
        }.shadow(color:.black.opacity(0.35),radius:6,y:6)
    }
}

extension Catalog {
    static func sample(_ example:String?) -> Catalog {
        let now = Day.number()
        let pairs = [("What is the capital of Portugal?", "Lisbon"),("Which river flows through Paris?", "The Seine"),("Which country surrounds Lesotho?", "South Africa"),("What is the capital of Iceland?", "Reykjavík"),("Where are the Andes?", "South America"),("What is the largest ocean?", "The Pacific Ocean"),("Which sea lies east of Italy?", "The Adriatic Sea"),("What is the capital of Peru?", "Lima"),("Which continent contains the Sahara?", "Africa"),("Where is Mount Fuji?", "Japan"),("What is the capital of Kenya?", "Nairobi"),("Which ocean borders California?", "The Pacific Ocean")]
        var d = Deck(name:"World Geography")
        for (i,p) in pairs.enumerated() {
            d.cards.append(Card(front:p.0,back:p.1,due:example == "Caught up" ? now+1 : now,box:i < 8 ? 1 : 2))
        }
        let extra = ["Poland","Finland","Türkiye","Colombia","Thailand","Austria","Cuba","Italy","Greece","Australia","Canada","Sweden","Spain","France","India","Egypt","Morocco","Germany","Belgium","Denmark","South Korea","Ireland","Vietnam","Norway"]
        let answers = ["Warsaw","Helsinki","Ankara","Bogotá","Bangkok","Vienna","Havana","Rome","Athens","Canberra","Ottawa","Stockholm","Madrid","Paris","New Delhi","Cairo","Rabat","Berlin","Brussels","Copenhagen","Seoul","Dublin","Hanoi","Oslo"]
        for i in extra.indices {
            d.cards.append(Card(front:"What is the capital of \(extra[i])?",back:answers[i],due:now+1+i/3,box:i<6 ? 2 : i<14 ? 3 : i<20 ? 4 : 5))
        }
        let counts = [[18,2,0,0,0],[16,8,1,0,0],[11,12,5,0,0],[14,8,7,3,0],[12,9,6,7,1],[9,12,7,5,3],[10,9,6,7,4],d.counts]
        d.history = counts.enumerated().map { Week(start:Day.monday(now)-(7-$0.offset)*7,counts:$0.element,promotions:[2,9,12,10,11,13,8,6][$0.offset]) }
        var catalog = Catalog(decks:[d])
        if example == "Paste" { catalog.editor = .batch; catalog.paste = "Capital of Japan | Tokyo\nCapital of Brazil | Brasília" }
        if example == "One card" { catalog.editor = .single }
        if example == "New deck" { catalog.editor = .deck }
        return catalog
    }
}

struct RecallBoxesPopup: View {
    let c: PopupContext
    @ObservedObject private var library = Library.shared
    @State private var tab: SectionName = .study
    @State private var demo = Catalog()
    @State private var answer = false
    @State private var flight: Card?
    @State private var landed = false
    @State private var destination = 1
    @State private var deleteID: UUID?
    @State private var note = ""
    @FocusState private var studyFocus: Bool
    @Environment(\.accessibilityReduceMotion) private var reduced

    init(c: PopupContext) {
        self.c = c
        if c.isPreview {
            _demo = State(initialValue: (c.previewState == .empty || c.previewState == .failed || c.previewState == .loading) ? Catalog() : Catalog.sample(c.previewExample))
            _tab = State(initialValue: SectionName(rawValue:c.previewExample ?? "") ?? .study)
            _answer = State(initialValue:c.previewExample == "Answer")
        }
    }
    var data: Binding<Catalog> { c.isPreview ? $demo : $library.catalog }
    var catalog: Catalog { data.wrappedValue }
    var day: Int { library.day }
    var failed: Bool { c.isPreview ? c.previewState == .failed : library.loadError }
    var loading: Bool { c.isPreview ? c.previewState == .loading : !library.ready && !failed }
    var editing: Bool { catalog.editor != nil || catalog.deck == nil }
    var busy: Bool { loading || failed || flight != nil }
    func reset() {
        answer = false
        deleteID = nil
        library.message = ""
        note = ""
    }
    func start(_ editor: Editor) {
        reset()
        data.editor.wrappedValue = editor
    }
    var body: some View {
        let deck = catalog.deck
        let due = deck?.due(day) ?? []
        VStack(spacing:0) {
            header
            Rectangle().fill(gold.opacity(0.4)).frame(height:1)
            if library.saveError && !c.isPreview {
                HStack {
                    Text("Changes aren’t saved. Check the 5 MB storage limit.")
                    Button("Retry") { library.save() }
                }.font(.system(size:12,weight:.medium)).padding(.top,8)
            }
            if let deck, !failed && !loading { toolbar(deck,due.count) }
            else { Color.clear.frame(height:28) }
            GeometryReader { proxy in
                let size = proxy.size
                let offset = CGFloat(destination-3)*(size.width+34)/5
                Group {
                    if failed || loading { status }
                    else if editing {
                        CardEditor(data:data, day:day, note:$note) { newTab in
                            reset()
                            tab = newTab ?? tab
                            data.wrappedValue.closeEditor()
                        }
                    } else if let deck {
                        switch tab {
                        case .study:
                            if let card = flight ?? due.first {
                                Flashcard(card:card,answer:answer,flip:flip,rate:rate)
                                    .focusable().focusEffectDisabled().focused($studyFocus)
                                    .onAppear { studyFocus = true }
                                    .onKeyPress(.space) { flip(); return .handled }
                                    .onKeyPress("1") { guard answer else { return .ignored }; rate(false); return .handled }
                                    .onKeyPress("2") { guard answer else { return .ignored }; rate(true); return .handled }
                                    .allowsHitTesting(flight == nil)
                            } else { complete(deck) }
                        case .cards: list(deck)
                        case .progress: ProgressPage(deck:deck,day:day)
                        }
                    }
                }
                .frame(width:size.width,height:size.height)
                .background { if tab != .study || editing || failed || loading || (due.isEmpty && flight == nil) { Stationery() } }
                .foregroundStyle(ink)
                .environment(\.colorScheme,.light)
                .scaleEffect(landed ? 0.11 : 1)
                .rotationEffect(.degrees(landed ? Double(destination-3)*3 : 0))
                .offset(x:landed ? offset : 0,y:landed ? size.height/2 + 61 : 0)
                .opacity(landed ? 0 : 1)
            }
            .padding(.horizontal,tab == .study && !editing ? 22 : 6)
            .padding(.bottom,29)
            .zIndex(1)
            Cabinet(counts:deck?.counts ?? [0,0,0,0,0], active:flight == nil ? nil : destination)
        }
        .padding(.horizontal,22).padding(.bottom,19)
        .frame(maxWidth:.infinity,maxHeight:.infinity)
        .foregroundStyle(cream)
        .background(RadialGradient(colors:[Color(0x28584B),Color(0x10382F),Color(0x092B25)],center:UnitPoint(x:0.36,y:0.43),startRadius:30,endRadius:490))
        .overlay(RoundedRectangle(cornerRadius:14).strokeBorder(gold.opacity(0.36)).padding(5).allowsHitTesting(false))
        .onAppear { library.day = Day.number() }
        .onChange(of: day) { _,_ in answer = false }
    }

    var header: some View {
        HStack(spacing:10) {
            Lamp().frame(width:58,height:58)
            Text("Recall Boxes").font(book(26,bold:true)).fixedSize()
            Spacer()
            HStack(spacing:4) {
                ForEach(SectionName.allCases,id:\.self) { section in
                    Button { reset(); tab = section } label: {
                        HStack(spacing:5) {
                            Image(systemName:section.icon)
                            Text(section.rawValue)
                        }.font(.system(size:13,weight:.semibold))
                            .frame(height:32).padding(.horizontal,11)
                            .foregroundStyle(section == tab ? ink : cream)
                            .background(section == tab ? gold : .clear,in:RoundedRectangle(cornerRadius:6))
                            .contentShape(Rectangle())
                    }.buttonStyle(.plain)
                }
            }.disabled(editing || busy)
        }.frame(height:79)
    }

    func toolbar(_ deck: Deck,_ due: Int) -> some View {
        HStack(spacing:12) {
            Menu {
                ForEach(Array(catalog.decks.enumerated()),id:\.element.id) { i,d in
                    Button("\(d.name)  ·  \(d.due(day).count) due") {
                        reset()
                        data.index.wrappedValue = i
                    }
                }

            } label: {
                HStack(spacing:8) {
                    Image(systemName:"books.vertical.fill").foregroundStyle(gold)
                    Text(deck.name).font(book(18,bold:true)).lineLimit(1)
                }.frame(minHeight:30)
            }.menuStyle(.borderlessButton).menuIndicator(.visible).frame(maxWidth:235,alignment:.leading)
            Button { start(.deck) } label: { Label("New deck",systemImage:"folder.badge.plus") }
                .buttonStyle(DeskButton()).fixedSize()
            Spacer(minLength:0)
            Text("\(due) due today").font(.system(size:14,weight:.semibold)).foregroundStyle(gold).fixedSize()
            Button { start(.single) } label: { Label("Add cards",systemImage:"plus") }
                .buttonStyle(DeskButton(primary:true)).fixedSize()
        }.frame(height:70).disabled(editing || busy)
    }

    func flip() {
        guard flight == nil else { return }
        withAnimation(reduced ? nil : .easeInOut(duration:0.42)) { answer.toggle() }
        studyFocus = true
    }

    func rate(_ remembered: Bool) {
        guard answer, flight == nil, let card = catalog.deck?.due(day).first else { return }
        destination = card.rated(remembered,on:day).box
        flight = card
        data.wrappedValue.decks[catalog.index].rate(card.id,remembered,on:day)
        withAnimation(reduced ? nil : .easeInOut(duration:0.52),completionCriteria:.removed) {
            landed = true
        } completion: {
            answer = false
            landed = false
            flight = nil
            studyFocus = true
        }
    }

    var status: some View {
        VStack(spacing:16) {
            Image(systemName:failed ? "exclamationmark.triangle" : "books.vertical").font(.system(size:34)).foregroundStyle(forest)
            Text(failed ? "Couldn’t open your catalogue" : "Opening your catalogue…").font(book(24,bold:true))
            if failed {
                Text("Your saved decks haven’t been changed.").foregroundStyle(faded)
                Button("Try again") { Task { await library.load() } }.buttonStyle(DeskButton(primary:true,light:true))
            }
        }
    }

    func complete(_ deck: Deck) -> some View {
        let empty = deck.cards.isEmpty
        return VStack(spacing:14) {
            Image(systemName:empty ? "rectangle.stack" : "checkmark.seal").font(.system(size:36)).foregroundStyle(forest)
            Text(empty ? "Your deck is ready" : "All caught up").font(book(26,bold:true))
            if let next = deck.cards.map(\.due).min() {
                Text("Next review on \(Day.label(next,format:"MMMM d")).").foregroundStyle(faded)
                Button("See progress") { tab = .progress }.buttonStyle(DeskButton(primary:true,light:true))
            } else {
                Text("Add a question and answer, or paste a list of cards.").foregroundStyle(faded)
                Button("Add your first card") { start(.single) }.buttonStyle(DeskButton(primary:true,light:true))
            }
        }
    }

    func list(_ deck: Deck) -> some View {
        VStack(spacing:10) {
            HStack {
                Text("\(deck.cards.count) \(deck.cards.count == 1 ? "card" : "cards")").font(book(18,bold:true))
                Spacer()
                Text(library.message).font(.system(size:12)).foregroundStyle(faded)
                Button("Export CSV") { Task { await library.export(deck) } }.buttonStyle(DeskButton(light:true)).disabled(deck.cards.isEmpty)
            }
            Divider()
            if deck.cards.isEmpty { Spacer(); Text("Use Add cards to fill this deck.").foregroundStyle(faded); Spacer() }
            else {
                GeometryReader { available in
                    let height = available.size.height / max(1, floor(available.size.height / 51))
                    ScrollView {
                        LazyVStack(spacing:0) {
                            ForEach(deck.cards) { card in
                                HStack(spacing:12) {
                                    VStack(alignment:.leading,spacing:4) {
                                        Text(card.front).font(.system(size:14,weight:.semibold))
                                        Text(card.back).foregroundStyle(faded).font(.system(size:13))
                                    }.lineLimit(1)
                                    Spacer()
                                    if deleteID == card.id {
                                        Button("Keep") { deleteID = nil }
                                        Button("Delete card") {
                                            var updated = catalog
                                            updated.decks[updated.index].cards.removeAll { $0.id == card.id }
                                            updated.decks[updated.index].record(day)
                                            data.wrappedValue = updated
                                            deleteID = nil
                                        }.foregroundStyle(Color(0x9A3425))
                                    } else {
                                        Text("Box \(card.box)").fontWeight(.semibold)
                                        Text(card.due <= day ? "Due now" : Day.label(card.due)).foregroundStyle(faded).frame(width:62)
                                        Button {
                                            start(.single)
                                            data.front.wrappedValue = card.front
                                            data.back.wrappedValue = card.back
                                            data.editing.wrappedValue = card.id
                                        } label: { Image(systemName:"pencil").frame(width:26,height:26) }.accessibilityLabel("Edit card")
                                        Button { deleteID = card.id } label: { Image(systemName:"trash").frame(width:26,height:26) }.accessibilityLabel("Delete card")
                                    }
                                }.font(.system(size:13)).buttonStyle(.plain).padding(.trailing,8)
                                    .frame(height:height)
                                    .overlay(alignment:.bottom) { Divider() }
                            }
                        }.scrollTargetLayout()
                    }.scrollTargetBehavior(.viewAligned)
                }
            }
        }.padding(20)
    }
}
