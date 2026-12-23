import SwiftUI
import DockMagicKit

struct Fastener: ButtonStyle {
    var paint: Color = .iron
    var tall: CGFloat = 28
    @Environment(\.isEnabled) var enabled
    func makeBody(configuration: Configuration) -> some View {
        let down = configuration.isPressed
        let key = RoundedRectangle(cornerRadius:5)
        configuration.label.font(.sign(13,.bold)).lineLimit(1)
            .padding(.horizontal,9).frame(minWidth:28,minHeight:tall)
            .foregroundStyle(paint == .enamel || paint == .paper ? Color.ink : Color.white)
            .background(key.fill(paint).overlay(key.fill(LinearGradient(colors:down ?
                [.black.opacity(0.32),.clear] : [.white.opacity(0.12),.clear,.black.opacity(0.08)],startPoint:.top,endPoint:.bottom)))
                .overlay(key.strokeBorder(.white.opacity(0.21)))
                .shadow(color:.black.opacity(down ? 0 : 0.5),radius:0.4,y:1.5))
            .contentShape(key).opacity(enabled ? 1 : 0.52)
    }
}

struct Key: View {
    let icon: String
    let label: String
    var color: Color = .iron
    var action: () -> Void
    var body: some View {
        Button(action:action) {
            Image(systemName:icon).frame(width:11).accessibilityLabel(label)
        }.buttonStyle(Fastener(paint:color)).help(label)
    }
}

struct HeatFlagPopup: View {
    let c: PopupContext
    @ObservedObject private var model = HeatLog.shared
    @State private var now = Date()
    @State private var picker: DateChoice?
    @State private var deletion: Reading?
    @FocusState private var field: Int?
    private var face: Face { Face(c.isPreview,c.previewState,c.previewExample,model) }
    private var day: Date { c.isPreview ? (face.latest?.date ?? now) : (model.focusDay ?? now) }
    private var draft: Draft { face.book.draft }
    private var rows: [Reading] { face.book.day(day) }

    var body: some View {
        ZStack {
            Steel(radius:15)
            VStack(spacing:10) {
                HeaderRail(title:"Heat Flag")
                mast
                if face.phase == .ready {
                    form
                    ledger
                } else {
                    blocked
                }
                footer
            }.padding(16)
            .disabled(picker != nil || deletion != nil)
            if let choice = picker ?? (c.isPreview && c.previewExample == "Reading time" ? DateChoice(date:now,timed:true) : nil) {
                Color.black.opacity(0.72)
                CalendarBoard(choice:choice) { selected in
                    if choice.timed {
                        var next = draft
                        next.date = selected
                        model.update(next)
                    } else { show(selected ?? Date()) }
                    picker = nil
                } cancel: { picker = nil }
            }
            if let item = deletion {
                Color.black.opacity(0.72)
                VStack(spacing:16) {
                    HeaderRail(title:"Delete reading?")
                    Text(Days.format(item.date,"MMM d, yyyy  ·  HH:mm") + "   /   " + item.display)
                        .font(.sign(19)).foregroundStyle(Color.paper)
                    Text("This removes the reading from the log.").foregroundStyle(Color.paper)
                    HStack(spacing:14) {
                        Button("Keep reading") { deletion = nil }.buttonStyle(Fastener())
                        Button("Delete reading") { model.delete(item.id); deletion = nil }
                            .buttonStyle(Fastener(paint:Color(0xb72c25)))
                    }
                }.padding(20).frame(width:365).background(Steel())
            }
        }.frame(width:c.size.width,height:c.size.height)
            .environment(\.locale,Locale(identifier:"en_US"))
            .onReceive(NotificationCenter.default.publisher(for:.NSCalendarDayChanged)) { _ in now = Date() }
            .onReceive(NotificationCenter.default.publisher(for:.NSSystemTimeZoneDidChange)) { _ in now = Date() }
    }

    private var mast: some View {
        let r = face.latest
        return HStack(spacing:16) {
            Pennant(reading:r,prompt:face.phase == .ready ? "Heat index" : face.prompt,
                    fontSize:r == nil ? 24 : 48,travel:36,preview:c.isPreview,now:now)
                .frame(width:190,height:100)
            VStack(alignment:.leading,spacing:4) {
                Text(r == nil ? "SITE LOG" : "LATEST HEAT INDEX").tracking(1.2).font(.sign(12)).foregroundStyle(Color.enamel)
                HStack(spacing:6) {
                    if r?.band.urgent == true { Image(systemName:"exclamationmark.triangle.fill").font(.system(size:21)) }
                    Text(r?.band.rawValue ?? face.status).font(.sign(28,.black)).minimumScaleFactor(0.8).lineLimit(1)
                }.foregroundStyle(r?.band.highlight ?? Color.paper)
                if let r {
                    Text(Days.label(r.date,now:now) + " at " + Days.format(r.date,"HH:mm")).font(.system(size:13,weight:.medium))
                } else {
                    Text(face.phase == .ready ? "Enter your first meter reading below." :
                            face.phase == .failed ? "Your saved log is protected." : "Reading local entries.")
                        .font(.system(size:13)).fixedSize(horizontal:false,vertical:true)
                }
            }.foregroundStyle(Color.paper).frame(maxWidth:.infinity,alignment:.leading)
        }.padding(.horizontal,6)
    }

    private func input(_ name: String, _ key: WritableKeyPath<Draft,String>, _ id: Int) -> some View {
        VStack(alignment:.leading,spacing:4) {
            Text(name).tracking(0.4).font(.sign(12))
            TextField("",text:Binding(get:{draft[keyPath:key]},set:{ text in
                var next = draft
                if text.utf8.count > 256 {
                    next[keyPath:key] = ""
                    model.update(next)
                    model.notice = "That entry is too long. Paste just the meter value."
                } else {
                    next[keyPath:key] = text
                    model.update(next)
                }
            }),prompt:Text(id == 1 ? "Temp" : "Humidity").foregroundColor(.gray).font(.sign(15,.medium)))
                .textFieldStyle(.plain).font(.sign(21,.bold)).monospacedDigit()
                .padding(.horizontal,8).frame(height:36)
                .background(RoundedRectangle(cornerRadius:4).fill(Color(0xfffdf6)))
                .overlay(RoundedRectangle(cornerRadius:4).strokeBorder(field == id ? Color(0xb27808) : Color(0xb8b4a4),lineWidth:1.5))
                .focused($field,equals:id).accessibilityLabel(name)
                .onSubmit { if id == 1 { field = 2 } else { submit() } }
        }
    }
    private func submit() {
        if let entry = draft.reading(at:Date()) { model.record(entry); field = nil }
        else { model.notice = draft.problem(at:Date()) }
    }

    private var form: some View {
        VStack(spacing:9) {
            HStack(spacing:8) {
                Text(draft.edit == nil ? "NEW READING" : "EDIT READING").font(.sign(15,.black))
                Spacer()
                if draft.started {
                    Button(draft.edit == nil ? "Clear" : "Cancel edit") { model.update(Draft(unit:draft.unit)); field = nil }
                        .buttonStyle(Fastener(tall:24))
                }
                Button {
                    field = nil
                    picker = DateChoice(date:draft.date ?? Date(),timed:true)
                } label: {
                    HStack(spacing:5) {
                        Image(systemName:"calendar")
                        Text(draft.date.map{Days.format($0,"MMM d, yyyy  HH:mm")} ?? "Now")
                    }
                }.buttonStyle(Fastener(tall:24)).help("Choose the time of the reading")
            }
            HStack(alignment:.bottom,spacing:8) {
                input("AIR TEMP",\.air,1)
                HStack(spacing:2) {
                    ForEach(Scale.allCases,id:\.self) { u in
                        Button(u.rawValue) {
                            var next = draft
                            next.unit = u
                            model.update(next)
                        }.buttonStyle(Fastener(paint:u == draft.unit ? .enamel : .iron,tall:36))
                    }
                }
                input("HUMIDITY %",\.humidity,2)
                Button(draft.edit == nil ? "Log reading" : "Save edit",action:submit)
                    .buttonStyle(Fastener(paint:.enamel,tall:36)).disabled(draft.problem(at:Date()) != nil)
            }
            HStack(spacing:6) {
                if let issue = model.writeIssue {
                    Text(issue).foregroundStyle(Color(0x8c241c))
                    Spacer()
                    Button("Retry") { model.queueSave() }.buttonStyle(Fastener(tall:22))
                } else if let msg = model.notice {
                    Text(msg)
                } else if let result = draft.reading(at:Date()) {
                    Text("Heat index").foregroundStyle(Color.iron)
                    Text(result.display + "  ·  " + result.band.rawValue).fontWeight(.black)
                } else if draft.started {
                    Text(draft.problem(at:Date()) ?? "").foregroundStyle(Color(0x8c241c))
                } else {
                    Text("Use the air temperature and relative humidity from your meter.")
                }
                Spacer(minLength:0)
            }.font(.system(size:12,weight:.medium)).frame(height:20)
        }.foregroundStyle(Color.ink).padding(12)
            .background(RoundedRectangle(cornerRadius:8).fill(LinearGradient(colors:[.paper,Color(0xe4dcc8)],startPoint:.top,endPoint:.bottom)))
            .tint(.ink)
    }

    private func show(_ date: Date) {
        now = Date()
        model.focusDay = Days.calendar.isDateInToday(date) ? nil : date
        model.notice = nil
    }
    private func turn(_ n: Int) {
        if let d = Days.calendar.date(byAdding:.day,value:n,to:day), Days.valid(d) { show(d) }
    }
    private var ledger: some View {
        let visible = rows
        return VStack(spacing:8) {
            HStack(spacing:6) {
                Key(icon:"chevron.left",label:"Previous day") { turn(-1) }
                Button {
                    field = nil
                    picker = DateChoice(date:day,timed:false)
                } label: {
                    HStack(spacing:5) {
                        Image(systemName:"calendar")
                        Text(Days.label(day,now:now))
                    }
                }.buttonStyle(Fastener())
                Key(icon:"chevron.right",label:"Next day") { turn(1) }.disabled(model.focusDay == nil)
                Spacer(minLength:0)
                Button("Day CSV") { model.export(visible,date:day) }
                    .buttonStyle(Fastener()).disabled(visible.isEmpty || model.exporting)
                Button("All CSV") { model.export(face.book.rows,date:nil) }
                    .buttonStyle(Fastener()).disabled(face.book.rows.isEmpty || model.exporting)
            }
            HStack {
                Text("DAILY LOG").tracking(1).font(.sign(12)).foregroundStyle(Color.enamel)
                Text(Days.count(visible.count)).font(.sign(12,.medium))
                Spacer()
                Text("Air   /   Humidity").frame(width:117)
                Text("Heat index").frame(width:88)
                Spacer().frame(width:62)
            }.font(.sign(12,.bold)).foregroundStyle(Color.paper)
            if visible.isEmpty {
                VStack(spacing:9) {
                    Stripes().frame(height:7)
                    Text("No readings for " + Days.format(day,"MMM d, yyyy")).font(.sign(17))
                    Text("Choose a time above to log a reading for this day.").font(.system(size:12))
                    Stripes().frame(height:7)
                }.padding(.horizontal,14).frame(maxWidth:.infinity,maxHeight:.infinity)
                    .foregroundStyle(Color.paper).background(Steel(radius:7))
            } else {
                ScrollView {
                    LazyVStack(spacing:0) {
                        ForEach(visible) { row in rowView(row) }
                    }
                }.background(RoundedRectangle(cornerRadius:6).fill(Color.paper))
            }
        }.frame(maxHeight:.infinity)
    }
    private func rowView(_ r: Reading) -> some View {
        HStack(spacing:0) {
            Text(Days.format(r.date,"HH:mm")).font(.sign(16,.bold)).monospacedDigit()
            Spacer()
            Text(r.airLabel + "   /   " + r.rhLabel).font(.sign(14,.semibold)).frame(width:125)
            ZStack {
                Sail().fill(r.band.paint)
                Text(r.display).font(.sign(15,.black)).foregroundStyle(r.band.lettering).padding(.trailing,10)
            }.frame(width:72,height:27).help(r.band.rawValue)
            Spacer().frame(width:14)
            Key(icon:"pencil",label:"Edit reading") {
                if draft.started { model.notice = "Finish or clear the current reading before editing." }
                else { model.update(Draft(r)); field = 1 }
            }
            Spacer().frame(width:5)
            Key(icon:"trash",label:"Delete reading") { field = nil; deletion = r }
        }.padding(.horizontal,10).frame(height:41).foregroundStyle(Color.ink)
            .overlay(alignment:.bottom) { Rectangle().fill(Color.ink.opacity(0.17)).frame(height:1) }
    }
    private var blocked: some View {
        VStack(spacing:18) {
            Stripes().frame(height:14)
            Spacer()
            Image(systemName:face.phase == .failed ? "lock.doc" : "doc.text").font(.system(size:38,weight:.bold))
            Text(face.phase == .failed ? "Couldn’t open the daily log" : "Opening the daily log").font(.sign(23))
            Text(face.phase == .failed ? "Changes are paused so the original entries stay intact." : "The entry form will open when your readings are ready.")
                .font(.system(size:14)).multilineTextAlignment(.center)
            if face.phase == .failed {
                Button("Try again") { Task { await model.load() } }.buttonStyle(Fastener(paint:.enamel,tall:34))
            }
            Spacer()
            Stripes().frame(height:14)
        }.padding(18).frame(maxWidth:.infinity).foregroundStyle(Color.ink)
            .background(RoundedRectangle(cornerRadius:8).fill(Color.paper))
    }
    private var footer: some View {
        HStack(spacing:11) {
            Image(systemName:"sun.max.fill").font(.system(size:22)).foregroundStyle(Color.enamel)
            VStack(alignment:.leading,spacing:3) {
                Text("Heat index assumes shade. Full sun can add up to 15°F.")
                Text("A low reading does not prove conditions are safe.")
            }.foregroundStyle(Color.paper).font(.system(size:12,weight:.medium))
            Spacer(minLength:0)
        }.padding(.horizontal,5)
    }
}
