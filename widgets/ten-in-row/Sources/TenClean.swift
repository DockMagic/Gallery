import DockMagicKit
import SwiftUI

private let ivory = Color(red:1,green:0.945,blue:0.84)
private let gold = Color(red:0.91,green:0.73,blue:0.48)
private let red = Color(red:0.78,green:0.105,blue:0.075)
private let lacquer = LinearGradient(colors:[Color(red:0.19,green:0.095,blue:0.09),Color(white:0.058),Color(red:0.11,green:0.065,blue:0.063)],startPoint:.topLeading,endPoint:.bottomTrailing)

struct TenClean: DockWidget {
    let id = "ten-clean"
    let name = "Ten Clean"
    let symbol = "music.note"
    var tileWidth: TileWidth { .extraWide }
    var tileChrome: TileChrome { .fullBleed }
    var handlesGlyphTier: Bool { true }
    var popupSizing: PopupSizing {
        let size = CGSize(width:440,height:460)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    var previewStates: [PreviewState] { [.empty,.loading,.failed] }
    var previewExamples: [String] { ["Complete","Edit"] }
    func tile(_ c: TileContext) -> some View {
        Face(c:c,m:c.isPreview ? Practice.example(c.previewState,c.previewExample) : Practice.shared)
    }
    func popup(_ c: PopupContext) -> some View {
        Panel(m:c.isPreview ? Practice.example(c.previewState,c.previewExample) : Practice.shared)
    }
}

private struct Rail: View {
    let count: Int
    let goal: Int
    @Environment(\.accessibilityReduceMotion) var reduce
    var body: some View {
        GeometryReader { g in
            let w = g.size.width
            let h = g.size.height
            let step = min(w * 0.76 / CGFloat(goal),h * 0.81)
            let diameter = step * 0.95
            let tall = min(h,diameter * 1.28)
            let gap = w * 0.94 - step * CGFloat(goal)
            ZStack {
                Capsule().fill(LinearGradient(colors:[.brown,ivory,gold,.brown],startPoint:.top,endPoint:.bottom))
                    .frame(height:max(1,tall * 0.14))
                ForEach(0..<goal,id:\.self) { i in
                    let done = i < count
                    let colors: [Color] = done ? [.orange,Color(red:1,green:0.21,blue:0.13),red,Color(red:0.34,green:0.01,blue:0.01),red] : [Color(white:0.57),Color(white:0.31),Color(white:0.14),.black,Color(white:0.24)]
                    Ellipse().fill(RadialGradient(colors:colors,center:UnitPoint(x:0.37,y:0.24),startRadius:0,endRadius:tall*0.78))
                        .overlay(Ellipse().strokeBorder(ivory.opacity(0.32),lineWidth:min(0.8,step*0.09)))
                        .overlay(Ellipse().fill(.white.opacity(0.79)).frame(width:diameter*0.29,height:tall*0.115).rotationEffect(.degrees(-28)).offset(x:-diameter*0.15,y:-tall*0.28))
                        .frame(width:diameter,height:tall)
                        .position(x:w*0.03 + step*(CGFloat(i)+0.5) + (done ? 0 : gap),y:h/2)
                }
            }.frame(width:w,height:h)
            .animation(reduce ? nil : .spring(duration:0.32,bounce:count == 0 ? 0.12 : 0.31),value:count)
        }.accessibilityHidden(true)
    }
}

private struct Face: View {
    let c: TileContext
    @ObservedObject var m: Practice
    var body: some View {
        let h = c.size.height
        let full = c.tier == .full
        let tiny = c.tier == .glyph
        let p = m.book.active
        let goal = p?.target ?? 10
        let n = p?.score.on(m.day).clean ?? 0
        let message = m.failed ? "Read error" : !m.ready ? "Loading" : m.unsaved ? "Unsaved" : "Add passage"
        let box = RoundedRectangle(cornerRadius:min(13,h*0.21))
        VStack(spacing:0) {
            if let _ = p, !m.unsaved {
                if full { Text(n == goal ? "Complete" : "In a row").font(.system(size:max(10,h*0.165),weight:.semibold)).foregroundStyle(gold) }
                Text(tiny && c.edge != .bottom ? String(n) : "\(n)/\(goal)")
                    .font(.system(size:max(13,h*(full ? 0.36 : 0.47)),weight:.bold,design:.rounded)).monospacedDigit()
            } else {
                if full { Text("Ten Clean").font(.system(size:max(11,h*0.2),weight:.bold,design:.serif)) }
                Text(!full && c.edge != .bottom ? (m.failed || m.unsaved ? "Error" : m.ready ? "Add" : "Wait") : message)
                    .font(.system(size:min(14,max(10,h*0.2)),weight:.medium)).foregroundStyle(gold)
            }
            Rail(count:n,goal:goal).frame(height:h*(full ? 0.23 : 0.31)).padding(.top,h*0.025)
        }.lineLimit(1).minimumScaleFactor(0.75).foregroundStyle(ivory)
        .padding(.horizontal,4).frame(width:c.size.width,height:h)
        .background(lacquer,in:box)
        .overlay(box.fill(.white.opacity(c.isHovered ? 0.1 : 0)))
        .overlay(box.strokeBorder(c.isPopupOpen ? Color.orange : gold.opacity(c.isHovered ? 1 : 0.48),lineWidth:c.isPopupOpen ? 2 : 1))
        .scaleEffect(c.isPressed ? 0.9 : 1)
        .tileValue(p == nil || m.unsaved ? message : "\(n) of \(goal) in a row")
    }
}

private struct Panel: View {
    @ObservedObject var m: Practice
    var draft: Draft { m.book.draft ?? Draft() }
    func field<T>(_ key: WritableKeyPath<Draft,T>) -> Binding<T> {
        Binding(get:{draft[keyPath:key]},set:{ value in
            var d = draft
            d[keyPath:key] = value
            m.change { b,_ in b.draft = d }
        })
    }
    var body: some View {
        VStack(spacing:14) {
            HStack {
                Image(systemName:"music.note").foregroundStyle(gold)
                Text("Ten Clean").font(.system(size:23,weight:.bold,design:.serif))
                Spacer()
                if m.ready && m.book.draft == nil && m.book.active != nil {
                    Button { m.change { b,_ in b.draft = Draft() } } label: {
                        Label("Add passage",systemImage:"plus").foregroundStyle(gold).padding(6)
                    }
                }
            }
            if m.unsaved {
                Button("Changes unsaved · Retry saving") { m.save() }.foregroundStyle(gold)
            }
            if !m.ready {
                Spacer()
                Text(m.failed ? "Couldn’t read your passages." : "Loading passages")
                Rail(count:0,goal:10).frame(height:40)
                if m.failed { Button("Try again") { m.load() }.buttonStyle(.bordered) }
                Spacer()
            } else if m.book.draft != nil || m.book.active == nil {
                editor
            } else if let p = m.book.active {
                practice(p)
            }
        }.buttonStyle(.plain).foregroundStyle(ivory).font(.system(size:14,weight:.medium))
        .padding(20).frame(maxWidth:.infinity,maxHeight:.infinity).background(lacquer).environment(\.colorScheme,.dark)
        .onAppear { m.day = Score.key() }
    }
    var editor: some View {
        VStack(alignment:.leading,spacing:13) {
            Rail(count:0,goal:draft.target).frame(height:44)
            Text(draft.editing != nil ? "Edit passage" : m.book.active == nil ? "Add your first passage" : "New passage").font(.title2.bold())
            Text("Passage name").foregroundStyle(gold)
            TextField("Piece or section",text:field(\.name))
            Text("Bar numbers (optional)").foregroundStyle(gold)
            TextField("Single bar or range",text:field(\.bars))
            HStack {
                Text("Target · \(draft.target) in a row")
                Spacer()
                ForEach([-1,1],id:\.self) { delta in
                    let next = draft.target + delta
                    let allowed = (3...20).contains(next)
                    Button {
                        field(\.target).wrappedValue = Passage.limit(next)
                    } label: {
                        Image(systemName:delta < 0 ? "minus" : "plus")
                            .frame(width:40,height:32).background(.white.opacity(0.12),in:Capsule())
                    }.accessibilityLabel(delta < 0 ? "Decrease target" : "Increase target")
                    .disabled(!allowed).opacity(allowed ? 1 : 0.4)
                }
            }
            Spacer()
            HStack {
                if m.book.active != nil {
                    Button("Cancel") { m.change { b,_ in b.draft = nil } }.padding(10)
                }
                Spacer()
                Button { m.change { b,_ in b.commit() } } label: {
                    Text(draft.editing == nil ? "Add passage" : "Save changes").bold().padding(.horizontal,24).frame(height:40).background(red,in:Capsule())
                }.disabled(!draft.valid).opacity(draft.valid ? 1 : 0.8).keyboardShortcut(.defaultAction)
            }
        }.textFieldStyle(.roundedBorder).controlSize(.large)
    }
    @ViewBuilder func practice(_ p: Passage) -> some View {
        let s = p.score.on(m.day)
        let done = s.clean >= p.target
        HStack {
            Button { m.change { b,_ in b.draft = Draft(editing:p.id,name:p.name,bars:p.bars,target:p.target) } } label: {
                HStack {
                    Text(p.title).lineLimit(1).truncationMode(.middle).font(.system(size:18,weight:.semibold))
                    Image(systemName:"pencil").foregroundStyle(gold)
                }.frame(minHeight:28)
            }.help("Edit passage and target")
            Spacer()
            Text("\(s.clean)/\(p.target)").font(.system(size:28,weight:.bold,design:.rounded)).fixedSize()
            Text(done ? "Complete" : "in a row").foregroundStyle(gold).fixedSize()
        }
        Rail(count:s.clean,goal:p.target).frame(height:48).id(p.id)
        HStack(spacing:10) {
            if done {
                Button { m.change { b,d in b.update { $0.again(d) } } } label: {
                    Text("Practice again").frame(maxWidth:.infinity,minHeight:44).background(red,in:Capsule())
                }
            } else if s.attempts == Int.max {
                Text("Daily attempt limit reached")
            } else {
                ForEach([true,false],id:\.self) { yes in
                    Button { m.change { b,d in b.update { $0.mark(yes,day:d) } } } label: {
                        Label(yes ? "Yes" : "No",systemImage:yes ? "checkmark" : "xmark")
                            .frame(maxWidth:.infinity,minHeight:44)
                            .background(yes ? red : Color(white:0.16),in:Capsule())
                            .overlay(Capsule().strokeBorder(ivory.opacity(0.22)))
                    }
                }
            }
            Button { m.change { b,d in b.update { $0.undo(d) } } } label: {
                Label("Undo",systemImage:"arrow.uturn.backward").padding(8)
            }.disabled(p.backup?.day != m.day).opacity(p.backup?.day == m.day ? 1 : 0.45).keyboardShortcut("z")
        }.font(.system(size:15,weight:.semibold))
        HStack {
            Text("Attempts").bold()
            Spacer()
            Text("Today").frame(width:78)
            Text("Last time").frame(width:78)
        }.foregroundStyle(gold).font(.system(size:13)).padding(.horizontal,8).padding(.top,6)
        ScrollView {
            LazyVStack(spacing:4) {
                ForEach(m.book.passages) { item in
                    let stats = item.score.on(m.day)
                    let chosen = item.id == p.id
                    Button { m.change { b,_ in b.selected = item.id } } label: {
                        HStack {
                            Image(systemName:chosen ? "checkmark.circle.fill" : "circle").foregroundStyle(chosen ? gold : ivory.opacity(0.45))
                            Text(item.title).lineLimit(1).truncationMode(.middle)
                            Spacer(minLength:0)
                            Text(String(stats.attempts)).frame(width:78)
                            Text(stats.previous.map { String($0) } ?? "—").frame(width:78)
                        }.monospacedDigit().padding(8).frame(minHeight:40)
                        .background(chosen ? red.opacity(0.3) : .white.opacity(0.04),in:RoundedRectangle(cornerRadius:9))
                    }.help(item.title)
                }
            }
        }
        Text("Last time is the previous day you practiced each passage.").font(.system(size:12)).foregroundStyle(ivory.opacity(0.75))
    }
}
