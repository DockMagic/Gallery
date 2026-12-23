import SwiftUI
import DockMagicKit

struct Panel: View {
    let c: PopupContext
    @ObservedObject var m = Store.shared
    @Environment(\.dmTheme) var t
    @State var settings = false
    @State var expanded: UUID?
    @State var message = ""
    var f: Freezer { c.isPreview ? .sample(c.previewState,c.previewExample,m.now) : m.f }
    var rules: Bool { settings || c.previewExample == "Price bands" }
    func field<V>(_ key: WritableKeyPath<Freezer,V>) -> Binding<V> {
        Binding(get:{f[keyPath:key]},set:{ value in
            guard !c.isPreview else { return }
            if let input = value as? String, input.utf8.count > 256 {
                message = "Input too long. Use a shorter value."
                return
            }
            m.f[keyPath:key] = value
            message = ""
            m.save()
        })
    }
    func change(_ edit: (inout Freezer)->Void) {
        guard !c.isPreview else { return }
        message = ""
        edit(&m.f)
        m.save()
    }
    var body: some View {
        let error = c.isPreview ? c.previewState == .failed : m.failed
        let busy = c.isPreview ? c.previewState == .loading : !m.loaded
        VStack(spacing:12) {
            HStack {
                Image(systemName:"snowflake").foregroundStyle(t.hue(.cyan,.text))
                Text("Want Freezer").font(DMDesign.popupTitle)
                Spacer()
                if !busy && !error {
                    Button(rules ? "Done":"Waits & alerts") { settings.toggle(); message = "" }
                }
            }
            if error || busy {
                Spacer()
                Ice(ready:false,preview:true).frame(width:82,height:82)
                Text(error ? "Couldn’t read your freezer" : "Opening your freezer…").font(DMDesign.popupTitle)
                if error {
                    Text("Stored items are untouched.").foregroundStyle(t.secondaryText)
                    Button("Try again") { Task { await m.load() } }
                }
                Spacer()
            } else {
                if !c.isPreview && m.unsaved {
                    HStack {
                        Text("Unsaved changes · Retry before quitting").foregroundStyle(t.critical)
                        Button("Retry"){ m.save() }
                    }
                }
                if !message.isEmpty { Text(message).foregroundStyle(t.warning) }
                if rules { preferences } else { freezer }
                if !c.isPreview && !m.warning.isEmpty {
                    HStack {
                        Text(m.warning).foregroundStyle(t.warning).fixedSize(horizontal:false,vertical:true)
                        if m.warning.contains("etry") { Button("Retry"){ m.tick() } }
                    }
                } else if !f.alerts && !rules { Text("Thaw alerts off").foregroundStyle(t.secondaryText) }
            }
        }.padding(16).font(.system(size:12)).foregroundStyle(t.primaryText)
        .frame(maxWidth:.infinity,maxHeight:.infinity).environment(\.locale,Locale(identifier:"en_US"))
        .background(LinearGradient(colors:[deep,Color(red:0.035,green:0.105,blue:0.19),deep],startPoint:.topLeading,endPoint:.bottomTrailing))
        .tint(sea)
        .task { if !c.isPreview { if m.loaded { m.tick() } else { await m.load() } } }
    }
    @ViewBuilder var freezer: some View {
        let data = f
        let ready = data.cubes.filter { $0.left(m.now)==0 }
        let editing = data.cubes.filter { $0.left(m.now)>0 && (expanded == $0.id || !$0.reason.isEmpty) }
        let waiting = data.cubes.filter { $0.left(m.now)>0 && expanded != $0.id && $0.reason.isEmpty }
        HStack(spacing:14) {
            ScrollView {
                VStack(spacing:12) {
                    ForEach(ready) { cube in
                        HStack(spacing:12) {
                            Ice(ready:true,preview:c.isPreview).frame(width:110,height:110)
                            VStack(alignment:.leading,spacing:6) {
                                Text("Still want it?").font(.system(size:22,weight:.bold,design:.rounded))
                                Text(cube.name).font(.system(size:15,weight:.semibold)).fixedSize(horizontal:false,vertical:true)
                                Text(data.money(cube.price)).foregroundStyle(mist)
                                HStack {
                                    Button("Buy"){ decide(cube,false) }
                                    Button { decide(cube,true) } label: {
                                        Label("Let go",systemImage:"arrow.right.circle.fill")
                                            .bold().padding(.horizontal,10).frame(height:28)
                                            .foregroundStyle(deep).background(mist,in:Capsule())
                                    }.buttonStyle(.plain)
                                }
                            }
                            Spacer(minLength:0)
                        }.padding(.horizontal,12)
                        Shelf()
                    }
                    if data.cubes.isEmpty {
                        Ice(ready:false,preview:true).frame(width:92,height:92).padding(.top,26)
                        Shelf()
                        Text("Your freezer is empty").font(DMDesign.popupTitle)
                        Text("Add a name and price, then choose Freeze.").foregroundStyle(mist)
                    }
                    ForEach(editing) { cube in
                        VStack(spacing:0) { block(cube); Shelf() }
                    }
                    ForEach(0..<((waiting.count+1)/2),id:\.self) { index in
                        VStack(spacing:0) {
                            HStack(alignment:.bottom,spacing:12) {
                                ForEach(Array(waiting.dropFirst(index*2).prefix(2))) { cube in
                                    block(cube)
                                }
                                if index*2+1 == waiting.count { Color.clear.frame(width:154,height:1) }
                            }
                            Shelf()
                        }
                    }
                }.padding(.vertical,14)
            }.frame(width:350).background(Chamber())
            VStack(spacing:10) {
                Spacer()
                Jar(count:data.coins ?? (data.saved>0 ? 1:0),total:data.saved)
                Shelf()
                Text("Didn’t spend").foregroundStyle(mist)
                Text(data.money(data.saved)).font(.system(size:18,weight:.bold,design:.rounded))
                    .multilineTextAlignment(.center).minimumScaleFactor(0.6).lineLimit(3)
                Spacer()
            }.frame(maxWidth:.infinity)
        }
        VStack(spacing:8) {
            HStack {
                TextField("Item name",text:field(\.name))
                TextField("Price (\(f.currency))",text:field(\.price)).frame(width:112)
            }.textFieldStyle(.roundedBorder)
            HStack {
                let amount = Freezer.amount(f.price) ?? 0
                let standard = f.bands.last(where:{$0.price<=amount})?.days ?? f.base
                TextField("\(standard)",text:field(\.custom)).frame(width:48).textFieldStyle(.roundedBorder)
                Text(standard>f.base ? "days · minimum \(standard)" : "days · default \(standard)").foregroundStyle(t.secondaryText)
                Spacer()
                Button {
                    change { data in
                        if !data.freeze(Date()) { message = data.issue ?? "Couldn’t set a thaw date." }
                    }
                } label: { Label("Freeze",systemImage:"snowflake") }
                .buttonStyle(.borderedProminent).keyboardShortcut(.return,modifiers:[])
                .disabled(f.issue != nil)
            }
            if let issue = f.issue, !f.name.isEmpty || !f.price.isEmpty || !f.custom.isEmpty || f.cubes.count>=100 {
                Text(issue).foregroundStyle(t.warning)
            }
        }
        .padding(12).background(Chamber())
    }
    func block(_ cube: Cube) -> some View {
        let open = expanded == cube.id || !cube.reason.isEmpty
        return VStack(spacing:5) {
            Text(cube.name).font(.system(size:14,weight:.semibold)).multilineTextAlignment(.center).fixedSize(horizontal:false,vertical:true)
            Text(cube.status(m.now)).font(.system(size:21,weight:.bold,design:.rounded))
            Text(f.money(cube.price)).font(.system(size:12,weight:.medium)).minimumScaleFactor(0.85).lineLimit(2)
            if !open {
                Button("Thaw early") { expanded = cube.id }
                    .buttonStyle(.plain).padding(.horizontal,10).frame(height:23).foregroundStyle(.white).background(deep,in:Capsule())
            } else {
                VStack(spacing:4) {
                    TextField("Why thaw early?",text:Binding(get:{cube.reason},set:{ value in
                        guard value.utf8.count <= 256 else { message = "Use a shorter reason."; return }
                        change { data in
                            if let i = data.cubes.firstIndex(where:{$0.id==cube.id}) { data.cubes[i].reason = value }
                        }
                    }),axis:.vertical).lineLimit(1...4).textFieldStyle(.roundedBorder)
                    HStack {
                    Button("Cancel") {
                        expanded = nil
                        change { data in
                            if let i = data.cubes.firstIndex(where:{$0.id==cube.id}) { data.cubes[i].reason = "" }
                        }
                    }
                    Button("Thaw") { change { $0.thaw(cube.id,Date()) } }
                        .disabled(!cube.reason.unicodeScalars.contains(where:CharacterSet.alphanumerics.contains))
                    }
                }.padding(4).foregroundStyle(.white).background(deep,in:RoundedRectangle(cornerRadius:8)).controlSize(.small)
            }
        }.foregroundStyle(deep).frame(width:open ? 238:116).padding(.top,28).padding(.bottom,16).padding(.leading,12).padding(.trailing,26)
        .frame(minHeight:148).background(Ice(ready:false,preview:c.isPreview).id(cube.id))
        .shadow(color:deep.opacity(0.2),radius:2,y:2)
    }
    func decide(_ cube: Cube,_ release: Bool) {
        change { data in
            if !data.decide(cube.id,release:release,now:Date()) { message = "Couldn’t record this choice. Cube kept." }
        }
    }
    var preferences: some View {
        ScrollView {
            VStack(alignment:.leading,spacing:12) {
                Toggle("Notify me on thaw day",isOn:field(\.alerts)).toggleStyle(.switch)
                Divider()
                Stepper("Default wait · \(f.base) days",value:field(\.base),in:1...max(1,(f.bands.first?.days ?? 366)-1))
                Text("Price bands").font(DMDesign.popupTitle)
                Text("For new cubes, set longer minimum waits as prices rise. Use up to 12 bands and 365 days.").foregroundStyle(t.secondaryText).fixedSize(horizontal:false,vertical:true)
                HStack {
                    TextField("From (\(f.currency))",text:field(\.threshold))
                    TextField("Days",text:field(\.duration)).frame(width:72)
                    Button("Add band") {
                        change { data in
                            if !data.addBand() { message = "Use a new positive price and increasing waits above the default." }
                        }
                    }
                }.textFieldStyle(.roundedBorder)
                ForEach(f.bands,id:\.price) { b in
                    HStack {
                        Text("From " + f.money(b.price))
                        Spacer()
                        Text("\(b.days) days").bold()
                        Button("Remove"){ change { $0.bands.removeAll{$0.price==b.price} } }
                    }
                }
            }
        }
    }
}
