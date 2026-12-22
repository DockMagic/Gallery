import SwiftUI
import DockMagicKit

struct Can: View {
    var body: some View {
        Canvas { g,s in
            g.scaleBy(x:s.width/50,y:s.height/35)
            g.stroke(Path(ellipseIn:CGRect(x:34,y:7,width:14,height:18)),with:.foreground,lineWidth:3)
            g.stroke(Path(ellipseIn:CGRect(x:21,y:2,width:15,height:18)),with:.foreground,lineWidth:3)
            g.fill(poly([0,10,6,7,7,11,20,21,20,29,4,14]),with:.foreground)
            g.fill(Path(roundedRect:CGRect(x:16,y:10,width:24,height:23),cornerRadius:4),with:.foreground)
        }
    }
}
struct Garden: View {
    let c: PopupContext
    @ObservedObject var model = Keeper.shared
    @Environment(\.accessibilityReduceMotion) var reduced
    @State private var index = 0
    @State private var mode = ""
    @State private var pouring = false
    @State private var falling = false
    @State private var deleting = false
    var shelf: Shelf { c.isPreview ? (c.previewState == .empty || loading || failed ? Shelf():.sample):model.shelf }
    var plants: [Plant] { shelf.plants }
    var selected: Plant? { plants.indices.contains(index) ? plants[index]:nil }
    var start:Int { index/3*3 }
    var page:String { c.previewExample ?? mode }
    var loading:Bool { c.isPreview ? c.previewState == .loading : !model.ready }
    var failed:Bool { c.isPreview ? c.previewState == .failed : model.failed }
    func field<T>(_ key:WritableKeyPath<Plant,T>,_ p:Plant) -> Binding<T> {
        Binding(get:{ selected?[keyPath:key] ?? p[keyPath:key] },set:{ v in
            if selected?.id == p.id { model.shelf.plants[index][keyPath:key] = v }
        })
    }
    func add() {
        model.shelf.plants.append(Plant())
        index = plants.count-1
        mode = "Plant details"
    }
    func water() {
        guard !pouring, let p = selected else { return }
        pouring = !reduced
        let i = index
        let animate = pouring
        Task { @MainActor in
            if animate {
                try? await Task.sleep(for:.milliseconds(75))
                withAnimation(.easeIn(duration:0.47)) { falling = true }
                try? await Task.sleep(for:.milliseconds(470))
            }
            if model.shelf.plants.indices.contains(i), model.shelf.plants[i].id == p.id {
                withAnimation(animate ? .easeInOut(duration:0.86):nil) { model.shelf.plants[i].water(.now) }
            }
            pouring = false
            falling = false
        }
    }
    var body: some View {
        TimelineView(.periodic(from:.now,by:60)) { time in
            VStack(spacing:0) {
                HStack {
                    Text(page.isEmpty ? "Plant Sill":page).font(.system(size:24,weight:.bold,design:.serif))
                    Spacer()
                    if !loading && !failed {
                        if !page.isEmpty {
                            Button("Done") { mode = ""; deleting = false }.pill()
                        } else if !plants.isEmpty {
                            Text("\(shelf.thirsty(time.date)) thirsty").foregroundColor(clay).bold()
                            Button { add() } label:{ Label("Add plant",systemImage:"plus") }.pill()
                        }
                    }
                }.padding(.horizontal,20).frame(height:60)
                if let p = selected, !page.isEmpty {
                    if page == "History" { history(p) } else { details(p) }
                } else {
                    scene(time.date)
                    if failed {
                        Text("Your sill couldn’t be loaded.").bold().padding(.vertical,12)
                        Button("Try again") { Task { await model.load() } }.pill()
                    } else if loading {
                        Text("Opening your plant journal…").bold().frame(height:84)
                    } else if let p = selected { controls(p,time.date) }
                    else {
                        VStack(spacing:9) {
                            Text("Give your first plant a sunny spot.").font(.system(size:17,weight:.semibold,design:.serif))
                            Button { add() } label:{Label("Add plant",systemImage:"plus")}.pill()
                        }.frame(height:100)
                    }
                }
                Spacer(minLength:0)
                HStack {
                    if !model.warning.isEmpty { Text(model.warning).foregroundColor(clay) }
                    else if page.isEmpty && plants.count>3 {
                        Button("Previous"){index -= 3}.disabled(start==0)
                        Text("\(start/3+1) of \((plants.count+2)/3)")
                        Button("Next"){index = start+3}.disabled(start+3>=plants.count)
                    }
                    Spacer()
                    if !loading && !failed {
                        Toggle("9 AM reminder",isOn:Binding(get:{ shelf.reminder },set:{ _ in Task { await model.toggle() } }))
                            .toggleStyle(.switch).controlSize(.small).disabled(model.busy)
                    }
                }.font(.system(size:12,weight:.medium)).padding(.horizontal,20).frame(height:44)
            }.frame(width:468,height:430).background(cream).foregroundColor(ink)
                .font(.system(size:14)).buttonStyle(.plain).disabled(pouring).environment(\.colorScheme,.light)
        }
    }
    func scene(_ now:Date) -> some View {
        VStack(spacing:0) {
            HStack(spacing:0) {
                ForEach(0..<3,id:\.self) { j in
                    let i = start+j
                    let p = plants.indices.contains(i) ? plants[i]:nil
                    Button { if p != nil { index = i } else { add() } } label:{
                        VStack(spacing:0) {
                            Portrait(kind:p?.kind ?? -1,droop:(p?.left(now) ?? 1)<=0 ? 1:0)
                                .padding(.top,18).padding(.bottom,9)
                                .frame(width:144,height:198)
                                .overlay {
                                    if pouring && i == index {
                                        Can().foregroundColor(ink).frame(width:46,height:32).rotationEffect(.degrees(-29)).offset(x:33,y:-72)
                                        ForEach(0..<7,id:\.self) { n in
                                            Capsule().fill(Color(0x429fd0)).frame(width:4,height:11)
                                                .offset(x:12+CGFloat(n%3)*5,y:falling ? 38-CGFloat(n)*9 : -59)
                                        }
                                    }
                                }
                            if !plants.isEmpty {
                                Text(p?.title ?? "Add plant").lineLimit(1).font(.system(size:13,weight:.semibold))
                                    .padding(.horizontal,9).frame(width:134,height:27)
                                    .foregroundColor(index==i ? cream:ink).background(index==i ? ink:cream,in:Capsule()).padding(.top,6)
                            }
                        }.contentShape(Rectangle())
                    }.disabled(loading || failed)
                }
            }.background(alignment:.top){
                ZStack { WindowScene(); SunShade(c:c) }.frame(width:432,height:198).clipShape(RoundedRectangle(cornerRadius:14))
            }
        }
    }
    func controls(_ p:Plant,_ now:Date) -> some View {
        let n = p.left(now)
        let today = p.log.last.map{Calendar.current.isDate($0,inSameDayAs:now)} ?? false
        return HStack {
            VStack(alignment:.leading,spacing:8) {
                Text(n<=0 ? (n==0 ? "Thirsty today":n == -1 ? "1 day overdue":"\(-n) days overdue") : n==1 ? "Water tomorrow":"Water in \(n) days")
                    .font(.system(size:19,weight:.bold,design:.serif)).foregroundColor(n<=0 ? clay:ink)
                HStack(spacing:18) {
                    Button("Edit & note"){mode = "Plant details"}
                    Button("History"){mode = "History"}
                }.underline().font(.system(size:13,weight:.medium))
            }
            Spacer()
            if today { Button("Undo watering"){model.shelf.plants[index].log.removeLast()}.pill() }
            else { Button(action:water){ HStack{ Can().frame(width:30,height:22); Text("Water") } }.pill() }
        }.padding(.horizontal,24).frame(height:90)
    }
    func details(_ p:Plant) -> some View {
        VStack(alignment:.leading,spacing:11) {
            TextField("Plant name",text:field(\.name,p)).textFieldStyle(.roundedBorder)
            HStack {
                ForEach(0..<4,id:\.self) { i in
                    Button { model.shelf.plants[index].kind = i } label:{
                        VStack(spacing:0) {
                            Portrait(kind:i,droop:0).frame(height:62)
                            Text(["Round","Spiky","Broad","Narrow"][i]).font(.system(size:12))
                        }.padding(5).frame(maxWidth:.infinity).background(Color(p.kind==i ? 0xc1d8aa:0xf7e6c2),in:RoundedRectangle(cornerRadius:10))
                    }
                }
            }
            HStack {
                Stepper(p.days==1 ? "Every day":"Every \(p.days) days",value:field(\.days,p),in:1...365).fixedSize()
                Spacer()
                if p.log.isEmpty {
                    Button("Set last watering"){model.shelf.plants[index].water(.now)}.underline()
                } else {
                    DatePicker("Last",selection:Binding(get:{p.log.last ?? .now},set:{ date in
                        model.shelf.plants[index].log[p.log.count-1] = min(date,.now)
                    }),in:(p.log.dropLast().last ?? Date.distantPast)...Date.now,displayedComponents:.date)
                    .environment(\.locale,Locale(identifier:"en_US"))
                }
            }
            Text("Note").bold()
            TextEditor(text:field(\.note,p)).font(.system(size:14)).frame(height:80).clipShape(RoundedRectangle(cornerRadius:6))
            HStack {
                if deleting {
                    Text("Delete plant and history?")
                    Button("Cancel"){deleting = false}
                    Spacer()
                    Button("Delete"){model.shelf.plants.remove(at:index);index = 0;mode = "";deleting = false}.foregroundColor(clay)
                } else {
                    Button("Remove plant"){deleting = true}.foregroundColor(clay)
                    Spacer()
                    Text(p.log.isEmpty ? "Due now · Changes saved automatically":"Changes saved automatically").font(.system(size:12))
                }
            }.frame(height:24)
        }.padding(.horizontal,22)
    }
    func history(_ p:Plant) -> some View {
        VStack(alignment:.leading,spacing:12) {
            Text(p.title).font(.headline).lineLimit(1)
            if p.log.isEmpty { Text("Water this plant to start its history.") }
            ScrollView {
                LazyVStack {
                    ForEach(p.log.indices.reversed(),id:\.self) { i in
                        Label(p.log[i].formatted(Date.FormatStyle(date:.complete,time:.omitted,locale:Locale(identifier:"en_US"))),systemImage:"drop.fill")
                            .frame(maxWidth:.infinity,alignment:.leading).padding(10).background(Color(0xe5ebcd),in:RoundedRectangle(cornerRadius:9))
                    }
                }
            }
        }.padding(.horizontal,22)
    }
}
extension View {
    func pill() -> some View {
        font(.system(size:14,weight:.semibold)).padding(.horizontal,15).frame(height:36).foregroundColor(cream).background(ink,in:Capsule()).contentShape(Capsule())
    }
}
