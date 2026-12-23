import DockMagicKit
import SwiftUI

struct Key: ButtonStyle {
    var active = false
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.padding(.horizontal,8).frame(minHeight:25)
            .foregroundStyle(active ? steel(0.08) : .white)
            .background(RoundedRectangle(cornerRadius:6).fill(active ? AnyShapeStyle(mintLED) : AnyShapeStyle(bevel(0.35,0.19)))
                .overlay(RoundedRectangle(cornerRadius:6).strokeBorder(.white.opacity(0.22)))
                .shadow(color:.black.opacity(0.5),radius:1,y:1))
            .brightness(configuration.isPressed ? -0.15 : 0)
    }
}
struct Panel: View {
    let c: PopupContext
    @ObservedObject var store = Store.shared
    @Environment(\.accessibilityReduceMotion) var reduced
    @State private var drag: CGPoint?
    @State private var dragged = 0
    @State private var target = CGRect.zero
    @State private var deleting = false
    @State private var full = false
    var p: Plan { c.isPreview ? example(c.previewState,c.previewExample) : store.plan }
    var editIndex: Int? { p.drives.firstIndex { $0.id == p.edit } }
    func install(_ gb: Int) {
        var next = p
        if let i = editIndex {
            next.drives[i].gb = gb
            next.edit = nil
        } else { next.drives.append(Drive(gb:gb)) }
        next.draft = ""
        guard next.encoded() != nil else { full = true; return }
        store.added = editIndex == nil ? next.drives.last?.id : nil
        store.changed = p.edit ?? store.added
        full = false
        store.plan = next
    }
    func supply(_ gb: Int) -> some View {
        HStack(spacing:5) {
            Sled(gb:gb).frame(width:17,height:32)
            Text(capacity(gb)).bold()
        }.frame(maxWidth:.infinity).frame(height:44)
        .background(bevel(0.32,0.17),in:RoundedRectangle(cornerRadius:7))
        .contentShape(Rectangle())
        .gesture(DragGesture(minimumDistance:3,coordinateSpace:.named("panel"))
            .onChanged { v in dragged = gb; drag = v.location }
            .onEnded { v in
                drag = nil
                if target.contains(v.location) { install(gb) }
            })
        .onTapGesture { install(gb) }
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { install(gb) }
    }
    func toggle(_ id: UUID) {
        store.toggle(id,reduced:reduced)
    }
    func bay(_ d: Drive, _ i: Int, _ light: Lamp) -> some View {
        VStack(spacing:3) {
            Text(p.level == .pairs ? "Pair \(i/2+1)" : "Bay \(i+1)").foregroundStyle(light == .healthy ? steel(0.84) : light.color)
            Socket(drive:d,travel:44,light:light.color,entering:d.id == store.added)
                .frame(width:40,height:100).frame(height:144,alignment:.top)
                .contentShape(Rectangle())
                .gesture(DragGesture(minimumDistance:12).onEnded { v in
                    if d.out ? v.translation.height < -18 : v.translation.height > 18 { toggle(d.id) }
                })
            Button(capacity(d.gb)) {
                var next = p
                next.edit = d.id
                next.draft = tb(d.gb)
                store.plan = next
                deleting = false
            }.buttonStyle(Key(active:p.edit == d.id)).help("Edit or delete this drive")
            Button(d.out ? "Return" : "Pull") { toggle(d.id) }
                .buttonStyle(Key(active:d.out))
        }.frame(width:74).lineLimit(1).minimumScaleFactor(0.75).id(d.id)
    }
    var slots: some View {
        let lamps = c.isPreview || reduced ? p.lamps : store.lights
        return HStack(spacing:6) {
                    ForEach(Array(p.drives.enumerated()),id:\.element.id) { i,d in
                        bay(d,i,lamps.indices.contains(i) ? lamps[i] : .healthy)
                            .overlay(alignment:.bottomLeading) {
                                if p.level == .pairs && i.isMultiple(of:2) && i+1 < p.n {
                                    Path { line in
                                        line.move(to:CGPoint(x:5,y:1))
                                        line.addLine(to:CGPoint(x:5,y:6))
                                        line.addLine(to:CGPoint(x:149,y:6))
                                        line.addLine(to:CGPoint(x:149,y:1))
                                    }
                                    .stroke(steel(0.76),style:StrokeStyle(lineWidth:2,lineCap:.round,lineJoin:.round))
                                    .frame(width:154,height:8).offset(y:10).allowsHitTesting(false)
                                }
                            }
                    }
                    ForEach(0..<Swift.max(1,6-p.n),id:\.self) { i in
                        VStack(spacing:3) {
                            Text("Bay \(p.n+i+1)")
                            Socket(drive:nil,travel:44).frame(width:40,height:100)
                            Text("Empty").padding(.top,18)
                        }.foregroundStyle(steel(0.68)).frame(width:74,height:219,alignment:.top)
                    }
                }.padding(.horizontal,14).frame(height:248)
    }
    var rack: some View {
        ScrollViewReader { reader in
            ScrollView(.horizontal,showsIndicators:false) {
                slots
            }.onChange(of:p.n) { old,n in
                if n > old, let id = p.drives.last?.id { reader.scrollTo(id,anchor:.trailing) }
            }
        }
        .background(bevel(0.07,0.17),in:RoundedRectangle(cornerRadius:10))
        .overlay(RoundedRectangle(cornerRadius:10).strokeBorder(target.contains(drag ?? .zero) ? mintLED : steel(0.4),lineWidth:2))
        .background(GeometryReader { g in Color.clear.onAppear { self.target = g.frame(in:.named("panel")) } })
    }
    var controls: some View {
        HStack(spacing:6) {
            if deleting {
                Text("Delete this drive and regroup bays?")
                Spacer()
                Button("Cancel") { deleting = false }
                Button("Delete drive") {
                    var next = p
                    next.drives.removeAll { $0.id == p.edit }
                    next.edit = nil
                    next.draft = ""
                    store.plan = next
                    deleting = false
                    full = false
                }.buttonStyle(Key(active:true))
            } else {
                Text(editIndex.map { "Bay \($0+1)" } ?? "Custom")
                TextField("Size",text:Binding(get:{p.draft},set:{store.plan.draft = $0}))
                    .textFieldStyle(.plain).padding(6).frame(width:110)
                    .background(steel(0.08),in:RoundedRectangle(cornerRadius:5))
                    .onSubmit { if let size = driveSize(p.draft) { install(size) } }
                Text("TB")
                Button(editIndex == nil ? "Add drive" : "Apply") { if let size = driveSize(p.draft) { install(size) } }
                    .buttonStyle(Key(active:driveSize(p.draft) != nil)).disabled(driveSize(p.draft) == nil)
                if editIndex != nil {
                    Button("Cancel") { store.plan.edit = nil; store.plan.draft = "" }
                    Button("Delete") { deleting = true }
                }
                Spacer()
                if p.pulled > 0 && editIndex == nil {
                    Button("Return all") {
                        var next = p
                        for i in next.drives.indices { next.drives[i].out = false }
                        store.plan = next
                    }
                }
            }
        }.frame(height:29)
    }
    func cells(_ values: [String]) -> some View {
        HStack(spacing:0) {
            ForEach(values.indices,id:\.self) { i in
                Text(values[i]).frame(width:[62,75,75,90,186][i],alignment:i == 0 ? .leading : .center)
            }
        }.lineLimit(1).minimumScaleFactor(0.83)
    }
    func row(_ l: Level) -> some View {
        let ok = l.valid(p.n)
        let selected = p.level == l
        let outcome = p.simulation(l)
        let tint = !ok ? steel(0.76) : !p.survives(l) ? fault : p.pulled > 0 ? amber : mintLED
        return Button { store.plan.level = l } label: {
            cells([l.title,ok ? capacity(p.usable(l)) : "—",ok ? capacity(p.raw-p.usable(l)) : "—",ok ? (l == .pairs ? "1 per pair" : "\(p.tolerance(l))") : "—",outcome])
                .font(.system(size:13,weight:selected ? .bold : .medium)).monospacedDigit()
                .foregroundStyle(selected || !ok || p.pulled > 0 ? tint : .white)
                .frame(maxWidth:.infinity).frame(height:27)
                .background(selected ? tint.opacity(0.12) : .black.opacity(0.15),in:RoundedRectangle(cornerRadius:5))
                .overlay(RoundedRectangle(cornerRadius:5).strokeBorder(selected ? tint.opacity(0.65) : .clear))
        }.buttonStyle(.plain)
    }
    var hint: String {
        if full { return "Storage full. Delete a drive to free space." }
        if !p.draft.isEmpty && driveSize(p.draft) == nil { return "Enter 0.001–1000000 TB with up to three decimal places." }
        if p.edit != nil { return "Choose a replacement size or delete the selected drive." }
        if p.n == 0 { return "Drag a drive into the rack or click a size to fill the next bay." }
        return "Click a bay’s size to edit or delete. Pull drives to test failures."
    }
    var body: some View {
        let error = c.isPreview ? c.previewState == .failed : store.error
        let ready = c.isPreview ? !error && c.previewState != .loading : store.ready
        VStack(spacing:6) {
            HStack {
                Text("Raid Bays").font(.system(size:21,weight:.bold))
                Spacer()
                if error {
                    Text(ready ? "Changes unsaved" : "Couldn’t read storage").foregroundStyle(fault)
                    Button("Retry") { Task { if store.ready { store.save() } else { await store.load() } } }
                } else {
                    Text(!ready ? "Loading drives" : p.n == 0 ? "No drives installed" : "\(p.n) drives  ·  \(capacity(p.raw)) raw  ·  \(p.pulled) pulled").foregroundStyle(mintLED)
                }
            }.frame(height:28)
            Group {
                HStack(spacing:6) { ForEach([2,4,6,8,12,16],id:\.self) { supply($0*1000) } }.disabled(deleting)
                controls
                Text(ready ? hint : error ? "Your saved array has been left untouched." : "Reading your saved array").foregroundStyle(full || driveSize(p.draft) == nil && !p.draft.isEmpty ? amber : steel(0.88))
                rack
                Text(p.n == 0 ? "All members use the smallest drive’s capacity." : "Smallest \(capacity(p.smallest))  ·  Waste includes \(capacity(p.excess)) size mismatch + redundancy")
                    .foregroundStyle(steel(0.84))
                cells(["Level","Usable","Wasted","Failures","Simulation"]).foregroundStyle(steel(0.8))
                VStack(spacing:2) { ForEach(Level.allCases,id:\.self) { row($0) } }
                HStack {
                    Text("Select a level for the Dock.")
                    Spacer()
                    Text("RAID is not a backup.").bold().foregroundStyle(amber)
                }
            }.disabled(!ready)
        }
        .font(.system(size:12,weight:.medium)).buttonStyle(Key()).foregroundStyle(.white)
        .padding(.horizontal,16).frame(width:540,height:627)
        .background(bevel(0.235,0.105))
        .overlay(alignment:.topLeading) {
            if let point = drag { Sled(gb:dragged).frame(width:40,height:100).position(x:min(518,max(22,point.x)),y:min(575,max(52,point.y))).allowsHitTesting(false) }
        }
        .coordinateSpace(name:"panel")
        .task { if !c.isPreview { await store.load() } }
    }
}
