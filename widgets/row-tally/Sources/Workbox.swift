import SwiftUI
import Combine

struct Swatch: View {
    let fraction: Double
    var count = 0
    var mini = false
    @Environment(\.accessibilityReduceMotion) var reduce

    func fabric(rows:Int,latest:Bool = false) -> some View {
        Canvas { ctx,s in
            let columns = mini ? 6 : 18
            let dx = s.width / CGFloat(columns)
            let dy = s.height / CGFloat(rows)
            for i in 0..<columns {
                for j in 0..<rows {
                    let x = CGFloat(i)*dx
                    let y = CGFloat(j)*dy
                    var path = Path()
                    path.move(to:.init(x:x+dx*0.17,y:y+dy*0.14))
                    path.addLine(to:.init(x:x+dx*0.5,y:y+dy*0.88))
                    path.addLine(to:.init(x:x+dx*0.83,y:y+dy*0.14))
                    let accent = j%6 == 3 || ((j%6 == 2 || j%6 == 4) && i%4 == 1)
                    let yarn = latest ? (mini ? honey : rose) : accent ? cream : pine
                    ctx.stroke(path,with:.color(yarn),style:StrokeStyle(lineWidth:dx*0.57,lineCap:.round,lineJoin:.round))
                    ctx.stroke(path,with:.color(.white.opacity(0.3)),lineWidth:dx*0.14)
                }
            }
        }
    }
    var body: some View {
        let rows = mini ? 4 : 12
        let unit = 1/Double(rows)
        let fill = fraction > 0 ? max(unit,fraction) : 0
        ZStack(alignment:.top) {
            GeometryReader { g in
                ZStack(alignment:.top) {
                    fabric(rows:rows).opacity(mini ? 0.36 : 0.17)
                    fabric(rows:rows).background(pine.opacity(0.7))
                        .mask(alignment:.top) { Rectangle().scaleEffect(x:1,y:fill,anchor:.top) }
                    if count > 0 {
                        fabric(rows:1,latest:true)
                            .background(pine)
                            .frame(height:g.size.height*unit)
                            .id(count)
                            .transition(reduce ? .identity : .asymmetric(insertion:.scale(scale:0.01,anchor:.leading),removal:.opacity))
                            .offset(y:g.size.height*(fill-unit))
                    }
                }
                .animation(reduce ? nil : .easeOut(duration:0.38),value:count)
            }.padding(.horizontal,mini ? 1 : 10).padding(.top,mini ? 2 : 7)
            HStack(spacing:0) {
                Circle().fill(rose).frame(width:mini ? 3 : 12)
                Capsule().fill(honey.gradient).frame(height:mini ? 1.5 : 5)
            }.frame(height:mini ? 3 : 12)
        }.background(cream.opacity(mini ? 0.8 : 0),in:RoundedRectangle(cornerRadius:2))
    }
}
struct Workbox: View {
    @ObservedObject var store: TallyStore
    @State private var today = Date()
    @State private var discard = false
    var body: some View {
        VStack(spacing:14) {
            HStack {
                Text("Row Tally").font(.system(size:22,weight:.bold,design:.serif))
                Spacer()
                if store.ready && store.basket.draft == nil && store.basket.current != nil {
                    Button("New project") { store.basket.draft = KnitProject() }
                }
            }
            if store.failed {
                HStack {
                    Text(store.ready ? "Changes aren’t saved. Check storage or shorten your entries." : "Couldn’t read projects. Saved data is untouched.")
                    Button("Retry") {
                        if store.ready { store.save() } else { Task { await store.load() } }
                    }
                }.foregroundStyle(rose)
            }
            if !store.ready {
                Spacer()
                if !store.failed { Text("Opening your basket…") }
                Spacer()
            } else if let d = store.basket.draft {
                editor(d)
            } else if let p = store.basket.current {
                dashboard(p)
            } else {
                Spacer()
                Swatch(fraction:0.78).frame(width:142,height:112)
                Text("What’s on your needles?").font(.system(size:21,weight:.bold,design:.serif))
                Text("Add a project to count rows and see\nwhen each instruction comes up.").multilineTextAlignment(.center)
                Button("Add project") { store.basket.draft = KnitProject() }
                    .buttonStyle(ProjectButton())
                Spacer()
            }
        }.padding(20).frame(maxWidth:.infinity,maxHeight:.infinity)
        .foregroundStyle(ink).tint(pine).font(.system(size:14,weight:.medium))
        .background {
            ZStack {
                Wicker()
                RoundedRectangle(cornerRadius:12).fill(cream).padding(8)
            }
        }
        .overlay(RoundedRectangle(cornerRadius:14).inset(by:12).stroke(honey.opacity(0.75),style:StrokeStyle(lineWidth:1.5,dash:[5,4])))
        
        .environment(\.colorScheme,.light)
        .environment(\.locale,Locale(identifier:"en_US"))
        .onReceive(NotificationCenter.default.publisher(for:.NSCalendarDayChanged)) { _ in today = Date() }
    }
    func dashboard(_ p: KnitProject) -> some View {
        let due = p.rules.filter { $0.applies(p.row) }
        return VStack(spacing:12) {
            HStack {
                Menu {
                    ForEach(store.basket.projects.indices,id:\.self) { i in
                        if let project = store.basket.projects.dropFirst(i).first {
                            Button(project.name) { if store.basket.projects.indices.contains(i) { store.basket.index = i } }
                        }
                    }
                } label: { Text(p.name).lineLimit(1) }
                .help(p.name)
                Button("Edit pattern") { store.basket.draft = p }
            }
            ScrollView {
                VStack(spacing:14) {
                    HStack(spacing:15) {
                        Button { store.change { $0.step(false) } } label: {
                            Image(systemName:"minus.circle.fill").font(.system(size:34)).foregroundStyle(cream)
                        }.disabled(p.done == 0).opacity(p.done == 0 ? 0.45 : 1).accessibilityLabel("Unpick one row")
                        VStack(spacing:3) {
                            Text(p.finished ? "Finished" : "Current row").foregroundStyle(cream).fontWeight(.bold)
                            Barrel(text:rowText(p.row),size:42,row:p.row).frame(height:62)
                        }.zIndex(1)
                        Button { store.change { $0.step(true) } } label: {
                            Yarn(count:p.done).frame(width:72,height:72)
                        }.disabled(p.finished).opacity(p.finished ? 0.4 : 1).accessibilityLabel("Finish row")
                    }.buttonStyle(.plain).padding(14).background(pine.gradient,in:RoundedRectangle(cornerRadius:18))
                    VStack(alignment:.leading,spacing:5) {
                        Text(p.finished ? "All rows complete" : "On row \(String(p.row))").font(.system(size:17,weight:.bold,design:.serif)).foregroundStyle(rose)
                        if !p.finished {
                            if due.isEmpty { Text("No repeating instructions this row.") }
                            ForEach(due) { r in Label(r.title,systemImage:"diamond.fill").fixedSize(horizontal:false,vertical:true) }
                        }
                    }.frame(maxWidth:.infinity,alignment:.leading)
                    Divider()
                    HStack(spacing:14) {
                        Swatch(fraction:Double(p.done)/Double(p.total),count:p.done).frame(width:133,height:96)
                            .background(honey.opacity(0.12),in:RoundedRectangle(cornerRadius:10))
                        VStack(alignment:.leading,spacing:5) {
                            Text("\(String(p.done)) of \(String(p.total)) complete").bold()
                            Text("14-day net · \(p.pace(today),specifier:"%.2f") rows/day")
                            Text(forecast(p)).foregroundStyle(pine).bold()
                        }.font(.system(size:13)).frame(maxWidth:.infinity,alignment:.leading)
                    }
                    Divider()
                    HStack {
                        Text("Repeats").bold()
                        Spacer()
                        Button("−") { store.change { $0.repeatStep(false) } }.disabled((p.repeats ?? 0)==0)
                        Text(String(p.repeats ?? 0)).monospacedDigit().bold().padding(.horizontal,6)
                        Button("+") { store.change { $0.repeatStep(true) } }.disabled(p.repeats == 999999999)
                    }.controlSize(.large)
                }.padding(.horizontal,2)
            }
        }
    }
    func forecast(_ p: KnitProject) -> String {
        if p.finished { return "Finished" }
        guard let date = p.finish(today) else { return p.pace(today)>0 ? "Finish over 1,000 years away" : "Finish estimate needs more rows" }
        let f = DateFormatter()
        f.locale = Locale(identifier:"en_US")
        f.dateFormat = "MMM d, yyyy"
        return "Finish around " + f.string(from:date)
    }
    func field(_ path: WritableKeyPath<KnitProject,String>) -> Binding<String> {
        Binding(get:{ store.basket.draft?[keyPath:path] ?? "" },set:{ store.basket.draft?[keyPath:path] = $0 })
    }
    func rule(_ id: UUID,_ path: WritableKeyPath<Instruction,String>) -> Binding<String> {
        Binding(get:{ store.basket.draft?.rules.first(where:{$0.id == id})?[keyPath:path] ?? "" },set:{ value in
            if let i = store.basket.draft?.rules.firstIndex(where:{$0.id == id}) {
                store.basket.draft?.rules[i][keyPath:path] = value
            }
        })
    }
    func editor(_ d: KnitProject) -> some View {
        VStack(alignment:.leading,spacing:12) {
            Text("Project name").bold()
            TextField("Name",text:field(\.name))
            HStack {
                Text("Total rows").bold()
                TextField("Whole rows",text:field(\.target))
            }
            Divider()
            HStack {
                Text("Repeating instructions").bold()
                Spacer()
                Button("Add instruction") { store.basket.draft?.rules.insert(Instruction(),at:0) }
            }
            ScrollView {
                VStack {
                    if d.rules.isEmpty { Text("Optional. Set the first row and how often to repeat.") }
                    ForEach(d.rules) { r in
                        VStack {
                            HStack {
                                TextField("Instruction",text:rule(r.id,\.title))
                                Button { store.basket.draft?.rules.removeAll { $0.id == r.id } } label: {
                                    Image(systemName:"trash")
                                }.accessibilityLabel("Remove instruction")
                            }
                            HStack {
                                Text("Every")
                                TextField("Rows",text:rule(r.id,\.interval))
                                Text("rows from row")
                                TextField("First",text:rule(r.id,\.start))
                            }
                        }.padding(10).background(honey.opacity(0.17),in:RoundedRectangle(cornerRadius:10))
                    }
                }.padding(3)
            }
            if let issue = d.problem { Text(issue).font(.system(size:12)).foregroundStyle(rose) }
            HStack {
                Button(discard ? "Confirm discard" : "Discard") {
                    if discard { store.basket.draft = nil; discard = false } else { discard = true }
                }
                Spacer()
                Button("Use project") { store.basket.commit(); discard = false }
                    .buttonStyle(ProjectButton()).disabled(d.problem != nil).opacity(d.problem == nil ? 1 : 0.55)
            }
        }.textFieldStyle(.roundedBorder)
    }
}

struct ProjectButton: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.fontWeight(.bold).foregroundStyle(cream)
            .padding(.horizontal,14).padding(.vertical,7)
            .background(configuration.isPressed ? ink : pine,in:RoundedRectangle(cornerRadius:8))
    }
}

struct Wicker: View {
    var body: some View {
        Canvas { ctx,size in
            let gold = Gradient(colors:[ink,honey,cream,honey,ink])
            for y in 0...Int(size.height/8) {
                for x in 0...Int(size.width/8) {
                    let a = CGFloat(x*8), b = CGFloat(y*8)
                    let horizontal = (x+y).isMultiple(of:2)
                    let rect = CGRect(x:a,y:b,width:8,height:8)
                    let end = CGPoint(x:horizontal ? a : a+8,y:horizontal ? b+8 : b)
                    ctx.fill(Path(rect),with:.linearGradient(gold,startPoint:rect.origin,endPoint:end))
                }
            }
        }
    }
}
