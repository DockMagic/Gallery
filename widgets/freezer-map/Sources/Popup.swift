import SwiftUI
import DockMagicKit

struct FreezerMapPopup: View {
    let c: PopupContext
    @ObservedObject private var store = ColdStore.shared
    @Environment(\.accessibilityReduceMotion) var still
    @State private var drawer: UUID?
    @State private var search = ""
    @State private var reverse = false
    @State private var page = "Map"
    @State private var problem = ""
    @State private var confirm = false
    @State private var copied = ""
    @State private var forget: String?
    @State private var undoTake: TakenPortion?

    var display: Display { Display(store,c.isPreview,c.previewState,c.previewExample) }
    var book: Inventory { display.book }
    var today: Day { display.today }
    var selection: UUID? { c.previewExample == "Open drawer" ? book.drawers.first?.id : drawer }
    var currentPage: String { c.previewExample ?? page }
    var body: some View {
        VStack(spacing:12) {
            HStack(spacing:9) {
                Snow(color:.sea).frame(width:33,height:33)
                Text("Freezer Map").font(face(24,.heavy))
                Spacer()
                if display.phase == .ready && book.draft == nil {
                    if currentPage == "Quality limits" {
                        Button { start(EntryForm(.category)) } label: { Label("New category",systemImage:"plus") }.buttonStyle(IceButton(primary:true))
                    } else if currentPage != "Shopping list" && !book.drawers.isEmpty {
                        Button { page = "Quality limits" } label: { Label("Quality limits",systemImage:"flag") }.buttonStyle(IceButton())
                        Button { addFood() } label: { Label("Add item",systemImage:"plus") }.buttonStyle(IceButton(primary:true))
                    }
                }
            }.frame(height:36)
            if display.phase != .ready || (book.drawers.isEmpty && book.draft == nil) {
                welcome
            } else if let draft = book.draft {
                editor(draft)
            } else if currentPage == "Quality limits" {
                limits
            } else if currentPage == "Shopping list" {
                shopping
            } else {
                map
            }
            if !c.isPreview, let warning = store.warning {
                HStack {
                    Text(warning).foregroundStyle(Color.amber).font(face(12,.bold))
                    if store.canRetry {
                        Button("Retry") { store.flush() }.buttonStyle(IceButton(small:true))
                    }
                }
            }
        }
        .padding(18).frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.top)
        .background(Frost()).font(face(14)).foregroundStyle(Color.ink)
        .environment(\.colorScheme,.light).environment(\.locale,Locale(identifier:"en_US"))
        .task { if !c.isPreview { await store.load() } }
        .task(id:undoTake?.id) {
            guard let taken = undoTake else { return }
            do { try await Task.sleep(until:taken.expires,clock:.continuous) }
            catch { return }
            if undoTake?.id == taken.id { undoTake = nil }
        }
        .onDisappear { undoTake = nil }
    }

    var welcome: some View {
        let failed = display.phase == .failed
        let ready = display.phase == .ready
        return VStack(spacing:14) {
            ZStack(alignment:.bottom) {
                IceBin(foods:[],opening:0).frame(width:252,height:98)
                HStack { Eyelet(); Text(ready ? "Your freezer" : display.message).font(face(16,.bold)) }
                    .padding(.horizontal,15).frame(height:31).background(Paper()).rotationEffect(.degrees(-2)).padding(.bottom,12)
            }.padding(.bottom,4)
            Text(ready ? "Map your first drawer" : failed ? "Your map couldn’t be read" : "Opening your freezer").font(face(22,.bold))
            Text(ready ? "Name a drawer or basket, then add what’s inside." : failed ? "Your stored map is untouched. Try reading it again." : "Reading your saved drawers and paper tags…")
                .foregroundStyle(Color.slate)
            if ready {
                Button { start(EntryForm(.drawer)) } label: { Label("Add a drawer or basket",systemImage:"plus") }.buttonStyle(IceButton(primary:true))
            } else if failed {
                Button("Try again") { Task { await store.load() } }.buttonStyle(IceButton(primary:true))
            }
        }.frame(maxWidth:.infinity,maxHeight:.infinity)
            .background(.white.opacity(0.3),in:RoundedRectangle(cornerRadius:18))
    }

    func select(_ id: UUID?) {
        withAnimation(still ? nil : .easeInOut(duration:0.4)) { drawer = id }
    }
    var map: some View {
        let items = book.matching(search,drawer:selection,oldestFirst:!reverse)
        return HStack(spacing:16) {
            VStack(spacing:7) {
                HStack {
                    Button { select(nil) } label: {
                        HStack {
                            Image(systemName:"square.grid.2x2.fill")
                            Text("All items")
                            Spacer()
                            Text(String(book.items.count)).monospacedDigit()
                        }
                    }.buttonStyle(IceButton(primary:selection == nil))
                }.padding(.horizontal,4)
                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(spacing:8) {
                            ForEach(book.drawers) { bin in
                                BinRow(bin:bin,items:book.items.filter { $0.drawer == bin.id },selected:selection == bin.id,basket:book.basketMode == true) {
                                    let next = selection == bin.id ? nil : bin.id
                                    select(next)
                                    if next != nil {
                                        withAnimation(still ? nil : .easeInOut(duration:0.4)) { proxy.scrollTo(bin.id,anchor:.center) }
                                    }
                                } edit: { start(EntryForm(bin)) }
                                .id(bin.id)
                            }
                        }.padding(.horizontal,3).padding(.vertical,3)
                    }.scrollIndicators(.automatic)
                }
                Button { start(EntryForm(.drawer)) } label: {
                    Label("Add \(book.bin.lowercased())",systemImage:"plus").frame(maxWidth:.infinity)
                }.buttonStyle(IceButton()).padding(.horizontal,4)
            }.padding(7).frame(width:235)
                .background(RoundedRectangle(cornerRadius:16).fill(LinearGradient(colors:[Color(ice:0x517f9f),Color(ice:0x214464)],startPoint:.top,endPoint:.bottom))
                    .overlay(RoundedRectangle(cornerRadius:16).strokeBorder(Color.white.opacity(0.86),lineWidth:2)))
            VStack(spacing:8) {
                HStack(spacing:7) {
                    Image(systemName:"magnifyingglass").foregroundStyle(Color.slate)
                    TextField("Search items, categories or \(book.bin.lowercased())s",text:$search)
                        .frostText().onChange(of:search) { _,value in if !value.isEmpty && drawer != nil { select(nil) } }
                    if !search.isEmpty {
                        Button { search = "" } label: { Image(systemName:"xmark.circle.fill") }.buttonStyle(.plain).accessibilityLabel("Clear search")
                    }
                }.well()
                HStack {
                    Text(selection.map { book.drawerName($0) } ?? units(items.count,"item") + " frozen").lineLimit(1).font(face(15,.heavy))
                    Spacer(minLength:4)
                    Button { reverse.toggle() } label: {
                        Label(reverse ? "Newest first":"Oldest first",systemImage:"arrow.up.arrow.down")
                    }.buttonStyle(IceButton(small:true))
                }.padding(.horizontal,2)
                if items.isEmpty {
                    VStack(spacing:12) {
                        Snow(color:.sea).frame(width:52,height:52)
                        Text(search.isEmpty ? "Nothing frozen here yet" : "No matching tags").font(face(18,.bold))
                        if search.isEmpty {
                            Button("Add an item") { addFood() }.buttonStyle(IceButton(primary:true))
                        } else {
                            Button("Clear search") { search = ""; select(nil) }.buttonStyle(IceButton())
                        }
                    }.frame(maxWidth:.infinity,maxHeight:.infinity)
                } else {
                    ScrollView {
                        LazyVStack(spacing:9) {
                            ForEach(items) { item in tag(item) }
                        }.padding(.horizontal,3).padding(.top,2).padding(.bottom,6)
                    }.id((selection?.uuidString ?? "") + String(reverse) + search)
                }
                if let taken = c.isPreview ? display.previewTake : undoTake {
                    HStack {
                        Text(taken.message).font(face(13,.bold)).lineLimit(1).help(taken.message)
                        Spacer(minLength:4)
                        Button("Undo") {
                            guard undoTake?.id == taken.id else { return }
                            var next = store.state
                            if !next.undo(taken) || store.commit(next) { undoTake = nil }
                        }.buttonStyle(IceButton(small:true)).fixedSize()
                    }
                }
                HStack {
                    let n = book.shopping.count
                    Label(n == 0 ? "Nothing low" : "\(n) running low",systemImage:"cart.fill").font(face(13,.bold))
                    Spacer()
                    Button { page = "Shopping list"; copied = "" } label: { Label("Shopping list",systemImage:"list.bullet") }.buttonStyle(IceButton())
                }
            }
        }.frame(maxHeight:.infinity)
    }

    func tag(_ item: Frozen) -> some View {
        let flag = book.flagged(item,today:today)
        return HStack(spacing:6) {
            Button { start(EntryForm(item)) } label: {
                HStack(spacing:9) {
                    Eyelet()
                    VStack(alignment:.leading,spacing:4) {
                        HStack(spacing:5) {
                            Text(item.name).font(face(16,.heavy)).lineLimit(1)
                            Image(systemName:"pencil").font(face(11)).foregroundStyle(Color.slate)
                        }
                        Text(book.categoryName(item.category)+" · "+book.drawerName(item.drawer)).lineLimit(1).font(face(12)).foregroundStyle(Color.slate)
                        HStack(spacing:4) {
                            if flag { Image(systemName:"flag.fill") }
                            Text(item.frozen.relative(today)).lineLimit(1)
                            if flag { Text("· Quality check").lineLimit(1) }
                        }.foregroundStyle(flag ? Color.amber : .slate).font(face(12,flag ? .bold:.medium)).minimumScaleFactor(0.85)
                    }
                    Spacer(minLength:1)
                }.frame(maxHeight:.infinity).contentShape(Rectangle())
            }.buttonStyle(.plain).help("Edit or move \(item.name) · Frozen \(item.frozen.label)")
            VStack(spacing:6) {
                Text(units(item.portions,"portion")).font(face(12,.bold)).monospacedDigit()
                Button {
                    var next = store.state
                    if let taken = next.take(item.id), store.commit(next) { undoTake = taken }
                } label: { Label("Take 1",systemImage:"minus") }
                .buttonStyle(IceButton(primary:true,small:true)).accessibilityLabel("Take one portion of \(item.name)")
            }.frame(minWidth:80)
        }.padding(.horizontal,10).frame(height:77)
         .background(Paper()).overlay(alignment:.leading) {
             if flag { Capsule().fill(Color(ice:0xe67832)).frame(width:4,height:53) }
         }
    }

    func addFood() {
        var f = EntryForm(.item)
        f.drawer = selection ?? book.drawers.first?.id
        f.category = book.categories.first?.id
        f.frozen = today
        start(f)
    }
    func start(_ f: EntryForm) {
        var next = book
        next.draft = f
        if f.kind == .drawer {
            next.draft?.position = book.drawers.firstIndex { $0.id == f.editing } ?? book.drawers.count
            next.draft?.basket = book.basketMode == true
        }
        problem = ""
        confirm = false
        store.commit(next)
    }
    func binding<T>(_ path: WritableKeyPath<EntryForm,T>, _ f: EntryForm) -> Binding<T> {
        Binding(get:{ (book.draft ?? f)[keyPath:path] },set:{ value in
            var next = book
            next.draft?[keyPath:path] = value
            problem = ""
            store.commit(next)
        })
    }
    func finish(_ f: EntryForm, removing: Bool = false, cancel: Bool = false) {
        var next = book
        if cancel { next.draft = nil }
        else if let message = removing ? next.delete(f) : next.save(f,today:today) {
            problem = message
            confirm = false
            return
        }
        guard store.commit(next) else { return }
        if !cancel {
            undoTake = nil
            if f.kind == .item { drawer = f.drawer; search = "" }
            if f.kind == .drawer && removing { drawer = nil }
        }
        if f.kind == .category { page = "Quality limits" }
        problem = ""
        confirm = false
    }

    func caption(_ s: String) -> some View {
        Text(s).font(face(12,.bold)).foregroundStyle(Color.slate)
    }
    func editor(_ f: EntryForm) -> some View {
        let editing = f.editing != nil
        let noun = f.kind == .item ? "item" : f.kind == .drawer ? (f.basket ? "basket":"drawer") : "category"
        return VStack(spacing:12) {
            HStack {
                Eyelet()
                Text((editing ? "Edit ":"New ") + noun).font(face(19,.heavy))
                Spacer()
                if editing && !confirm {
                    Button("Delete") { confirm = true; problem = "" }.buttonStyle(IceButton(danger:true,small:true))
                }
            }.padding(.horizontal,14).frame(height:43).background(Paper())
            HStack(alignment:.center,spacing:20) {
                VStack(alignment:.leading,spacing:8) {
                    if f.kind == .drawer {
                        caption("Layout for the whole map")
                        HStack {
                            Button("Drawers") { binding(\.basket,f).wrappedValue = false }.buttonStyle(IceButton(primary:!f.basket))
                            Button("Baskets") { binding(\.basket,f).wrappedValue = true }.buttonStyle(IceButton(primary:f.basket))
                        }
                    }
                    caption(noun.capitalized + " name")
                    TextField("Name",text:binding(\.name,f)).frostText().well()
                    if f.kind == .drawer && !book.drawers.isEmpty {
                        caption("Position on the map")
                        Menu {
                            ForEach(0..<(book.drawers.count + (editing ? 0 : 1)),id:\.self) { i in
                                Button("Position \(i+1)") { binding(\.position,f).wrappedValue = i }
                            }
                        } label: { menuLabel("Position \(min(book.drawers.count,max(0,f.position ?? 0))+1)") }
                            .menuStyle(.borderlessButton).menuIndicator(.hidden).well()
                    }
                    if f.kind == .item {
                        caption("Portions")
                        TextField("Whole portions",text:binding(\.quantity,f)).frostText().well()
                        caption(book.bin)
                        Menu {
                            ForEach(book.drawers) { bin in
                                Button(bin.name) { binding(\.drawer,f).wrappedValue = bin.id }
                            }
                        } label: { menuLabel(book.drawerName(f.drawer)) }.menuStyle(.borderlessButton).menuIndicator(.hidden).well()
                        caption("Category")
                        Menu {
                            ForEach(book.categories) { group in
                                Button(group.name) { binding(\.category,f).wrappedValue = group.id }
                            }
                        } label: { menuLabel(book.categoryName(f.category)) }.menuStyle(.borderlessButton).menuIndicator(.hidden).well()
                    } else if f.kind == .category {
                        caption("Remind me after this many days")
                        TextField("Leave blank for no reminder",text:binding(\.limit,f)).frostText().well()
                        Text("Only for quality. Items stay on the map until you take or delete them.").font(face(13,.medium)).foregroundStyle(Color.slate)
                    }
                }.frame(maxWidth:.infinity)
                if f.kind == .item {
                    VStack(alignment:.leading,spacing:5) {
                        caption("Date frozen")
                        DatePage(chosen:binding(\.frozen,f),today:today)
                    }.frame(width:313)
                } else {
                    ZStack(alignment:.bottom) {
                        IceBin(foods:book.items.filter { f.kind == .category ? $0.category == f.editing : $0.drawer == f.editing },opening:1,basket:f.kind == .drawer ? f.basket : book.basketMode == true)
                        Text(clean(f.name).isEmpty ? noun.capitalized : clean(f.name)).lineLimit(1)
                            .padding(.horizontal,14).frame(height:28).background(Paper())
                            .rotationEffect(.degrees(-1.5)).padding(.horizontal,36).padding(.bottom,12)
                    }.frame(width:259,height:138)
                }
            }.padding(.horizontal,12).frame(maxHeight:.infinity)
            if !problem.isEmpty { Text(problem).font(face(13,.bold)).foregroundStyle(Color.amber) }
            HStack {
                if confirm {
                    Text("Delete this \(noun)? This can’t be undone.").font(face(13,.bold))
                    Spacer()
                    Button("Keep") { confirm = false }.buttonStyle(IceButton())
                    Button("Delete \(noun)") { finish(f,removing:true) }.buttonStyle(IceButton(danger:true))
                } else {
                    Spacer()
                    Button("Cancel") { finish(f,cancel:true) }.buttonStyle(IceButton())
                    Button(editing ? "Save changes" : "Add \(noun)") { finish(f) }.buttonStyle(IceButton(primary:true)).keyboardShortcut(.defaultAction)
                }
            }
        }
    }
    func menuLabel(_ text: String) -> some View {
        HStack {
            Text(text).font(face(14)).lineLimit(1)
            Spacer()
            Image(systemName:"chevron.down")
        }.foregroundStyle(Color.ink)
    }
    func back(_ title: String) -> some View {
        HStack {
            Button { page = "Map"; forget = nil } label: { Label("Map",systemImage:"chevron.left") }.buttonStyle(IceButton())
            Text(title).font(face(19,.heavy))
            Spacer()
        }
    }
    var limits: some View {
        VStack(alignment:.leading,spacing:10) {
            back("Quality limits")
            Text("Flag items older than your limit. These are quality reminders only.").font(face(14,.medium))
            ScrollView {
                LazyVStack(spacing:8) {
                    ForEach(book.categories) { group in
                        Button { start(EntryForm(group)) } label: {
                            HStack(spacing:10) {
                                Eyelet()
                                Text(group.name).font(face(15,.bold)).lineLimit(1)
                                Spacer()
                                Text(group.days.map { units($0,"day") } ?? "Off").foregroundStyle(Color.slate)
                                Image(systemName:"pencil")
                            }.padding(.horizontal,14).frame(height:44).background(Paper())
                        }.buttonStyle(.plain)
                    }
                }.padding(4)
            }
        }
    }
    var shopping: some View {
        VStack(alignment:.leading,spacing:12) {
            back("Shopping list")
            Text("One portion or less across the whole freezer. Matching names are combined.").font(face(13,.medium))
            if book.shopping.isEmpty {
                VStack(spacing:10) {
                    Snow(color:.sea).frame(width:54,height:54)
                    Text("Nothing running low").font(face(18,.bold))
                }.frame(maxWidth:.infinity,maxHeight:.infinity)
            } else {
                ScrollView {
                    LazyVStack(spacing:9) {
                        ForEach(book.shopping) { low in
                            HStack {
                                Eyelet()
                                Text(low.name).font(face(15,.bold)).lineLimit(1)
                                Spacer()
                                Text(low.detail).font(face(13)).foregroundStyle(Color.slate)
                                if low.count == 0 {
                                    if forget == low.id {
                                        Button("Keep") { forget = nil }.buttonStyle(IceButton(small:true))
                                        Button("Remove") {
                                            var next = book
                                            next.finished?.removeAll { keyFor($0) == low.id }
                                            if store.commit(next) { undoTake = nil; forget = nil; copied = "" }
                                        }.buttonStyle(IceButton(danger:true,small:true))
                                    } else {
                                        Button("Dismiss") { forget = low.id }.buttonStyle(IceButton(small:true))
                                    }
                                }
                            }.padding(.horizontal,13).frame(height:50).background(Paper())
                        }
                    }.padding(4)
                }
                HStack {
                    Text(copied)
                    Spacer()
                    Button {
                        Task {
                            do { try await DM.copy(book.copyText); copied = "Copied to clipboard" }
                            catch { copied = "Couldn’t copy. Try again." }
                        }
                    } label: { Label("Copy shopping list",systemImage:"doc.on.doc") }.buttonStyle(IceButton(primary:true))
                }
            }
        }
    }
}

