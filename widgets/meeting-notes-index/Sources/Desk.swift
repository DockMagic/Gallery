import SwiftUI
import DockMagicKit

struct Turn: ViewModifier, Animatable {
    var angle: Double
    var animatableData: Double {
        get { angle }
        set { angle = newValue }
    }
    func body(content: Content) -> some View {
        content.opacity(abs(angle) <= 90 ? 1 : 0)
            .rotation3DEffect(.degrees(angle),axis:(x:0,y:1,z:0),perspective:0.35)
    }
}

struct Desk: View {
    @ObservedObject var m: Tin
    @State var back: Bool
    @State private var query = ""
    @State private var divider = ""
    @State private var adding = false
    @State private var removing = false
    @State private var exportError = false
    @State private var wave = false
    @FocusState private var focus: String?
    @Environment(\.accessibilityReduceMotion) var reduced
    var list:[Note] { m.box.matches(query) }
    var selected:Note? { list.first { $0.id == m.box.top } }
    var position:Int { (list.firstIndex { $0.id == m.box.top } ?? 0)+1 }
    func browse(_ delta:Int) {
        focus = "deck"
        removing = false
        withAnimation(reduced ? nil : .easeOut(duration:0.25)) { m.box.step(delta,search:query) }
    }
    func go(_ tab:String) {
        query = ""
        back = false
        focus = "deck"
        m.box.tab = tab
        m.box.select(m.box.matches("").first)
    }
    func add() {
        query = ""
        back = false
        m.box.add()
        focus = "title"
    }
    func flip() {
        focus = "deck"
        withAnimation(reduced ? nil : .easeInOut(duration:0.42)) { back.toggle() }
    }
    var body: some View {
        VStack(spacing:0) {
            toolbar.frame(height:32).padding(.bottom,12)
            tabs.frame(height:30)
            ZStack {
                ForEach(0..<3) { i in
                    RoundedRectangle(cornerRadius:8).fill(cream.opacity(0.85))
                        .overlay(RoundedRectangle(cornerRadius:8).strokeBorder(ink.opacity(0.25)))
                        .padding(.horizontal,CGFloat(3-i)*4)
                        .offset(y:CGFloat(i-3)*2)
                        .rotation3DEffect(.degrees(wave ? -9 : 0),axis:(x:1,y:0,z:0),anchor:.bottom)
                        .animation(reduced ? nil : .easeOut(duration:0.14).delay(Double(i)*0.045),value:wave)
                }
                if let note = selected {
                    ZStack {
                        paper(note,false).modifier(Turn(angle:back ? 180 : 0)).allowsHitTesting(!back)
                        paper(note,true).modifier(Turn(angle:back ? 0 : -180)).allowsHitTesting(back)
                    }.id(note.id).transition(.asymmetric(insertion:.modifier(active:Turn(angle:86),identity:Turn(angle:0)).combined(with:.opacity),removal:.modifier(active:Turn(angle:-86),identity:Turn(angle:0)).combined(with:.opacity)))
                } else { empty }
                if !reduced {
                    ForEach(0..<3) { i in
                        RoundedRectangle(cornerRadius:8).fill(cream)
                            .overlay(alignment:.leading) { redLine.frame(width:1).padding(.leading,31) }
                            .rotation3DEffect(.degrees(wave ? Double(20+i*17) : 0),axis:(x:1,y:0,z:0),anchor:.bottom,perspective:0.12)
                            .opacity(wave ? 0.78 : 0)
                            .animation(.easeInOut(duration:0.12).delay(Double(i)*0.035),value:wave)
                            .allowsHitTesting(false)
                    }
                }
            }.compositingGroup().padding(.top,6).shadow(color:.black.opacity(0.16),radius:3,y:3)
            footer.frame(height:32).padding(.top,10)
        }.padding(16).background(enamel).foregroundStyle(cream)
        .buttonStyle(.plain).font(.system(size:13,weight:.medium))
        .focusable().focusEffectDisabled().focused($focus,equals:"deck")
        .onAppear { focus = "deck" }
        .onKeyPress(.leftArrow) { guard focus == "deck" || (focus == "search" && !query.isEmpty) else { return .ignored }; browse(-1); return .handled }
        .onKeyPress(.rightArrow) { guard focus == "deck" || (focus == "search" && !query.isEmpty) else { return .ignored }; browse(1); return .handled }
        .onChange(of:focus) { _,field in
            if let field, !["deck","search","divider"].contains(field) { query = "" }
        }
        .onChange(of:query) { _,q in
            removing = false
            if !q.trim.isEmpty {
                if let first = list.first { m.box.select(first) }
                wave = true
            }
        }
        .task(id:query) {
            guard wave else { return }
            do { try await Task.sleep(for:.milliseconds(180)); wave = false } catch {}
        }
    }
    var toolbar: some View {
        HStack(spacing:12) {
            Text("Index Cards").font(.system(size:20,weight:.bold,design:.serif))
                .onTapGesture { focus = "deck" }
            HStack {
                Image(systemName:"magnifyingglass")
                TextField("Search all cards",text:$query).textFieldStyle(.plain)
                    .focused($focus,equals:"search").onSubmit { focus = "deck" }
                if !query.isEmpty { Button { query = ""; focus = "deck" } label:{ Image(systemName:"xmark.circle.fill") }.help("Clear search") }
            }.padding(7).background(.black.opacity(0.22),in:RoundedRectangle(cornerRadius:8))
            Button(action:add) {
                Label("New card",systemImage:"plus").padding(.horizontal,10).frame(height:30)
                    .foregroundStyle(ink).background(gold,in:RoundedRectangle(cornerRadius:7))
            }.keyboardShortcut("n").disabled(!m.ready)
        }
    }
    var tabs: some View {
        HStack {
            if adding {
                TextField("Divider name",text:$divider).textFieldStyle(.plain).focused($focus,equals:"divider").onSubmit { create() }
                Button("Cancel") { adding = false; focus = "deck" }
                Button("Add tab") { create() }.foregroundStyle(gold).disabled(!valid)
            } else {
                ScrollViewReader { proxy in
                    ScrollView(.horizontal,showsIndicators:false) {
                        HStack(spacing:4) {
                            ForEach(m.box.tabs,id:\.self) { tab in
                                Button { go(tab) } label:{
                                    Text(tab).lineLimit(1).padding(.horizontal,14).frame(height:30)
                                        .background(tab == m.box.tab ? gold : Color(red:0.59,green:0.81,blue:0.77),in:UnevenRoundedRectangle(topLeadingRadius:8,topTrailingRadius:8))
                                        .foregroundStyle(ink)
                                }.id(tab)
                            }
                        }
                    }.onChange(of:m.box.tab,initial:true) { _,t in proxy.scrollTo(t) }
                }
                Button { divider = ""; adding = true; focus = "divider" } label:{ Label("Tab",systemImage:"plus").frame(height:26) }.disabled(!m.ready)
            }
        }.font(.system(size:13,weight:.semibold))
    }
    var valid:Bool { !divider.trim.isEmpty && divider.trim.count <= 28 && !m.box.tabs.contains { $0.lowercased()==divider.trim.lowercased() } }
    func create() {
        guard valid else { return }
        query = ""
        m.box.divide(divider)
        adding = false
        focus = "deck"
    }
    var rules: some View {
        VStack(spacing:0) {
            ForEach(0..<10) { _ in
                Color.clear.frame(height:26)
                Color.blue.opacity(0.24).frame(height:1)
            }
        }.frame(maxHeight:.infinity,alignment:.top).clipped()
    }
    var stock: some View {
        cream.overlay(alignment:.leading) { redLine.opacity(0.65).frame(width:1).padding(.leading,31) }
    }
    var empty: some View {
        VStack(spacing:10) {
            Image(systemName: !m.ready ? "archivebox" : query.trim.isEmpty ? "rectangle.stack.badge.plus" : "magnifyingglass").font(.system(size:29))
            Text(!m.ready ? (m.error ? "Couldn’t open the box" : "Opening your cards") : query.trim.isEmpty ? "A fresh stack" : "No matching cards")
                .font(.system(size:22,weight:.bold,design:.serif))
            if m.ready {
                if query.trim.isEmpty {
                    Button("Create your first card") { add() }.foregroundStyle(teal)
                } else { Button("Clear search") { query = "" } }
            } else if m.error { Button("Try again") { m.load() } }
        }.foregroundStyle(ink).frame(maxWidth:.infinity,maxHeight:.infinity)
        .background(stock.overlay(alignment:.bottom) { Color.blue.opacity(0.24).frame(height:1).padding(.bottom,26) })
        .clipShape(RoundedRectangle(cornerRadius:8))
    }
    func binding<T>(_ note:Note,_ path:WritableKeyPath<Note,T>) -> Binding<T> {
        Binding(get:{ (m.box.cards.first { $0.id == note.id } ?? note)[keyPath:path] },set:{ value in
            if let i = m.box.cards.firstIndex(where:{$0.id == note.id}) { m.box.cards[i][keyPath:path] = value }
        })
    }
    func paper(_ note:Note,_ reverse:Bool) -> some View {
        VStack(spacing:0) {
            HStack {
                if reverse { Text(note.name).lineLimit(1); Spacer() }
                else {
                    TextField("Card title",text:binding(note,\.title)).focused($focus,equals:"title")
                        .onSubmit { focus = "notes" }
                }
                Button(action:flip) {
                    Label(reverse ? "Notes" : "Actions · \(note.open) open",systemImage:"arrow.triangle.2.circlepath")
                        .font(.system(size:12,weight:.bold)).foregroundStyle(teal).frame(height:28)
                }
            }.font(.system(size:22,weight:.bold,design:.serif)).frame(height:51).padding(.leading,43).padding(.trailing,16)
            redLine.opacity(0.55).frame(height:1)
            ScrollView {
                VStack(alignment:.leading,spacing:0) {
                    if reverse {
                        ForEach(note.items) { item in row(note,item) }
                        Button {
                            let item = Item(text:"")
                            let items = binding(note,\.items)
                            items.wrappedValue.append(item)
                            focus = item.id.uuidString
                        } label:{ Label("Add action",systemImage:"plus.circle").foregroundStyle(teal).frame(height:32) }
                    } else {
                        TextField("Write notes here",text:binding(note,\.notes),axis:.vertical)
                            .lineSpacing(9).focused($focus,equals:"notes").padding(.vertical,5)
                    }
                }.frame(maxWidth:.infinity,alignment:.leading).padding(.leading,43).padding(.trailing,16)
                .background(alignment:.bottom) { Color.blue.opacity(0.24).frame(height:1) }
                .overlay(alignment:.bottom) { rules.frame(height:216).offset(y:216).allowsHitTesting(false) }
            }
        }.textFieldStyle(.plain).font(.system(size:15)).foregroundStyle(ink).tint(teal).environment(\.colorScheme,.light)
        .background(stock).clipShape(RoundedRectangle(cornerRadius:8))
    }
    func row(_ note:Note,_ item:Item) -> some View {
        let items = binding(note,\.items)
        let text = Binding(get:{items.wrappedValue.first{$0.id==item.id}?.text ?? ""},set:{ value in
            if let i = items.wrappedValue.firstIndex(where:{$0.id==item.id}) { items.wrappedValue[i].text = value }
        })
        return HStack {
            Button {
                if let i = items.wrappedValue.firstIndex(where:{$0.id==item.id}) { items.wrappedValue[i].done.toggle() }
            } label:{ Image(systemName:item.done ? "checkmark.square.fill":"square").frame(width:22,height:24) }.help("Toggle action")
            TextField("Action item",text:text,axis:.vertical).focused($focus,equals:item.id.uuidString).foregroundStyle(item.done ? teal : ink)
            Button { items.wrappedValue.removeAll{$0.id==item.id} } label:{ Image(systemName:"xmark").font(.system(size:11)).frame(width:22,height:24) }.help("Remove action")
        }.padding(.vertical,3).overlay(alignment:.bottom){ Color.blue.opacity(0.24).frame(height:1) }
    }
    @ViewBuilder var footer:some View {
        if m.ready && m.error { Button("Changes unsaved · Retry") { m.save() } }
        else if exportError { Button("Export didn’t finish · Dismiss") { exportError = false } }
        else if removing, let note = selected {
            HStack {
                Text("Delete this card?"); Spacer()
                Button("Cancel") { removing = false }
                Button("Delete") {
                    removing = false
                    m.box.cards.removeAll{$0.id==note.id}
                    m.box.select(list.first)
                }.foregroundStyle(gold)
            }
        } else if let note = selected {
            HStack(spacing:10) {
                Button { browse(-1) } label:{ Image(systemName:"chevron.left").frame(width:26,height:28) }.help("Previous card")
                Text("\(position) of \(list.count)").monospacedDigit()
                Button { browse(1) } label:{ Image(systemName:"chevron.right").frame(width:26,height:28) }.help("Next card")
                Spacer()
                Button(action:flip) { Label("Flip",systemImage:"arrow.left.and.right.righttriangle.left.righttriangle.right") }.keyboardShortcut("f",modifiers:[.command,.shift])
                Button {
                    Task {
                        do { _ = try await DM.saveFile(name:note.filename,data:Data(note.plain.utf8)) }
                        catch { exportError = true }
                    }
                } label:{ Label("Export",systemImage:"square.and.arrow.up") }
                Menu {
                    ForEach(m.box.tabs,id:\.self) { tab in
                        Button("Move to " + tab) {
                            binding(note,\.tab).wrappedValue = tab
                            m.box.tab = tab
                            query = ""
                        }.disabled(tab == note.tab)
                    }
                    Button("Delete card") { removing = true }
                } label:{ Image(systemName:"ellipsis.circle").frame(width:24,height:26) }.menuStyle(.borderlessButton).fixedSize()
            }
        } else { Text("Front for notes   ·   Back for actions").foregroundStyle(cream.opacity(0.85)) }
    }
}
