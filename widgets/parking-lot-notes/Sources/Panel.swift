import SwiftUI
import DockMagicKit

struct Panel:View {
    let c:PopupContext
    @ObservedObject var store = Store.shared
    @Environment(\.dmTheme) var t
    @Environment(\.accessibilityReduceMotion) var reduced
    @State private var tab = Lane.parked
    @State private var leaving:[UUID:Car] = [:]
    @State private var entering:UUID?
    @State private var deleting:UUID?
    @State private var copied = false
    enum Field { case topic, speaker, owner }
    @FocusState private var focus:Field?
    var lane:Lane { c.isPreview ? Lane(rawValue:c.previewExample ?? "") ?? .parked : tab }
    var lot:Lot { c.isPreview ? (c.previewState == .empty ? Lot() : Lot.sample(Date())) : store.lot }
    func field(_ key:WritableKeyPath<Lot,String>) -> Binding<String> {
        Binding(get:{store.lot[keyPath:key]},set:{ value in store.edit{$0[keyPath:key] = value} })
    }
    func park() {
        guard lot.valid else { focus = clean(lot.topic).isEmpty ? .topic : .speaker; return }
        store.edit { entering = $0.park(Date()) }
        tab = .parked
        focus = .topic
    }
    func move(_ car:Car,_ destination:Lane,_ owner:String? = nil) {
        store.edit { $0.move(car.id,to:destination,owner:owner) }
        guard store.lot.cars.first(where:{$0.id == car.id})?.lane == destination else { return }
        if !reduced && lane == .parked {
            leaving[car.id] = car
            Task { @MainActor in
                try? await Task.sleep(for:.milliseconds(440))
                leaving[car.id] = nil
            }
        }
    }
    var body:some View {
        VStack(alignment:.leading,spacing:12) {
            HStack(spacing:8) {
                Bay().frame(width:46)
                Text("Side Lot").font(DMDesign.popupTitle)
                Spacer()
                if !lot.cars.isEmpty && (!c.isPreview || (c.previewState != .failed && c.previewState != .loading)) {
                    Button {
                        Task { do { try await DM.copy(lot.report(Date())); copied = true } catch { store.warning = "Couldn’t copy. Try again." } }
                    } label:{ Label(copied ? "Copied" : "Copy all",systemImage:copied ? "checkmark" : "doc.on.doc") }
                    .keyboardShortcut("c",modifiers:[.command,.shift])
                }
            }
            if c.isPreview ? c.previewState == .failed : store.failed {
                placeholder("Couldn’t read the lot","Your saved list hasn’t been changed.",true)
            } else if c.isPreview ? c.previewState == .loading : !store.ready {
                placeholder("Opening the lot","Reading saved topics on this Mac.")
            } else {
                if store.unsaved && !c.isPreview {
                    HStack {
                        Text("Changes are in memory only. Retry saving before quitting.").foregroundStyle(t.warning)
                        Button("Retry"){ store.flush() }
                    }
                }
                if !store.warning.isEmpty && !c.isPreview {
                    HStack {
                        Text(store.warning).foregroundStyle(t.warning)
                        Button("OK"){ store.warning = "" }
                    }
                }
                HStack(spacing:8) {
                    TextField("Topic",text:field(\.topic)).focused($focus,equals:.topic)
                        .onSubmit { park() }
                    TextField("Raised by",text:field(\.speaker)).frame(width:124).focused($focus,equals:.speaker)
                        .onSubmit { park() }
                    Button("Park",action:park).buttonStyle(.borderedProminent).tint(t.accent).disabled(!lot.valid)
                }.controlSize(.large).textFieldStyle(.roundedBorder)
                .onAppear { focus = lot.assigning == nil ? .topic : .owner }
                Picker("List",selection:Binding(get:{lane},set:{tab = $0})) {
                    ForEach(Lane.allCases,id:\.self) { item in
                        Text("\(item.rawValue) \(lot.cars.filter{$0.lane == item}.count)").tag(item)
                    }
                }.labelsHidden().pickerStyle(.segmented)
                .onAppear { if c.isPreview { tab = lane } }
                if let id = lot.assigning, let car = lot.cars.first(where:{$0.id == id}) {
                    Text("Give “\(car.topic)” to").lineLimit(2)
                    HStack {
                        TextField("Name",text:Binding(get:{store.lot.recipient ?? ""},set:{ v in store.edit{$0.recipient = v} }))
                            .focused($focus,equals:.owner).textFieldStyle(.roundedBorder)
                            .onSubmit { if !clean(lot.recipient ?? "").isEmpty { move(car,.follow,lot.recipient) } }
                        Button("Cancel"){ store.edit{$0.assigning = nil; $0.recipient = nil} }
                        Button("Assign"){ move(car,.follow,lot.recipient) }.disabled(clean(lot.recipient ?? "").isEmpty)
                    }
                }
                AgeContent(cars:c.isPreview || lane != .parked ? [] : lot.parked) { now in
                    list(now)
                }
            }
        }
        .font(.system(size:13)).foregroundStyle(t.primaryText).padding(16)
        .frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.topLeading)
        .onChange(of:store.lot){ _,_ in copied = false }
    }
    func placeholder(_ title:String,_ hint:String,_ retry:Bool = false) -> some View {
        VStack(spacing:10) {
            Bay().frame(width:100)
            Text(title).font(.system(size:15,weight:.semibold))
            Text(hint).foregroundStyle(t.secondaryText).multilineTextAlignment(.center)
            if retry { Button("Try again"){ store.load() } }
        }.frame(maxWidth:.infinity,maxHeight:.infinity)
    }
    @ViewBuilder func list(_ now:Date) -> some View {
        let cars = lot.cars.map{lane == .parked ? leaving[$0.id] ?? $0 : $0}.filter{$0.lane == lane}
        if cars.isEmpty {
            switch lane {
            case .parked: placeholder("The lot is empty","Type a topic, press Tab, add a name and press Return.")
            case .follow: placeholder("No follow-ups","Choose Discuss next time or Give to someone on a parked topic.")
            case .resolved: placeholder("No resolutions yet","Mark a topic resolved once it’s settled.")
            case .dropped: placeholder("Nothing dropped","Dropped topics stay here until you restore or delete them.")
            }
        } else {
            if lane == .parked, let first = lot.oldest {
                HStack {
                    Text("Oldest · " + first.age(now))
                    Spacer()
                    Label("Ticket after 2 weeks",systemImage:"ticket")
                }.font(.system(size:12,weight:.medium)).foregroundStyle(t.secondaryText)
            }
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(spacing:0) {
                        ForEach(cars) { car in
                            row(car,now).id(car.id)
                        }
                    }
                    .background(Asphalt())
                    .clipShape(RoundedRectangle(cornerRadius:10))
                }.id(lane)
                .onChange(of:entering) { _,id in if let id { proxy.scrollTo(id,anchor:.top) } }
            }
        }
    }
    func row(_ car:Car,_ now:Date) -> some View {
        let ticket = car.ticket(now)
        let departing = leaving[car.id] != nil && lane == .parked
        return HStack(alignment:.center,spacing:12) {
            MovingBay(c:c, paint:car.paint, ticket:ticket, arriving:entering == car.id, leaving:departing)
                .frame(width:78,height:58).clipped()
                .onAppear { if entering == car.id { entering = nil } }
            VStack(alignment:.leading,spacing:6) {
                Text(car.topic).font(.system(size:15,weight:.semibold)).fixedSize(horizontal:false,vertical:true).textSelection(.enabled)
                HStack(alignment:.top) {
                    Text(car.speaker).fixedSize(horizontal:false,vertical:true)
                    Spacer()
                    if lane == .parked {
                        Text((ticket ? "Ticket · " : "") + car.age(now)).foregroundStyle(ticket ? t.warning : t.secondaryText).fixedSize()
                    } else { Text(car.decision).fixedSize(horizontal:false,vertical:true).foregroundStyle(t.hue(.teal,.text)) }
                }.font(.system(size:12,weight:.medium)).foregroundStyle(t.secondaryText)
                HStack(spacing:6) {
                    if lane == .parked {
                        Button("Discuss next time"){ move(car,.follow) }
                        Button("Give to someone"){
                            store.edit{$0.assigning = car.id}
                            focus = .owner
                        }.disabled(lot.assigning != nil)
                        Button("Drop"){ move(car,.dropped) }
                        Button { move(car,.resolved) } label:{ Image(systemName:"checkmark.circle").frame(width:20,height:20) }.help("Mark resolved").accessibilityLabel("Mark resolved")
                    } else if lane == .follow {
                        Button("Mark resolved"){ move(car,.resolved) }
                        Button("Park again"){ move(car,.parked) }
                        Button("Drop"){ move(car,.dropped) }
                    } else if deleting == car.id {
                        Button("Cancel"){ deleting = nil }
                        Button("Delete permanently"){ store.edit{$0.cars.removeAll{$0.id == car.id}}; deleting = nil }
                    } else {
                        Button("Park again"){ move(car,.parked) }
                        Button("Delete"){ deleting = car.id }
                    }
                }.font(.system(size:12)).disabled(departing || lot.assigning == car.id)
            }
        }.padding(12)
        .overlay(alignment:.leading) {
            Canvas { g,size in
                var p = Path()
                p.move(to:CGPoint(x:98,y:2))
                p.addLine(to:CGPoint(x:6,y:2))
                p.addLine(to:CGPoint(x:6,y:size.height-2))
                p.addLine(to:CGPoint(x:98,y:size.height-2))
                g.stroke(p,with:.color(t.primaryText.opacity(0.64)),lineWidth:2)
                var stripe = Path()
                stripe.move(to:CGPoint(x:108,y:1))
                stripe.addLine(to:CGPoint(x:size.width-10,y:1))
                g.stroke(stripe,with:.color(t.secondaryText.opacity(0.42)),style:StrokeStyle(lineWidth:1.5,dash:[9,6]))
            }.allowsHitTesting(false)
        }
    }
}

struct MovingBay:View {
    let c:PopupContext
    let paint:Int
    let ticket:Bool
    let arriving:Bool
    let leaving:Bool
    @Environment(\.accessibilityReduceMotion) var reduced
    @State private var entryStart:Date?
    @State private var exitStart:Date?

    var body:some View {
        Group {
            if !reduced, !c.isPreview, let start = leaving ? exitStart : entryStart {
                DMAnimation(c, fps:30) { _ in
                    Bay(paint:paint,ticket:ticket,lines:false,travel:drivePosition(elapsed:Date().timeIntervalSince(start),leaving:leaving))
                }
            } else {
                Bay(paint:paint,ticket:ticket,lines:false,travel:arriving && !reduced && !c.isPreview ? 1 : 0)
            }
        }
        .onAppear {
            if arriving && !reduced && !c.isPreview { entryStart = Date() }
        }
        .onChange(of:leaving) { _,out in
            exitStart = out ? Date() : nil
        }
        .task(id:entryStart) {
            guard entryStart != nil else { return }
            do {
                try await Task.sleep(for:.milliseconds(430))
                entryStart = nil
            } catch { return }
        }
    }
}
