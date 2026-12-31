import SwiftUI
import DockMagicKit

struct Stamp: ButtonStyle {
    var fill: Color = .ink
    func makeBody(configuration c: Configuration) -> some View {
        c.label.font(.system(size:13,weight:.bold)).padding(.horizontal,12).frame(height:32)
            .foregroundStyle(Color.sheet)
            .background(RoundedRectangle(cornerRadius:5).fill(fill)
                .shadow(color:.black.opacity(0.24),radius:1,y:2))
            .opacity(c.isPressed ? 0.72:1)
    }
}

struct Desk: View {
    @ObservedObject var model: Journal
    let example: String
    @Environment(\.accessibilityReduceMotion) var reduce
    @State var tab = "Map"
    @State var calendar = false
    @State var confirm = ""
    @State var message = ""
    @State var today = Days.key(Date())
    @State var flying = false
    @State private var previousBearing = 0.0
    @State var torn: Contact?
    @State var splitting = false
    @State var dropping = false
    @State var printing = false
    @State var selected = ""
    @State var exporting = false
    @FocusState var focus: String?
    var book: Book { model.book }
    var draft: Draft { book.draft }
    var setting: Bool { book.home.isEmpty || draft.station != nil }
    var shown: String { ["World grid","Log"].contains(example) ? example:tab }
    var origin: Locator? { draft.station.flatMap(Locator.init) ?? book.station }
    var target: Locator? {
        if !draft.grid.clean.isEmpty { return Locator(draft.grid) }
        return book.contacts.first.flatMap { Locator($0.grid) }
    }
    var route: Route? {
        guard let origin, let target else { return nil }
        return Route(origin.centre,target.centre)
    }
    func update(_ field: WritableKeyPath<Draft,String>, _ s:String) {
        var d = draft
        d[keyPath:field] = s
        model.change(d)
        message = ""
    }
    func entry(_ title:String,_ hint:String,_ path:WritableKeyPath<Draft,String>,_ width:CGFloat) -> some View {
        input(title,hint,Binding(get:{draft[keyPath:path]},set:{update(path,$0)}),width)
    }
    func input(_ title:String,_ hint:String,_ value:Binding<String>,_ width:CGFloat) -> some View {
        VStack(alignment:.leading,spacing:5) {
            Text(title.uppercased()).font(type(11)).tracking(1).foregroundStyle(Color.sea)
            TextField("",text:value,prompt:Text(hint).foregroundColor(.ink.opacity(0.55)))
                .textFieldStyle(.plain).font(type(16)).focused($focus,equals:title)
                .padding(.horizontal,10).frame(height:37).background(Color.white.opacity(0.45))
                .overlay(alignment:.bottom) { Rectangle().fill(focus == title ? Color.brick:.sea).frame(height:2) }
                .accessibilityLabel(title)
        }.frame(width:width)
    }
    var body: some View {
        ZStack {
            Color.sheet
            Grain()
            VStack(spacing:0) {
                header
                if model.phase != .ready {
                    stage
                    VStack(spacing:14) {
                        Text(model.phase == .failed ? "Couldn’t open your log":"Opening your log").font(display(22))
                        Text(model.phase == .failed ? "Saving is paused to protect your cards.":"Reading your station and cards from this Mac.").font(.system(size:14))
                        if model.phase == .failed {
                            Button("Try again") { Task { await model.load() } }
                        }
                    }.frame(maxHeight:.infinity)
                } else if shown == "Map" {
                    stage
                    form
                } else if shown == "Log" { logList }
                else { World(fields:book.fields,selected:$selected) }
            }.disabled(model.busy || torn != nil)
            if calendar || example == "Calendar" {
                shade { calendar = false }
                MonthPicker(day:draft.date ?? today,today:today) { choice in
                    if let choice {
                        var d = draft
                        d.date = choice
                        model.change(d)
                        message = ""
                    }
                    calendar = false
                }
            }
            if !confirm.isEmpty { confirmation }
            if let torn { TornCard(item:torn,split:splitting) }
            if !model.warning.isEmpty {
                VStack {
                    HStack {
                        Text(model.warning).font(type(12))
                        Button("Dismiss") { model.warning = "" }
                    }.padding(10).background(Color.sheet.shadow(radius:4))
                    Spacer()
                }
            }
        }.frame(width:680,height:580).foregroundStyle(Color.ink).tint(.brick)
        .buttonStyle(Stamp()).environment(\.colorScheme,.light)
        .onReceive(NotificationCenter.default.publisher(for:.NSCalendarDayChanged)) { _ in today = Days.key(Date()) }
        .onReceive(NotificationCenter.default.publisher(for:.NSSystemClockDidChange)) { _ in today = Days.key(Date()) }
        .onReceive(NotificationCenter.default.publisher(for:.NSSystemTimeZoneDidChange)) { _ in today = Days.key(Date()) }
        .onAppear { today = Days.key(Date()) }
    }
    var header: some View {
        HStack(spacing:8) {
            Image(systemName:"antenna.radiowaves.left.and.right").font(.system(size:21,weight:.bold)).foregroundStyle(Color.brick)
            Text("Grid Locator").font(display(24))
            Spacer()
            if model.phase == .ready {
                if !book.home.isEmpty {
                    Button("My grid · "+book.home) {
                        tab = "Map"
                        var d = draft
                        if d.station == nil { d.station = book.home }
                        model.change(d)
                        message = ""
                    }.buttonStyle(Stamp(fill:.sea))
                }
                ForEach(["Map","Log","World grid"],id:\.self) { name in
                    Button(name) { tab = name; message = ""; selected = "" }
                        .buttonStyle(Stamp(fill:shown == name ? .brick:.ink))
                }
            }
        }.padding(.horizontal,20).frame(height:62)
    }
    var stage: some View {
        ZStack {
            LinearGradient(colors:[Color(red:0.62,green:0.36,blue:0.19),Color(red:0.38,green:0.19,blue:0.1)],startPoint:.topLeading,endPoint:.bottomTrailing)
            Grain(cork:true)
            Rectangle().strokeBorder(Color.black.opacity(0.16),lineWidth:4)
            Dial(home:origin,route:route,diameter:282,sweep:flying,previousBearing:previousBearing)
                .shadow(color:.black.opacity(0.52),radius:5,y:5)
            if book.contacts.isEmpty {
                Postcard(entry:nil,index:1).offset(x:232,y:-45)
                VStack(alignment:.leading,spacing:8) {
                    Text(model.phase == .ready ? "Radio log":"Grid Locator").font(display(20)).foregroundStyle(Color.brick)
                    Text(model.phase != .ready ? "Station map and QSL collection" : setting ? "Save your grid to centre the map." : "Log a contact to pin your first card.").font(type(12)).fixedSize(horizontal:false,vertical:true)
                }.padding(14).frame(width:155,height:120).background(Paper().shadow(radius:4,y:4))
                    .overlay(alignment:.top) { Pin().offset(y:-4) }.rotationEffect(.degrees(-6)).offset(x:-232,y:35)
            }
            ForEach(Array(book.contacts.prefix(4).enumerated()),id:\.element.id) { i,item in
                let x: CGFloat = i%2 == 0 ? 232:-232
                let y: CGFloat = i<2 ? 80:-80
                Button {
                    edit(item)
                } label: {
                    Postcard(entry:item,index:i,pinned:false,unprinted:i==0 && printing)
                        .overlay(alignment:.top) {
                            Pin().offset(y:i==0 && dropping ? -22:-4)
                                .opacity(i==0 && flying ? 0:1)
                        }
                }.buttonStyle(.plain).help("Edit \(item.call), \(Days.label(item.date))")
                .offset(x:x,y:y+(i==0 && flying ? 170:0)).zIndex(i==0 ? 2:1)
            }
            if book.contacts.count>4 {
                Button("+\(book.contacts.count-4) more") { tab="Log" }
                    .buttonStyle(Stamp(fill:.brick)).offset(x:-232,y:0).zIndex(3)
            }
        }.frame(height:308)
    }
    var form: some View {
        VStack(alignment:.leading,spacing:13) {
            if setting {
                HStack(alignment:.bottom,spacing:14) {
                    input("My grid","Your locator",Binding(get:{draft.station ?? ""},set:{ value in
                        var d = draft
                        d.station = value
                        model.change(d)
                        message = ""
                    }),185)
                    Button("Save station") {
                        guard let loc = Locator(draft.station ?? "") else { message = Locator.hint; return }
                        var next = book
                        next.home = loc.code
                        next.draft.station = nil
                        model.save(next) { message = "" }
                    }.buttonStyle(Stamp(fill:.brick))
                    if !book.home.isEmpty {
                        Button("Cancel") { var d = draft; d.station = nil; model.change(d); message = "" }
                        Button("Remove grid") { confirm = "home" }
                    }
                }
                Text("Enter your Maidenhead grid with 4, 6 or 8 characters.").font(display(18))
                Text(message.isEmpty ? "Distances and true bearings use the centre of each grid. Changing your station recalculates every path.":message)
                    .foregroundStyle(message.isEmpty ? Color.sea:.brick).font(.system(size:14,weight:.medium)).fixedSize(horizontal:false,vertical:true)
            } else {
                HStack(spacing:12) {
                    entry("Their grid","Locator",\.grid,135)
                    entry("Call sign","Call sign",\.call,160)
                    entry("Band","20 m",\.band,115)
                    VStack(alignment:.leading,spacing:5) {
                        Text("CONTACT DATE").font(type(11)).tracking(1).foregroundStyle(Color.sea)
                        Button { calendar = true } label: {
                            HStack {
                                Text(Days.label(draft.date ?? today)).font(type(14))
                                Spacer()
                                Image(systemName:"calendar")
                            }.padding(.horizontal,10).frame(height:37).background(Color.white.opacity(0.45))
                                .overlay(alignment:.bottom) { Rectangle().fill(Color.sea).frame(height:2) }
                        }.buttonStyle(.plain)
                    }
                }
                HStack(spacing:12) {
                    if let route, let target {
                        VStack(alignment:.leading,spacing:3) {
                            HStack(spacing:12) {
                                Text((draft.grid.clean.isEmpty ? "LAST CONTACT · ":"TO ")+target.code)
                                if route.heading != nil {
                                    Text("Outer ring " + ContactArc(km:route.km).rangeLabel)
                                }
                            }.font(type(11)).foregroundStyle(Color.sea)
                            HStack(spacing:10) {
                                Text(route.distance).font(display(26))
                                Text(route.heading == nil ? route.bearing : route.pointer).font(display(20)).foregroundStyle(Color.brick)
                            }
                        }
                    } else { Text("Enter their grid to find the bearing.").font(display(17)) }
                    Spacer(minLength:0)
                    if draft != Draft() { Button(draft.editing == nil ? "Clear":"Cancel edit") { model.change(Draft()); message = "" } }
                    Button(draft.editing == nil ? "Log contact":"Save changes") { submit() }
                        .buttonStyle(Stamp(fill:.brick))
                }.frame(height:54)
                let bad = !draft.grid.clean.isEmpty && target == nil
                Text(!message.isEmpty ? message : bad ? Locator.hint : summary)
                    .font(.system(size:13,weight:.semibold)).foregroundStyle(!message.isEmpty || bad ? Color.brick:.sea)
                    .frame(height:34,alignment:.top)
            }
        }.padding(.horizontal,24).frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.leading)
    }
    var summary: String {
        if let route, route.heading == nil { return "There is no unique bearing between these grid centres." }
        return counted(book.contacts.count,"contact")+"   /   "+counted(book.fields.count,"field")+" worked   ·   Bearings from true north"
    }
    func submit() {
        today = Days.key(Date())
        guard let item = draft.record(today:today) else { message = draft.issue(today:today) ?? "Check your contact."; return }
        var next = book
        let departure = book.contacts.first?.path(from:book.station)?.heading ?? 0
        next.log(item)
        let isNew = draft.editing == nil
        model.save(next) {
            message = ""
            guard isNew, !reduce else { return }
            previousBearing = departure
            flying = true
            dropping = true
            printing = true
            Task { @MainActor in
                try? await Task.sleep(for:.milliseconds(25))
                withAnimation(.easeInOut(duration:0.6)) { flying = false }
                try? await Task.sleep(for:.milliseconds(200))
                withAnimation(.easeOut(duration:0.4)) { printing = false }
                try? await Task.sleep(for:.milliseconds(200))
                withAnimation(.easeIn(duration:0.2)) { dropping = false }
            }
        }
    }
    func tear(_ item: Contact) {
        torn = item
        splitting = false
        Task { @MainActor in
            try? await Task.sleep(for:.milliseconds(25))
            withAnimation(.easeInOut(duration:0.4)) { splitting = true }
            try? await Task.sleep(for:.milliseconds(410))
            torn = nil
        }
    }
    func edit(_ item: Contact) {
        if book.home.isEmpty { message = "Save your station grid before editing."; tab = "Map"; return }
        if draft != Draft() && draft != Draft(item) {
            confirm = "edit"+item.id.uuidString
            return
        }
        model.change(Draft(item))
        tab = "Map"
        message = ""
    }
    func row(_ item: Contact) -> some View {
        HStack(spacing:12) {
            VStack(alignment:.leading,spacing:3) {
                Text(item.call).font(display(18)).lineLimit(1).truncationMode(.middle)
                Text(Days.label(item.date)).font(type(12))
            }.frame(width:152,alignment:.leading)
            VStack(alignment:.leading,spacing:3) {
                Text(item.grid)
                Text(item.band).lineLimit(1).truncationMode(.middle)
            }.frame(width:98,alignment:.leading).font(type(13))
            if let r = item.path(from:book.station) {
                VStack(alignment:.leading) { Text(r.distance); Text(r.bearing) }.font(type(14))
            }
            Spacer()
            Button("Edit") { edit(item) }
            Button("Delete") { confirm = item.id.uuidString }.buttonStyle(Stamp(fill:.brick))
        }.padding(14).background(Color.white.opacity(0.47))
            .overlay(alignment:.leading) { Rectangle().fill(Color.sea).frame(width:4) }
            .help(item.call+" · "+item.band+" · "+item.grid)
    }
    var exportHeader: some View {
            HStack {
                Text(counted(book.contacts.count,"contact")).font(display(22))
                Spacer()
                if !book.contacts.isEmpty {
                    Button("Export CSV") {
                        exporting = true
                        Task {
                            defer { exporting = false }
                            do {
                                try await DM.saveFile(name:"Grid Locator.csv",data:Data(book.csv.utf8))
                                message = "CSV exported."
                            } catch { message = "Export cancelled or unavailable. You can still copy the CSV." }
                        }
                    }.buttonStyle(Stamp(fill:.brick)).disabled(exporting)
                    Button("Copy CSV") {
                        Task {
                            do { try await DM.copy(book.csv); message = "CSV copied." }
                            catch { message = "Couldn’t copy the CSV. Try exporting instead." }
                        }
                    }
                }
            }
    }
    var logList: some View {
        VStack(spacing:12) {
            exportHeader
            if !message.isEmpty { Text(message).font(type(12)) }
            if book.contacts.isEmpty {
                Spacer()
                Postcard(entry:nil,index:0)
                Text("Your contact log is empty.").font(display(20)).padding(.top,12)
                Button(book.home.isEmpty ? "Set your grid":"Add a contact") { tab = "Map" }
                Spacer()
            } else {
                ScrollView {
                    LazyVStack(spacing:9) {
                        ForEach(book.newestByDate) { item in
                            row(item)
                        }
                    }
                }
            }
        }.padding(.horizontal,22).padding(.bottom,18).frame(maxHeight:.infinity)
    }
    func shade(_ cancel: @escaping () -> Void) -> some View {
        Color.ink.opacity(0.65).onTapGesture(perform:cancel)
    }
    var confirmation: some View {
        let home = confirm == "home"
        let editing = confirm.hasPrefix("edit")
        let id = editing ? String(confirm.dropFirst(4)):confirm
        let item = book.contacts.first { $0.id.uuidString == id }
        return ZStack {
            shade { confirm = "" }
            VStack(spacing:18) {
                Text(home ? "Remove your station grid?" : editing ? "Replace your unfinished entry?" : "Delete this contact?").font(display(22))
                Text(home ? "Your cards will stay in the log." : (item?.call ?? "")+" · "+Days.label(item?.date ?? "")).font(type(14))
                HStack {
                    Button("Cancel") { confirm = "" }
                    Button(home ? "Remove grid":editing ? "Replace and edit":"Delete contact") {
                        if editing, let item {
                            model.change(Draft(item))
                            tab = "Map"
                            confirm = ""
                            message = ""
                        } else {
                            var next = book
                            if home { next.home = ""; next.draft.station = nil }
                            else if let item { next.remove(item.id) }
                            model.save(next) {
                                confirm = ""
                                message = ""
                                if let item, !reduce { tear(item) }
                            }
                        }
                    }.buttonStyle(Stamp(fill:.brick))
                }
            }.padding(30).frame(width:400).background(Paper())
        }
    }
}
