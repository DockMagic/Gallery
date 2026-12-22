import SwiftUI
import DockMagicKit

struct WallPopup: View {
    let c: PopupContext
    @ObservedObject private var store = WallStore.shared
    @State private var selected: UUID?
    @State private var editing = false
    @State private var linking = false
    @State private var bin = false
    @State private var confirm = false
    @State private var list = false
    @State private var query = ""
    @State private var rename: UUID?
    @State private var name = ""
    @State private var pull: Pull?
    @FocusState private var naming: Bool
    @Environment(\.accessibilityReduceMotion) var reduce

    var wall: Wall {
        c.isPreview ? (c.previewState == .empty ? Wall() : Wall.sample) : store.wall
    }
    var phase: WallPhase {
        c.isPreview ? (c.previewState == .loading ? .loading : c.previewState == .failed ? .failed : .ready) : store.phase
    }
    var showBin: Bool { bin || c.previewExample == "Bin" }
    var search: String { c.previewExample == "Search" ? "lake" : query }
    var browsing: Bool { showBin || list || !search.isEmpty }
    var choice: Memo? {
        if c.previewExample == "Editing" { return wall.board.visible.first }
        return wall.board.visible.first { $0.id == selected }
    }
    func clear() {
        selected = nil
        editing = false
        linking = false
        rename = nil
        confirm = false
        pull = nil
    }
    func home() {
        clear()
        bin = false
        list = false
        query = ""
    }
    func add() {
        home()
        let id = UUID()
        store.update { $0.board.add(id) }
        selected = id
        editing = true
    }
    func open(_ id: UUID, board: Int) {
        if linking,let source = selected,board == wall.current {
            if source != id { store.update { $0.board.toggleLink(source,id) } }
            linking = false
            query = ""
            list = false
            return
        }
        home()
        store.update {
            $0.current = board
            $0.board.raise(id)
        }
        selected = id
        editing = true
    }
    func startName(_ b: Board) {
        name = b.name
        rename = b.id
    }

    var body: some View {
        VStack(spacing:0) {
            header.disabled(phase != .ready)
            if phase == .ready {
                tabs
            }
            ZStack {
                Cork()
                if phase != .ready || (!browsing && wall.board.visible.isEmpty) {
                    welcome
                } else if browsing {
                    results
                } else {
                    GeometryReader { g in surface(BoardSpace(size:g.size)) }
                }
            }
            .clipShape(RoundedRectangle(cornerRadius:9))
            .overlay(RoundedRectangle(cornerRadius:9).strokeBorder(.white.opacity(0.21)))
            .padding(.horizontal,10)
            footer.frame(height:48).padding(.horizontal,17)
        }
        .buttonStyle(.plain)
        .foregroundStyle(Color.cream)
        .font(.system(size:13,weight:.medium,design:.rounded))
        .frame(maxWidth:.infinity,maxHeight:.infinity)
        .background(LinearGradient(colors:[Color(rgb:0x40352e),.walnut,.walnut],startPoint:.top,endPoint:.bottom))
    }

    var header: some View {
        HStack(spacing:12) {
            NoteStack()
            Text("Sticky Wall").font(.system(size:21,weight:.bold,design:.rounded))
            Spacer()
            HStack(spacing:7) {
                Image(systemName:"magnifyingglass")
                TextField("",text:Binding(get:{ search },set:{ query = $0 }),prompt:Text(showBin ? "Search bin" : list ? "Search board" : "Search all boards").foregroundColor(.cream.opacity(0.7)))
                    .textFieldStyle(.plain)
                    .onChange(of:query) { _,_ in
                        if !linking && !query.isEmpty { clear() }
                        if linking { list = true }
                    }
                if !search.isEmpty { icon("xmark.circle.fill","Clear search") { query = "" } }
            }
            .padding(.horizontal,10).frame(width:c.size.width*0.31,height:33)
            .background(.black.opacity(0.23),in:RoundedRectangle(cornerRadius:10))
            .overlay(RoundedRectangle(cornerRadius:10).strokeBorder(.white.opacity(0.16)))
            Button(action:add) {
                Label("New note",systemImage:"plus").fontWeight(.bold)
                    .foregroundStyle(Color.ink).padding(.horizontal,14).frame(height:33)
                    .background(Color.butter,in:RoundedRectangle(cornerRadius:10))
            }
            .keyboardShortcut("n")
            .help("New note on \(wall.board.name)")
        }.padding(.horizontal,18).frame(height:59)
    }

    var tabs: some View {
        HStack(spacing:7) {
            ScrollViewReader { reader in
                ScrollView(.horizontal,showsIndicators:false) {
                    HStack(spacing:6) {
                        ForEach(wall.boards.indices,id:\.self) { i in
                            tab(i).id(i)
                        }
                    }
                }
                .onChange(of:wall.current,initial:true) { _,i in reader.scrollTo(i,anchor:.center) }
            }
            Button {
                home()
                store.update { $0.newBoard() }
                startName(store.wall.board)
            } label: { Label("Board",systemImage:"plus").frame(height:28) }
            .help("Add a board")
            Divider().frame(height:16).padding(.horizontal,5)
            Button {
                let wasBin = bin
                home()
                bin = !wasBin
            } label: {
                Label(wall.binCount > 0 ? "Bin  \(wall.binCount)" : "Bin",systemImage:"trash")
                    .padding(.horizontal,9).frame(height:28)
                    .background(showBin ? .white.opacity(0.18):.clear,in:RoundedRectangle(cornerRadius:7))
            }
        }
        .padding(.horizontal,16).padding(.bottom,9)
    }

    func tab(_ i: Int) -> some View {
        let b = wall.boards[i]
        let active = wall.current == i && !showBin
        return HStack(spacing:3) {
            if b.id == rename {
                TextField("Board name",text:$name)
                    .textFieldStyle(.plain).focused($naming)
                    .frame(width:120)
                    .onAppear { naming = true }
                    .onChange(of:name) { _,value in
                        if value.count > 60 { name = String(value.prefix(60)) }
                        let clean = value.trimmingCharacters(in:.whitespacesAndNewlines)
                        if !clean.isEmpty { store.update { $0.boards[i].name = String(clean.prefix(60)) } }
                    }
                    .onSubmit { rename = nil }
                icon("checkmark","Done naming board") { rename = nil }
            } else {
                Button {
                    home()
                    store.update { $0.current = i }
                } label: {
                    Text(b.name).lineLimit(1).frame(maxWidth:146).frame(height:28)
                }.help(b.name)
                if active {
                    icon("pencil","Rename board") { clear(); startName(b) }
                }
            }
        }
        .padding(.leading,11).padding(.trailing,active ? 4:11).frame(height:28)
        .foregroundStyle(active ? Color.ink:.cream)
        .background(active ? Color.cream:.white.opacity(0.085),in:RoundedRectangle(cornerRadius:8))
    }

    var welcome: some View {
        let failed = phase == .failed
        let loading = phase == .loading
        return Button {
            if failed { Task { await store.load() } } else if !loading { add() }
        } label: {
            ZStack {
                Sheet(paper:.rose).rotationEffect(.degrees(-8)).offset(x:-10,y:3)
                Sheet(paper:.sky).rotationEffect(.degrees(6)).offset(x:8,y:2)
                Sheet(paper:.lemon)
                VStack(spacing:10) {
                    Image(systemName:failed ? "arrow.clockwise" : loading ? "hourglass":"square.and.pencil")
                        .font(.system(size:26,weight:.medium))
                    Text(failed ? "Couldn’t open boards" : loading ? "Opening your boards" : "Your first note")
                        .font(.custom("Noteworthy-Bold",size:21))
                    Text(failed ? "Click to try again" : loading ? "Reading saved notes" : "Click here to start writing")
                        .font(.system(size:14,weight:.medium,design:.rounded))
                }.foregroundStyle(Color.ink)
                PushPin(size:21).offset(y:-82)
            }
            .frame(width:254,height:187)
            .rotationEffect(.degrees(-3))
            .shadow(color:.black.opacity(0.2),radius:5,y:6)
        }.allowsHitTesting(!loading)
    }

    func surface(_ space: BoardSpace) -> some View {
        let board = wall.board
        let chosen = choice?.id
        let poses = board.visible.map { Placement($0,space,pull,reduce) }
        let centers = Dictionary(uniqueKeysWithValues: poses.map { ($0.id,$0.center) })
        var connections: [UUID:[CGPoint]] = [:]
        for link in board.links {
            if let start = centers[link.a], let end = centers[link.b] {
                connections[link.a,default:[]].append(end)
                connections[link.b,default:[]].append(start)
            }
        }
        return ZStack(alignment:.topLeading) {
            Color.clear.contentShape(Rectangle()).onTapGesture { clear() }
            Strings(links:board.links,placements:poses,space:space)
            ForEach(poses) { pose in
                let id = pose.id
                let active = chosen == id
                let others = connections[id] ?? []
                PaperView(pose:pose,space:space,others:others,active:active,
                          editing:active && (editing || c.previewExample == "Editing"),linking:linking,lifted:pull?.id == id && !reduce,
                          text:Binding(get:{ pose.note.text },set:{ value in
                              store.update { $0.board.change(id) { $0.text = value } }
                          }))
                    .onTapGesture {
                        if !(active && editing) { open(id,board:wall.current) }
                    }
                    .simultaneousGesture(DragGesture(minimumDistance:3,coordinateSpace:.named("wall"))
                        .onChanged { event in
                            if pull == nil {
                                if active && editing && event.startLocation.y > pose.center.y-space.height/2+24 && event.startLocation.y < pose.center.y+space.height/2-18 { return }
                                editing = false
                                linking = false
                                selected = id
                                store.update { $0.board.raise(id) }
                            }
                            if pull == nil || pull?.id == id { pull = Pull(id,delta:event.translation,velocity:event.velocity.width) }
                        }
                        .onEnded { event in
                            guard pull?.id == id else { return }
                            store.update { $0.board.change(id) { space.move(&$0,by:event.translation) } }
                            pull = nil
                        })
            }
        }.coordinateSpace(name:"wall")
    }

    var results: some View {
        let entries = wall.results(search,inBin:showBin,currentOnly:list)
        return VStack(alignment:.leading,spacing:10) {
            HStack {
                Text(showBin ? "Bin" : list ? "Board notes" : "Search results").font(.headline)
                Text("\(entries.count)").foregroundStyle(Color.butter)
                Spacer()
                if showBin && wall.binCount > 0 {
                    Button(confirm ? "Permanently delete all?" : "Empty bin") {
                        if confirm { store.update { $0.emptyBin() }; confirm = false }
                        else { confirm = true }
                    }.foregroundStyle(Color(rgb:0xffaba1))
                    if confirm { Button("Cancel") { confirm = false } }
                }
                icon("xmark","Back to board") { home() }
            }
            if entries.isEmpty {
                VStack(spacing:10) {
                    Image(systemName:showBin ? "trash" : "magnifyingglass").font(.title)
                    Text(showBin && query.isEmpty ? "Deleted notes will appear here." : "No matching notes")
                }.frame(maxWidth:.infinity).frame(height:130)
            } else {
                ScrollView {
                    LazyVStack(spacing:7) {
                        ForEach(entries,id:\.1.id) { i,n in
                            Button {
                                if showBin {
                                    home()
                                    store.update { $0.restore(n.id,to:i) }
                                    selected = n.id
                                } else {
                                    open(n.id,board:i)
                                }
                            } label: {
                                HStack(spacing:12) {
                                    Sheet(paper:n.color,fold:5).frame(width:26,height:26).rotationEffect(.degrees(-4))
                                    VStack(alignment:.leading,spacing:3) {
                                        Text(n.snippet).lineLimit(1).font(.system(size:15,weight:.semibold))
                                        Text(wall.boards[i].name).lineLimit(1).foregroundStyle(Color.cream.opacity(0.76))
                                    }
                                    Spacer()
                                    if n.pin != nil { Image(systemName:"pin.fill") }
                                    if showBin { Label("Restore",systemImage:"arrow.uturn.backward").foregroundStyle(Color.butter) }
                                    else { Image(systemName:"chevron.right") }
                                }.padding(11).background(.white.opacity(0.08),in:RoundedRectangle(cornerRadius:8))
                            }
                        }
                    }
                }.frame(height:min(CGFloat(entries.count)*68, c.size.height-260))
            }
        }.padding(16).background(Color.walnut,in:RoundedRectangle(cornerRadius:12))
            .padding(24).shadow(color:.black.opacity(0.28),radius:7,y:4)
            .frame(maxHeight:.infinity,alignment:.top)
    }

    @ViewBuilder var footer: some View {
        if phase != .ready {
            Text(phase == .failed ? "Saved boards have been left untouched." : "Sticky Wall").foregroundStyle(Color.cream.opacity(0.84))
        } else if store.saveIssue && !c.isPreview {
            HStack {
                Text("Changes unsaved. Check storage or empty the bin.")
                Spacer()
                Button("Retry save") { store.save() }.foregroundStyle(Color.butter)
            }
        } else if browsing {
            Text(showBin ? "Restore a note to its original board." : linking ? "Choose a second note to add or remove a string." : "Choose a note to bring it to the front.")
        } else {
            let count = wall.board.visible.count
            HStack(spacing:13) {
                Button {
                    if !linking { clear() }
                    list = true
                } label: { Label("\(count) \(count == 1 ? "note":"notes")",systemImage:"square.stack.3d.up").frame(height:28) }
                    .help("Find a note in the stack")
                Spacer(minLength:0)
                if linking {
                    Text("Click another note to add or remove a string.").foregroundStyle(Color.butter)
                    Spacer(minLength:0)
                    Button("Cancel") { linking = false }
                } else if let note = choice {
                    HStack(spacing:3) {
                        ForEach(Paper.allCases,id:\.self) { p in
                            Button { store.update { $0.board.change(note.id) { $0.color = p } } } label: {
                                Circle().fill(p.base).frame(width:19,height:19)
                                    .overlay { if p == note.color { Image(systemName:"checkmark").foregroundStyle(Color.ink).bold() } }
                                    .frame(width:24,height:28).contentShape(Rectangle())
                            }.help(p.rawValue.capitalized).accessibilityLabel(p.rawValue.capitalized)
                        }
                    }
                    Divider().frame(height:18)
                    Button { store.update { $0.board.togglePin(note.id) } } label: {
                        Label(note.pin == nil ? "Pin" : "Unpin",systemImage:note.pin == nil ? "pin" : "pin.fill")
                    }
                    Button { editing = false; linking = true } label: {
                        Label("String",systemImage:"point.topleft.down.to.point.bottomright.curvepath")
                    }.disabled(count < 2).help(count < 2 ? "Add another note first" : "Connect or disconnect two notes")
                    icon("trash","Move to bin") {
                        store.update { $0.board.change(note.id) { $0.discarded = true } }
                        clear()
                    }
                    Button("Done") { clear() }.foregroundStyle(Color.butter)
                } else if count > 0 {
                    Label("Drag to move",systemImage:"hand.draw")
                    Divider().frame(height:14)
                    Label("Click to edit",systemImage:"pencil")
                } else {
                    Text("Pick a paper colour after adding a note.")
                }
            }
        }
    }

    func icon(_ symbol: String,_ title: String, action: @escaping () -> Void) -> some View {
        Button(action:action) {
            Image(systemName:symbol).frame(width:24,height:25).contentShape(Rectangle())
        }.help(title).accessibilityLabel(title)
    }
}
