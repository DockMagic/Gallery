import DockMagicKit
import SwiftUI

private let ink = Color(red:0.07,green:0.17,blue:0.24)
private let rust = Color(red:0.68,green:0.20,blue:0.04)
private let green = Color(red:0.01,green:0.41,blue:0.25)
private let paper = LinearGradient(colors:[Color(red:1,green:0.98,blue:0.90),Color(red:0.93,green:0.91,blue:0.82)],startPoint:.topLeading,endPoint:.bottomTrailing)

struct PreflightCard: DockWidget {
    let id = "preflight-card"
    let name = "Preflight Card"
    let symbol = "checklist"
    var tileWidth: TileWidth { .wide }
    var handlesGlyphTier: Bool { true }
    var tileChrome: TileChrome { .fullBleed }
    var popupSizing: PopupSizing {
        let s = CGSize(width:410,height:504)
        return PopupSizing(preferred:s,min:s,max:s)
    }
    var previewStates: [PreviewState] { [.empty,.loading,.failed] }
    var previewExamples: [String] { ["Go","History","Offline","Editor"] }
    func model(_ preview:Bool,_ state:PreviewState?,_ example:String?) -> Ledger {
        guard preview else { return .shared }
        switch state {
        case .empty: return Ledger(sample:"Empty")
        case .loading: return Ledger(sample:"Loading")
        case .failed: return Ledger(sample:"Error")
        default: return Ledger(sample:example == "Offline" ? "Run" : example ?? "Run")
        }
    }
    func tile(_ c:TileContext) -> some View {
        Face(c:c,m:model(c.isPreview,c.previewState,c.previewExample))
    }
    func popup(_ c:PopupContext) -> some View {
        Panel(m:model(c.isPreview,c.previewState,c.previewExample),history:c.previewExample == "History")
    }
}
private struct Face: View {
    let c:TileContext
    @ObservedObject var m:Ledger
    var body: some View {
        let p = m.book.current
        let left = p?.left ?? 0
        let value = m.loading ? "Wait" : m.problem != nil || m.limit ? "Error" : (p?.steps.isEmpty ?? true) ? "Add" : p?.ready == true ? "Go" : left == 0 ? "Start" : "Hold"
        let detail = value == "Hold" ? "\(left) left" : value == "Go" ? "Ready" : value == "Add" ? "Set up" : value == "Wait" ? "Loading" : value == "Error" ? "Open" : "Release"
        let color = value == "Go" ? green : ["Error","Hold"].contains(value) ? rust : ink
        let h = c.size.height
        let w = c.size.width
        let tiny = h < 36
        let card = RoundedRectangle(cornerRadius:min(11,h*0.18))
        let band = h >= 50 && w >= 68
        let rim:CGFloat = h >= 50 ? 3 : 1
        let lamp = Lamp(on:value == "Go",size:band ? min(16,h*0.19) : max(7,h*0.25),project:p?.id)
        VStack(spacing:0) {
            if band {
                HStack(spacing:3) {
                    Eyelet(size:min(11,h*0.16))
                    Spacer(minLength:0)
                    if w >= 100 {
                        Text("PREFLIGHT").tracking(0.5).font(.system(size:10,weight:.bold,design:.monospaced)).foregroundStyle(.white)
                    }
                    Spacer(minLength:0)
                    lamp
                }.padding(.horizontal,6).frame(height:max(14,h*0.24)).background(ink.overlay(Laminate().opacity(0.45)))
            }
            Spacer(minLength:0)
            HStack(spacing:3) {
                if !band && w >= 46 { lamp }
                Text(value).font(.system(size:max(11,min(w*0.34,h*(band ? 0.345 : 0.44))),weight:.black,design:.rounded))
                    .foregroundStyle(color).minimumScaleFactor(0.82)
            }
            if !tiny || value == "Hold" || w < 46 {
                HStack(spacing:3) {
                    if !band && w < 46 { lamp }
                    if w >= 46 || value == "Hold" {
                    Text(w < 46 ? "\(left)" : detail).font(.system(size:max(10,h*0.17),weight:.bold,design:.monospaced)).foregroundStyle(ink)
                    }
                }
            }
            Spacer(minLength:0)
        }.lineLimit(1).frame(width:w-2*rim,height:h-2*rim).background(paper.overlay(Laminate()))
        .clipShape(RoundedRectangle(cornerRadius:min(9,h*0.15))).padding(rim)
        .background(.white.opacity(0.48))
        .overlay(c.isPressed ? ink.opacity(0.22) : c.isHovered ? Color.white.opacity(0.28) : Color.clear)
        .clipShape(card).overlay(card.strokeBorder(c.isPopupOpen ? Color.orange : c.isHovered ? ink : Color.white.opacity(0.75),lineWidth:c.isPopupOpen || c.isHovered ? 2 : 1))
        .tileValue(value + " " + detail)
    }
}
private struct Laminate:View {
    var body:some View {
        LinearGradient(stops:[
            .init(color:.white.opacity(0.1),location:0),
            .init(color:.white.opacity(0.48),location:0.27),
            .init(color:.white.opacity(0.03),location:0.275),
            .init(color:.white.opacity(0.3),location:0.33),
            .init(color:.clear,location:0.335),
            .init(color:.clear,location:0.76),
            .init(color:.white.opacity(0.36),location:0.77),
            .init(color:.clear,location:1)
        ],startPoint:.topLeading,endPoint:.bottomTrailing)
        .allowsHitTesting(false)
    }
}
private struct Eyelet:View {
    let size:CGFloat
    var body:some View {
        Circle().fill(LinearGradient(colors:[.black,ink],startPoint:.top,endPoint:.bottom))
            .overlay(Circle().strokeBorder(LinearGradient(colors:[.gray,.white],startPoint:.top,endPoint:.bottom),lineWidth:size*0.21))
            .frame(width:size,height:size).shadow(color:.black.opacity(0.35),radius:1,y:1)
    }
}
private struct Lamp:View {
    let on:Bool
    let size:CGFloat
    let project:UUID?
    @Environment(\.accessibilityReduceMotion) var reduce
    @State private var bloom = false
    var body:some View {
        let light = Color(red:0.08,green:1,blue:0.4)
        Circle().fill(RadialGradient(colors:on ? [.white,light,green] : [Color.orange.opacity(0.85),rust,Color.brown],center:UnitPoint(x:0.38,y:0.32),startRadius:0,endRadius:size*0.63))
            .background(ink,in:Circle())
            .overlay(Circle().strokeBorder(ink.opacity(0.9),lineWidth:max(0.8,size*0.1)))
            .overlay(Circle().strokeBorder(.white.opacity(0.55),lineWidth:0.6))
            .frame(width:size,height:size)
            .shadow(color:on ? light.opacity(0.85) : .clear,radius:size*0.25)
            .keyframeAnimator(initialValue:CGFloat(0),trigger:bloom) { view,level in
                view.background {
                    Circle().fill(light.opacity(on && !reduce ? level*0.78 : 0))
                        .scaleEffect(1+level*1.35).blur(radius:size*0.28)
                }
            } keyframes: { _ in
                LinearKeyframe(1,duration:0.09)
                CubicKeyframe(0,duration:0.32)
            }
            .onChange(of:on) { _,lit in if lit && !reduce { bloom.toggle() } }
            .id(project)
            .accessibilityHidden(true)
    }
}
private struct Pencil: View {
    let on:Bool
    @Environment(\.accessibilityReduceMotion) var reduce
    var body:some View {
        RoundedRectangle(cornerRadius:3).stroke(ink.opacity(0.65),lineWidth:1.4).frame(width:22,height:22)
            .overlay {
                Canvas { ctx,_ in
                    ctx.translateBy(x:6,y:5)
                    var stroke = Path()
                    stroke.move(to:CGPoint(x:1,y:10))
                    stroke.addQuadCurve(to:CGPoint(x:8,y:19),control:CGPoint(x:5,y:13))
                    stroke.addQuadCurve(to:CGPoint(x:26,y:-4),control:CGPoint(x:15,y:5))
                    ctx.stroke(stroke,with:.color(green),style:StrokeStyle(lineWidth:3.9,lineCap:.round,lineJoin:.round))
                    for i in 0..<470 {
                        let t = CGFloat(i % 157)/157
                        let part = t < 0.31
                        let u = part ? t/0.31 : (t-0.31)/0.69
                        let x = part ? 1+8*u-u*u : 8+14*u+4*u*u
                        let y = part ? 10+6*u+3*u*u : 19-28*u+5*u*u
                        let d = CGFloat((i*83+i*i*13)%211)/40-2.6
                        let dot = CGRect(x:x+0.8*d-0.36,y:y+(part ? -0.6 : 0.6)*d-0.36,width:0.8,height:0.8)
                        ctx.fill(Path(ellipseIn:dot),with:.color(abs(d)>1.7 ? green.opacity(0.75) : .white.opacity(0.32)))
                    }
                }.frame(width:34,height:32)
                .mask(alignment:.leading) { Rectangle().frame(width:on ? 34 : 0) }
                .animation(reduce ? nil : .easeOut(duration:0.17),value:on)
            }.frame(width:34,height:32)
    }
}
private struct CardAction: ButtonStyle {
    @Environment(\.isEnabled) var enabled
    func makeBody(configuration:Configuration) -> some View {
        configuration.label.font(.system(size:13,weight:.bold))
            .foregroundStyle(enabled ? Color.white : ink.opacity(0.72))
            .padding(.horizontal,12).padding(.vertical,7)
            .background(enabled ? ink : ink.opacity(0.12),in:RoundedRectangle(cornerRadius:7))
            .opacity(configuration.isPressed ? 0.7 : 1)
    }
}
private struct Panel:View {
    @ObservedObject var m:Ledger
    @State var history:Bool
    @State private var adding = false
    @State private var phase = "Before"
    @State private var required = true
    @State private var warning = false
    @State private var remove:UUID?
    @State private var deleting:UUID?
    @State private var erase:UUID?
    func edit(_ p:Project,_ action:(inout Project)->Void) { m.update { $0.edit(p.id,action) } }
    func field(_ label:String,_ value:String,_ set:@escaping (String)->Void) -> some View {
        TextField(label,text:Binding(get:{value},set:set),axis:.vertical)
            .lineLimit(1...3).textFieldStyle(.plain).padding(8).background(.white.opacity(0.75),in:RoundedRectangle(cornerRadius:6))
    }
    func heading(_ title:String) -> some View {
        HStack {
            Text(title.uppercased()).tracking(1.4).font(.system(size:11,weight:.bold,design:.monospaced))
            Rectangle().fill(ink.opacity(0.3)).frame(height:1)
        }
    }
    var body:some View {
        VStack(spacing:0) {
            HStack {
                Eyelet(size:16)
                Text("Preflight Card").font(.system(size:19,weight:.heavy,design:.rounded))
                Spacer()
                if let p = m.book.current, !adding, m.problem == nil {
                    Text(p.running ? (p.ready ? "Go" : "Hold · \(p.left) left") : "Checklist")
                        .font(.system(size:13,weight:.bold,design:.monospaced)).foregroundStyle(p.ready ? Color.mint : .white)
                }
                Lamp(on:m.book.current?.ready == true && m.problem == nil && !m.limit,size:18,project:m.book.current?.id)
            }.foregroundStyle(.white).padding(16).background(ink.overlay(Laminate().opacity(0.48)))
            VStack(alignment:.leading,spacing:12) {
                if m.limit { Text("Storage full. Last edit declined. Shorten a draft or free space in History.").foregroundStyle(rust) }
                if let error = m.problem {
                    Spacer()
                    Label("Storage error",systemImage:"exclamationmark.triangle").font(.headline).foregroundStyle(rust)
                    Text(error)
                    Button("Retry") { Task { await m.retry() } }
                    Spacer()
                } else if m.loading {
                    Spacer()
                    Label("Reading saved checklists",systemImage:"tray.full").font(.headline)
                    Text("Opening your local release log.")
                    Spacer()
                } else if let p = m.book.current, !adding {
                    if deleting == p.id {
                        heading("Delete project")
                        Text(p.name).bold().lineLimit(4)
                        Text("Permanently delete this checklist, any active release and all \(p.history.count) saved releases?")
                        HStack {
                            Button("Cancel") { deleting = nil }
                            Button("Delete permanently") {
                                m.update { $0.deleteProject(p.id) }
                                deleting = nil
                                history = false
                            }.foregroundStyle(rust)
                        }
                        Spacer()
                    } else if let draft = p.renameDraft {
                        heading(p.renameStep == nil ? "Rename project" : "Rename step")
                        field("New name",draft) { v in edit(p) { $0.renameDraft = v } }
                        let valid = canRename(p)
                        if !valid { Text("Enter a unique, nonempty name within the length limit.").foregroundStyle(rust) }
                        HStack {
                            Button("Save name") { m.update { _ = $0.rename(p.id) } }.buttonStyle(CardAction()).disabled(!valid)
                            Button("Cancel") { edit(p) { $0.renameStep = nil; $0.renameDraft = nil } }
                        }
                        Spacer()
                    } else {
                    HStack {
                        Menu {
                            ForEach(m.book.projects) { item in
                                Button(item.name) { m.update { $0.selected = item.id }; warning = false; remove = nil }
                            }
                            Divider()
                            Button("Rename project") { edit(p) { $0.renameDraft = p.name; $0.renameStep = nil } }
                            Button("Delete project") { deleting = p.id; warning = false }
                            Button("New project") { adding = true; warning = false }
                        } label: { Text(p.name).lineLimit(1) }
                        Button(history ? "Checklist" : "History") { history.toggle(); warning = false }
                    }
                    if history { log(p) } else { checklist(p) }
                    }
                } else {
                    Spacer()
                    heading("New project")
                    Text("Build your release checklist").font(.title2.bold())
                    Text("Group steps under Before, During and After. Only required steps hold up a release.")
                    let name = m.book.name
                    field("Project name",name) { v in m.update { $0.name = v } }
                    let duplicate = m.book.projects.contains { $0.name.lowercased() == name.clean.lowercased() }
                    if duplicate || name.utf8.count > 100 { Text(duplicate ? "That project already exists." : "Use a shorter name.").foregroundStyle(rust) }
                    HStack {
                        Button("Create project") { m.update { $0.create() }; adding = false; history = false }
                            .buttonStyle(CardAction()).disabled(name.clean.isEmpty || duplicate || name.utf8.count > 100)
                        if adding { Button("Back") { adding = false } }
                    }
                    Spacer()
                    Label("Saved locally · Works offline",systemImage:"internaldrive").font(.caption)
                }
            }.padding(16).frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.topLeading)
        }.font(.system(size:14)).foregroundStyle(ink).tint(ink).background(paper.overlay(Laminate()))
        .clipShape(RoundedRectangle(cornerRadius:12)).padding(4)
        .background(.white.opacity(0.45)).overlay(RoundedRectangle(cornerRadius:15).strokeBorder(.white.opacity(0.82)))
        .environment(\.colorScheme,.light)
    }
    @ViewBuilder func checklist(_ p:Project) -> some View {
        if !p.running {
            let draft = p.draft ?? ""
            let duplicate = p.steps.contains { $0.phase == phase && $0.title.lowercased() == draft.clean.lowercased() }
            field("New step",draft) { v in edit(p) { $0.draft = v } }
            HStack {
                Picker("Phase",selection:$phase) { ForEach(Step.phases,id:\.self) { Text($0) } }.labelsHidden()
                Toggle("Required",isOn:$required)
                Button("Add step") { edit(p) { $0.add(draft,phase,required) } }
                    .disabled(draft.clean.isEmpty || draft.utf8.count > 240 || duplicate || p.steps.count >= 99)
            }
            if duplicate || draft.utf8.count > 240 || p.steps.count >= 99 {
                Text(duplicate ? "Already in this phase." : p.steps.count >= 99 ? "99 steps maximum." : "Use a shorter step.").foregroundStyle(rust)
            }
        } else if p.friday == true {
            Label("Friday afternoon start · Check weekend coverage.",systemImage:"exclamationmark.triangle.fill").foregroundStyle(rust).font(.callout)
        }
        ScrollView {
            VStack(alignment:.leading,spacing:6) {
                ForEach(Step.phases,id:\.self) { group in
                    let rows = p.steps.filter { $0.phase == group }
                    heading(group).padding(.top,6)
                    if rows.isEmpty { Text("No steps").font(.callout).foregroundStyle(ink.opacity(0.7)) }
                    ForEach(rows) { s in row(p,s) }
                }
            }.padding(.trailing,6)
        }.id(p.id)
        if p.running {
            field("Version (required)",p.version) { v in edit(p) { $0.version = v } }
            field("Release note (optional)",p.note) { v in edit(p) { $0.note = v } }
            let long = p.version.utf8.count > 100 || p.note.utf8.count > 4000
            HStack {
                Text(long ? (p.version.utf8.count > 100 ? "Shorten the version" : "Shorten the note") : p.ready ? "\(p.skips.count) to skip" : "\(p.left) required left").font(.callout.bold())
                Spacer()
                Button("Finish release") { edit(p) { $0.finish(.now) }; history = !m.limit }
                    .buttonStyle(CardAction()).disabled(!p.ready || p.version.clean.isEmpty || long)
            }
        } else if warning {
            Text("Friday afternoon. Can you cover a weekend rollback?").foregroundStyle(rust)
            HStack {
                Button("Start anyway") { edit(p) { $0.start(.now) }; warning = false }
                Button("Wait") { warning = false }
            }
        } else {
            HStack {
                Text(p.steps.isEmpty ? "Add your first step" : "\(p.steps.count) steps · \(p.left) required").font(.callout.bold())
                Spacer()
                Button("Start release") {
                    if Project.warn(.now) { warning = true } else { edit(p) { $0.start(.now) } }
                }.buttonStyle(CardAction()).disabled(p.steps.isEmpty)
            }
        }
    }
    func canRename(_ p:Project) -> Bool {
        var copy = m.book
        return copy.rename(p.id)
    }
    func row(_ p:Project,_ s:Step) -> some View {
        HStack {
            if p.running {
                if !p.available(s.id) && !s.tick {
                    Image(systemName:"lock").frame(width:26,height:28).help("Complete earlier required steps first")
                } else { Pencil(on:s.tick) }
            }
            Text(s.title).fixedSize(horizontal:false,vertical:true)
            Spacer()
            if p.running {
                Text(s.required ? "Required" : "Nice to have").font(.system(size:11,weight:.semibold)).foregroundStyle(s.required ? rust : ink).fixedSize()
            } else if remove == s.id {
                Button("Remove") { edit(p) { $0.steps.removeAll { $0.id == s.id } }; remove = nil }
                Button("Keep") { remove = nil }
            } else {
                Button(s.required ? "Required" : "Nice to have") {
                    edit(p) { a in if let i = a.steps.firstIndex(where:{$0.id == s.id}) { a.steps[i].required.toggle() } }
                }.font(.callout)
                Menu {
                    Button("Rename step") { edit(p) { $0.renameStep = s.id; $0.renameDraft = s.title } }
                    Button("Move up") { edit(p) { $0.move(s.id,true) } }.disabled(p.neighbor(s.id,true) == nil)
                    Button("Move down") { edit(p) { $0.move(s.id,false) } }.disabled(p.neighbor(s.id,false) == nil)
                    Divider()
                    Button("Remove step") { remove = s.id }
                } label: { Text("Edit") }.fixedSize()
            }
        }.frame(minHeight:30).contentShape(Rectangle()).overlay {
            if p.running {
                Button {
                    edit(p) { $0.toggle(s.id) }
                } label: { Color.clear.contentShape(Rectangle()) }.buttonStyle(.plain).disabled(!p.available(s.id)).accessibilityLabel(s.title + (s.tick ? ", checked" : ", unchecked"))
            }
        }
    }
    func log(_ p:Project) -> some View {
        ScrollView {
            LazyVStack(alignment:.leading,spacing:12) {
                let ranks = p.ranking
                if let top = ranks.first {
                    heading("Most skipped")
                    ForEach(ranks.indices,id:\.self) { index in
                        let entry = ranks[index]
                        HStack(alignment:.top,spacing:10) {
                            Text("\(index+1)").font(.system(size:12,weight:.bold,design:.monospaced)).frame(minWidth:20)
                            VStack(alignment:.leading,spacing:5) {
                                Text(entry.key).font(.system(size:13,weight:.semibold))
                                GeometryReader { g in
                                    Capsule().fill(ink.opacity(0.12))
                                    Capsule().fill(index == 0 ? rust : ink)
                                        .frame(width:g.size.width*CGFloat(entry.value)/CGFloat(top.value))
                                }.frame(height:7)
                            }
                            Text("\(entry.value)×").monospacedDigit().bold().fixedSize()
                        }
                    }
                } else if !p.history.isEmpty { Text("No skipped steps so far.").foregroundStyle(green) }
                heading("Release history")
                if p.history.isEmpty { Text("Finish a release to see its time, notes and skipped steps here.") }
                ForEach(p.history) { r in
                    VStack(alignment:.leading,spacing:6) {
                        Text(r.version).font(.headline)
                        Text(r.stamp + "  /  " + r.duration).font(.system(size:12,weight:.medium,design:.monospaced))
                        if m.limit || erase == r.id {
                            if erase == r.id {
                                HStack {
                                    Button("Delete permanently") {
                                        edit(p) { $0.history.removeAll { $0.id == r.id } }
                                        erase = nil
                                    }
                                    Button("Keep") { erase = nil }
                                }
                            } else {
                                Button("Free space by deleting this record") { erase = r.id }
                            }
                        }
                        if !r.note.isEmpty { Text(r.note) }
                        Text(r.skipped.isEmpty ? "Nothing skipped" : "Skipped\n" + r.skipped.joined(separator:"\n")).foregroundStyle(r.skipped.isEmpty ? green : rust)
                    }.frame(maxWidth:.infinity,alignment:.leading).padding(12).background(.white.opacity(0.55),in:RoundedRectangle(cornerRadius:8))
                }
            }.textSelection(.enabled)
        }
    }
}
