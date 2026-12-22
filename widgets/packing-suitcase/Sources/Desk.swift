import SwiftUI
import DockMagicKit

struct Fold: ViewModifier {
    var angle: Double
    func body(content: Content) -> some View {
        content.rotation3DEffect(.degrees(angle),axis:(1,0,0),anchor:.top,perspective:0.35)
    }
}
extension AnyTransition {
    static var fold: Self { .modifier(active:Fold(angle:-90),identity:Fold(angle:0)) }
}

struct Badge: View {
    var packed: Bool
    var body: some View {
        VStack(spacing:3) {
            Image(systemName:packed ? "airplane" : "mountain.2.fill").font(.system(size:43))
            Text(packed ? "ALL PACKED" : "BON VOYAGE").tracking(1.2).font(.system(size:13,weight:.black,design:.serif))
            HStack { ForEach(0..<3) { _ in Image(systemName:"star.fill").font(.system(size:10)) } }
        }.foregroundStyle(cream).frame(width:146,height:104)
        .background(packed ? rust : teal,in:Ellipse())
        .overlay(Ellipse().inset(by:4).stroke(cream,lineWidth:1))
        .overlay(Ellipse().stroke(cream,lineWidth:4))
        .rotationEffect(.degrees(-12)).shadow(color:ink.opacity(0.35),radius:2,y:3)
    }
}

struct CaseView: View {
    var t: Trip?
    var toggle: (UUID)->Void
    @Environment(\.accessibilityReduceMotion) var reduce
    @State private var open = false
    var closed: Bool { t?.done == true && !open }
    var body: some View {
        let rim = RoundedRectangle(cornerRadius:23)
        ZStack {
            RoundedRectangle(cornerRadius:8).stroke(ink,lineWidth:6).frame(width:76,height:28).frame(maxHeight:.infinity,alignment:.top)
            ZStack {
                rim.fill(leather)
                rim.strokeBorder(ink,lineWidth:2)
                VStack(spacing:0) {
                    ZStack {
                        RoundedRectangle(cornerRadius:17).fill(leather)
                        RoundedRectangle(cornerRadius:17).inset(by:5).stroke(cream.opacity(0.8),style:StrokeStyle(lineWidth:1,dash:[4,3]))
                        TravelLabels()
                    }.frame(height:60)
                    HStack {
                        ForEach(0..<2) { i in
                            if i == 1 { Spacer() }
                            Capsule().fill(ink).frame(width:34,height:7)
                                .overlay(Capsule().strokeBorder(cream.opacity(0.55)))
                        }
                    }.padding(.horizontal,32)
                    ZStack {
                    cream
                    HStack(spacing:8) {
                        ForEach(0..<19) { _ in Rectangle().fill(teal.opacity(0.19)).frame(maxWidth:.infinity) }
                    }
                    if let t {
                        VStack(spacing:6) {
                            Text("PACKED   \(t.items.count-t.left) / \(t.items.count)").tracking(1)
                                .font(.system(size:11,weight:.heavy)).padding(.vertical,5).padding(.horizontal,12)
                                .background(cream,in:Capsule())
                            ScrollView {
                                LazyVGrid(columns:[GridItem(.flexible()),GridItem(.flexible())],spacing:11) {
                                    ForEach(t.items.filter(\.packed)) { item in
                                        Button { toggle(item.id) } label: {
                                            FoldedItem(item:item,index:t.items.firstIndex(of:item) ?? 0)
                                        }.help("Unpack item").transition(.fold)
                                    }
                                }.padding(.horizontal,10).padding(.top,3).padding(.bottom,9)
                            }
                        }.padding(.vertical,10)
                        if t.left == t.items.count {
                            Text("Tick items to pack").font(.system(size:13,weight:.bold)).padding(10).background(cream,in:RoundedRectangle(cornerRadius:6)).rotationEffect(.degrees(-5))
                        }
                    } else { Badge(packed:false) }
                }.clipShape(RoundedRectangle(cornerRadius:14))
                .overlay(RoundedRectangle(cornerRadius:14).stroke(ink.opacity(0.65),lineWidth:2)).padding(10)
                }
                if closed {
                    ZStack {
                        rim.fill(leather)
                        rim.strokeBorder(ink,lineWidth:2)
                        rim.inset(by:6).stroke(cream,style:StrokeStyle(lineWidth:1,dash:[4,3]))
                        HStack {
                            ForEach(0..<2) { i in
                                if i == 1 { Spacer() }
                                ZStack {
                                    Rectangle().fill(ink.opacity(0.8)).frame(width:22)
                                    RoundedRectangle(cornerRadius:3).strokeBorder(cream,lineWidth:3).frame(width:28,height:33)
                                }
                            }
                        }.padding(.horizontal,26)
                    }.transition(.fold.animation(reduce ? nil : .spring(duration:0.31,bounce:0.17).delay(open ? 0 : 0.28)))
                    TravelLabels().frame(maxHeight:.infinity,alignment:.top).padding(.top,20)
                        .transition(.opacity.animation(reduce ? nil : .easeOut(duration:0.15).delay(open ? 0 : 0.5)))
                    Badge(packed:true).transition(.scale(scale:1.6).combined(with:.opacity).animation(reduce ? nil : .spring(duration:0.32,bounce:0.25).delay(open ? 0 : 0.58)))
                    Button("Open case") { withAnimation(reduce ? nil : .easeOut(duration:0.26)) { open = true } }
                        .padding(8).background(cream,in:Capsule()).frame(maxHeight:.infinity,alignment:.bottom).padding(.bottom,24).transition(.opacity.animation(reduce ? nil : .easeOut(duration:0.14).delay(open ? 0 : 0.52)))
                }
            }.overlay(Corners()).padding(.top,15)
        }.padding(.top,4).padding(.bottom,4)
        .shadow(color:ink.opacity(0.18),radius:3,y:3)
        .onChange(of:t?.done) { _,_ in open = false }
        .onChange(of:t?.id) { _,_ in open = false }
    }
}

struct Desk: View {
    let c: PopupContext
    @ObservedObject var model = Trips.shared
    @Environment(\.accessibilityReduceMotion) var reduce
    @State private var choosing = false
    @State private var deleting = false
    var trips: [Trip] { c.isPreview ? sampleTrips(c.previewState,c.previewExample) : model.list }
    func change(_ body:(inout Trip)->Void) {
        guard !model.list.isEmpty else { return }
        body(&model.list[0])
    }
    func toggle(_ id:UUID) {
        guard let t = trips.first, let i = t.items.firstIndex(where:{$0.id == id}) else { return }
        withAnimation(reduce ? nil : .easeInOut(duration:0.29)) {
            change { $0.items[i].packed.toggle() }
        }
    }
    var body: some View {
        let loading = c.isPreview ? c.previewState == .loading : !model.ready
        let t = choosing ? nil : trips.first
        VStack(spacing:12) {
            HStack {
                Text("Pack List").font(.system(size:27,weight:.black,design:.serif))
                Spacer()
                if !c.isPreview && !model.issue.isEmpty {
                    Button(model.issue + " · Retry") { if model.ready { model.save() } else { model.load() } }.foregroundStyle(rust)
                } else if choosing {
                    Button("Cancel") { choosing = false }
                } else if t != nil {
                    Menu("Trips") {
                        ForEach(trips) { trip in
                            Button(trip.title.isEmpty ? "Untitled" : trip.title) {
                                if let i = model.list.firstIndex(where:{$0.id == trip.id}) {
                                    var lists = model.list
                                    lists.insert(lists.remove(at:i),at:0)
                                    model.list = lists
                                    deleting = false
                                }
                            }
                        }
                    }.frame(width:85)
                    Button("New trip") { choosing = true; deleting = false }.padding(8).foregroundStyle(cream).background(teal,in:Capsule())
                }
            }.frame(height:35)
            Rectangle().fill(ink.opacity(0.2)).frame(height:1)
            if let t {
                HStack {
                    TextField("Trip name",text:Binding(get:{t.title},set:{ value in change { $0.title = String(value.prefix(40)) } }))
                        .font(.system(size:17,weight:.bold)).textFieldStyle(.plain)
                    if deleting {
                        Button("Keep") { deleting = false }
                        Button("Delete list") {
                            model.schedule(t,cancel:true)
                            model.list.removeFirst()
                            deleting = false
                        }.foregroundStyle(rust)
                    } else {
                        Button { deleting = true } label: { Image(systemName:"trash").frame(width:24,height:24) }.help("Delete trip")
                        if let d = t.date() {
                            DatePicker("Depart",selection:Binding(get:{d},set:{ date in
                                change { $0.depart(date) }
                                model.schedule(model.list[0])
                            }),displayedComponents:.date).fixedSize()
                            VStack(alignment:.leading,spacing:2) {
                                Toggle("Reminder",isOn:Binding(get:{t.remind},set:{ value in
                                    change { $0.remind = value }
                                    model.schedule(model.list[0])
                                })).toggleStyle(.checkbox)
                                Text(model.failures.contains(t.id) ? (t.remind ? "Off · check permissions" : "Could not cancel") : t.status(Date())).font(.system(size:11))
                            }.frame(width:144)
                        } else {
                            Button("Set departure date") {
                                change { $0.depart(local.date(byAdding:.day,value:2,to:Date())!) }
                                model.schedule(model.list[0])
                            }.foregroundStyle(teal)
                        }
                    }
                }.frame(height:36)
            }
            HStack(spacing:18) {
                if let t {
                    VStack(alignment:.leading,spacing:9) {
                        Text(t.items.isEmpty ? "Add items" : t.done ? "Ready to go!" : "\(t.left) left to pack").font(.system(size:19,weight:.bold,design:.serif))
                        ScrollView {
                            VStack(spacing:5) {
                                ForEach(t.items.filter { !$0.packed }) { item in
                                    HStack(spacing:4) {
                                        Button { toggle(item.id) } label: {
                                            HStack {
                                                Image(systemName:"square").foregroundStyle(rust)
                                                Text(item.name).multilineTextAlignment(.leading)
                                                Spacer()
                                            }.contentShape(Rectangle())
                                        }
                                        Button { change { $0.items.removeAll { $0.id == item.id } } } label: {
                                            Image(systemName:"xmark").font(.system(size:11)).frame(width:22,height:24)
                                        }.help("Remove item")
                                    }.padding(.leading,9).padding(.trailing,4).padding(.vertical,4)
                                    .background(.white.opacity(0.7),in:RoundedRectangle(cornerRadius:6))
                                }
                                if t.left == 0 {
                                    Text(t.done ? "Open the case and click an item to unpack it." : "Add your first item below.").frame(maxWidth:.infinity,alignment:.leading)
                                }
                            }
                        }
                        HStack {
                            TextField("Add an item",text:Binding(get:{t.draft},set:{ v in change { $0.draft = String(v.prefix(100)) } })).textFieldStyle(.plain).onSubmit { change { $0.add() } }
                            Button { change { $0.add() } } label: { Image(systemName:"plus.circle.fill").font(.system(size:22)).foregroundStyle(teal) }.help("Add item").disabled(t.clean.isEmpty)
                        }.padding(8).background(.white,in:RoundedRectangle(cornerRadius:9))
                    }.frame(width:229)
                } else {
                    VStack(alignment:.leading,spacing:10) {
                        Text(!model.issue.isEmpty && !c.isPreview ? "Lists unavailable" : loading ? "Opening your lists" : "Start a trip").font(.system(size:23,weight:.bold,design:.serif))
                        if !loading {
                            Text("Choose a list to make your own.").padding(.bottom,6)
                            ForEach(Trip.templates.indices,id:\.self) { i in
                                Button {
                                    model.list.insert(Trip(i),at:0)
                                    choosing = false
                                } label: {
                                    HStack {
                                        Image(systemName:Trip.templates[i].1).frame(width:24)
                                        Text(Trip.templates[i].0)
                                        Spacer()
                                        Image(systemName:"chevron.right")
                                    }.padding(13).foregroundStyle(cream).background(i == 2 ? rust : teal,in:RoundedRectangle(cornerRadius:9))
                                }
                            }
                        }
                    }.frame(width:229)
                }
                CaseView(t:t,toggle:toggle)
            }
        }.padding(20).frame(maxWidth:.infinity,maxHeight:.infinity)
        .background(cream).foregroundStyle(ink).buttonStyle(.plain).font(.system(size:14,weight:.medium))
        .onAppear { if !c.isPreview { model.refreshPending() } }
        .environment(\.colorScheme,.light).environment(\.locale,Locale(identifier:"en_US"))
    }
}
