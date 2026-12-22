import SwiftUI
import DockMagicKit

struct Water: View {
    var body: some View {
        ZStack {
            LinearGradient(colors:[foam,Color(red:0.71,green:0.91,blue:1),blue],startPoint:.top,endPoint:.bottom)
            Canvas { ctx,size in
                for i in 0..<3 {
                    var wave = Path()
                    let y = 368 + CGFloat(i)*27
                    wave.move(to:CGPoint(x:0,y:y))
                    wave.addCurve(to:CGPoint(x:456,y:y-8),control1:CGPoint(x:148,y:y+(i == 1 ? -82 : 98)),control2:CGPoint(x:340,y:y+(i == 1 ? 118 : -80)))
                    wave.addLine(to:CGPoint(x:456,y:472))
                    wave.addLine(to:CGPoint(x:0,y:472))
                    wave.closeSubpath()
                    ctx.fill(wave,with:.color([.white.opacity(0.23),.mint.opacity(0.25),deep.opacity(0.17)][i]))
                }
                for (x,y,r) in [(13,214,4),(24,194,6),(432,259,7),(441,237,3),(420,153,3),(36,346,6),(18,369,3)] {
                    ctx.stroke(Path(ellipseIn:CGRect(x:x,y:y,width:2*r,height:2*r)),with:.color(.white.opacity(0.72)),lineWidth:1.5)
                }
            }
        }
    }
}

struct Pool: View {
    let c: PopupContext
    @ObservedObject var book = Notebook.shared
    @State var tab = Place.bubbles
    @State var selection: Thought?
    @State var page = 0
    @State var launched: UUID?
    @FocusState var typing: Bool
    var journal: Journal { c.isPreview ? (c.previewState == .empty || phase != .ready ? Journal() : .sample) : book.journal }
    var active: Place { Place(rawValue:c.previewExample ?? "") ?? tab }
    var phase: Phase { c.isPreview ? (c.previewState == .loading ? .loading : c.previewState == .failed ? .failed : .ready) : book.phase }
    var entries: [Thought] { journal.items.filter { $0.place == active } }
    var pages: Int { max(1,(entries.count+5)/6) }
    var index: Int { min(page,pages-1) }
    func submit() {
        guard !journal.draft.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty else { return }
        book.update { $0.add() }
        launched = journal.items.first?.id
        tab = .bubbles
        page = 0
        selection = nil
        typing = true
    }
    func route(_ entry: Thought,_ place: Place?) {
        book.update { $0.move(entry.id,to:place) }
        selection = nil
        launched = nil
        page = index
        typing = true
    }
    var body: some View {
        VStack(spacing:0) {
            HStack {
                Cluster().frame(width:32,height:32)
                Text("Brain Dump").font(.system(size:23,weight:.bold,design:.rounded))
                Spacer()
                if !book.warning.isEmpty {
                    Button(book.warning) { book.save() }.font(.system(size:12)).buttonStyle(.plain)
                } else if active == .bubbles && pages > 1 {
                    Button { page = index-1; selection = nil } label: { Image(systemName:"chevron.left").frame(width:26,height:26) }.disabled(index == 0).accessibilityLabel("Previous page")
                    Text("\(index+1) of \(pages)").monospacedDigit()
                    Button { page = index+1; selection = nil } label: { Image(systemName:"chevron.right").frame(width:26,height:26) }.disabled(index == pages-1).accessibilityLabel("Next page")
                }
            }.buttonStyle(.plain).frame(height:36)
            HStack(spacing:4) {
                ForEach(Place.allCases,id:\.self) { place in
                    Button {
                        tab = place
                        selection = nil
                        page = 0
                        launched = nil
                    } label: {
                        Text(phase == .ready ? "\(place.rawValue)  \(journal.items.filter { $0.place == place }.count)" : place.rawValue)
                            .frame(maxWidth:.infinity).frame(height:31)
                            .foregroundStyle(active == place ? .white : ink)
                            .background(active == place ? deep : .clear,in:Capsule())
                    }.buttonStyle(.plain)
                }
            }.padding(3).background(.white.opacity(0.57),in:Capsule()).padding(.top,10)
            content.frame(width:424,height:280).padding(.vertical,10)
            HStack(spacing:8) {
                TextField("What’s on your mind?",text:Binding(get:{ journal.draft },set:{ value in book.update { $0.draft = value } }))
                    .font(.system(size:16)).textFieldStyle(.plain).focused($typing).onSubmit(submit)
                Button(action:submit) {
                    Image(systemName:"arrow.up").font(.system(size:17,weight:.bold)).foregroundStyle(.white)
                        .frame(width:34,height:34).background(deep,in:Circle())
                }.buttonStyle(.plain).accessibilityLabel("Add bubble")
            }.padding(.leading,17).padding(.trailing,7).frame(height:48)
            .background(.white,in:Capsule()).shadow(color:deep.opacity(0.19),radius:5,y:3)
            .disabled(phase != .ready)
        }.font(.system(size:14,weight:.semibold,design:.rounded)).foregroundStyle(ink)
        .padding(.horizontal,16).frame(width:456,height:472).background(Water())
        .environment(\.colorScheme,.light).tint(deep)
        .onAppear { typing = true }
        .onChange(of:phase) { _,value in if value == .ready { typing = true } }
        .onChange(of:c.isKey) { _,key in if key { typing = true } }
    }
    @ViewBuilder var content: some View {
        if phase != .ready {
            VStack(spacing:12) {
                Cluster().frame(width:78,height:78)
                if phase == .failed {
                    Text("Couldn’t open your thoughts")
                    Button("Try again") { Task { await book.load() } }
                } else { Text("Loading your thoughts") }
            }
        } else if let entry = c.previewExample == "Selected" ? entries.first : selection {
            VStack(spacing:15) {
                HStack {
                    Text(entry.place == .tasks ? "Task" : "Thought").foregroundStyle(deep)
                    Spacer()
                    Button("Back") { selection = nil }.frame(height:26)
                }
                ScrollView {
                    Text(entry.text).font(.system(size:18,weight:.medium,design:.rounded)).textSelection(.enabled)
                        .frame(maxWidth:.infinity,alignment:.leading)
                }
                HStack {
                    action("Pop","burst",entry,nil)
                    if entry.place != .kept { action("Keep","bookmark",entry,.kept) }
                    if entry.place != .tasks { action("Make task","checkmark.circle",entry,.tasks) }
                }
            }.buttonStyle(.plain).padding(20).background(foam,in:RoundedRectangle(cornerRadius:24)).padding(10)
        } else if entries.isEmpty {
            VStack(spacing:8) {
                Cluster().frame(width:94,height:94).padding(.bottom,6)
                Text(active == .bubbles ? "Clear waters" : active == .tasks ? "No tasks yet" : "No saved thoughts yet").font(.system(size:20,weight:.bold,design:.rounded))
                Text(active == .bubbles ? "Type a thought below and press Return." : active == .tasks ? "Click a bubble and choose Make task." : "Click a bubble and choose Keep.").fontWeight(.medium)
            }
        } else if active == .bubbles {
            Current(entries:Array(entries.dropFirst(index*6).prefix(6)),launched:launched,preview:c.isPreview) { selection = $0 }
        } else {
            ScrollView {
                LazyVStack(spacing:8) {
                    ForEach(entries) { entry in
                        HStack(spacing:10) {
                            if active == .tasks {
                                Button { route(entry,nil) } label: { Image(systemName:"circle").font(.system(size:21)).frame(width:28,height:32) }.accessibilityLabel("Complete task")
                            } else { Image(systemName:"bookmark.fill").foregroundStyle(deep) }
                            Button { selection = entry } label: {
                                HStack {
                                    Text(entry.text).lineLimit(2).multilineTextAlignment(.leading)
                                    Spacer()
                                    Image(systemName:"chevron.right")
                                }.contentShape(Rectangle()).frame(minHeight:32)
                            }
                        }.buttonStyle(.plain).padding(12).background(foam,in:RoundedRectangle(cornerRadius:16))
                    }
                }.padding(6)
            }
        }
    }
    func action(_ title:String,_ symbol:String,_ entry:Thought,_ place:Place?) -> some View {
        Button { route(entry,place) } label: {
            Label(title,systemImage:symbol).padding(.horizontal,13).frame(height:36)
                .foregroundStyle(.white).background(deep,in:Capsule())
        }
    }
}
