import SwiftUI
import DockMagicKit

struct CronGearsPopup: View {
    let c: PopupContext
    @ObservedObject private var model = Mechanism.shared
    @State private var library = false
    @State private var selectedField: Int?
    @State private var copied = false
    @State private var deleting: UUID?
    @State private var rotation = 0
    @Environment(\.accessibilityReduceMotion) private var reduce
    var book: Journal {
        if !c.isPreview { return model.book }
        if c.previewState == .empty { return Journal() }
        var demo = Demo.book
        if c.previewExample == "Invalid day" { demo.draft = "0 8 31 APR *" }
        return demo
    }
    var showSaved: Bool { library || c.previewExample == "Saved schedules" }
    var body: some View {
        let face = displayFace(c.isPreview,c.previewState,model.face)
        VStack(spacing:10) {
            header
            if face == .ready {
                editor
                wheels
                naming
                if let field = c.previewExample == "Minute choices" ? 0 : selectedField {
                    choices(field)
                } else if showSaved {
                    collection
                } else {
                    TimelineView(minuteTicks) { tick in
                        if let schedule = try? Schedule(book.draft) {
                            RunSheet(schedule:schedule, now:c.isPreview ? Demo.now : max(tick.date,Date()),
                                     zone:c.isPreview ? Demo.zone : .current)
                        } else {
                            syntax
                        }
                    }
                }
            } else {
                message(face == .failed ? "Couldn’t read saved schedules" : "Loading schedules",
                        face == .failed ? "Your library is unchanged." : "Restoring your draft and pinned schedule.")
                if face == .failed { Button("Try again") { model.load() }.buttonStyle(Plate(primary:true)) }
                Spacer()
            }
        }
        .font(.system(size:13,weight:.medium)).foregroundStyle(Color.cream)
        .padding(18).frame(width:c.size.width,height:c.size.height,alignment:.top)
        .background(enamel)
        .overlay(RoundedRectangle(cornerRadius:16).strokeBorder(metal.opacity(0.7),lineWidth:1).padding(5).allowsHitTesting(false))
        .environment(\.locale,Locale(identifier:"en_US"))
        .onChange(of:book.draft) { _,_ in copied = false }
    }
    var header: some View {
        HStack(spacing:9) {
            GearPair(engaged:false).frame(width:33,height:33)
            Text("Cron Gears").font(.system(size:24, weight:.bold, design:.serif))
            Spacer()
            if displayFace(c.isPreview,c.previewState,model.face) == .ready {
                if model.unsaved && !c.isPreview {
                    Button("Save failed · Retry") { model.write() }.buttonStyle(Plate())
                }
                Button {
                    model.book.sound.toggle()
                    if model.book.sound { Detent.shared.click() }
                } label: { Image(systemName:book.sound ? "speaker.wave.1.fill" : "speaker.slash.fill").frame(width:16) }
                    .buttonStyle(Plate()).help(book.sound ? "Mute gear clicks" : "Enable gear clicks")
                    .accessibilityLabel(book.sound ? "Mute gear clicks" : "Enable gear clicks")
                Button {
                    selectedField = nil; library.toggle()
                    deleting = nil
                } label: {
                    Label(showSaved ? "Next runs" : "Saved (\(book.saved.count))",systemImage:showSaved ? "clock" : "bookmark.fill")
                }.buttonStyle(Plate())
            }
        }.frame(height:34)
    }

    var editor: some View {
        VStack(spacing:6) {
            HStack(spacing:9) {
                Image(systemName:"terminal").foregroundStyle(Color.peach)
                TextField("Minute  Hour  Day Month Weekday",text:Binding(get:{book.draft},set:{
                    model.book.draft = String($0.prefix(1024))
                    selectedField = nil; library = false
                })).textFieldStyle(.plain).font(.system(size:19,weight:.semibold,design:.monospaced))
                    .accessibilityLabel("Cron expression")
                Button {
                    let expression = book.draft
                    Task {
                        try? await DM.copy(expression)
                        if expression == book.draft { copied = true }
                    }
                } label: {
                    Label(copied ? "Copied" : "Copy",systemImage:copied ? "checkmark" : "doc.on.doc")
                }.buttonStyle(Plate()).disabled(book.draft.isEmpty)
            }.padding(.leading,13).padding(.trailing,6).frame(height:44).background(Well())
            let parsed = try? Schedule(book.draft)
            HStack(spacing:7) {
                Image(systemName:parsed == nil ? "exclamationmark.triangle.fill" : "clock.fill")
                let explanation = parsed?.explanation ?? issue
                ViewThatFits(in:.vertical) {
                    Text(explanation).fixedSize(horizontal:false,vertical:true)
                    ScrollView { Text(explanation).frame(maxWidth:.infinity,alignment:.leading) }
                }
                Spacer(minLength:0)
            }.font(.system(size:14,weight:.semibold)).foregroundStyle(parsed == nil ? Color(0xffa486) : .patina)
                .frame(height:34).padding(.horizontal,5)
        }
    }
    var issue: String {
        do { _ = try Schedule(book.draft); return "" } catch { return error.localizedDescription }
    }

    var wheels: some View {
        let parts = Schedule.fields(book.draft)
        return VStack(spacing:1) {
            HStack(spacing:0) {
                ForEach(0..<5,id:\.self) { i in
                    GearControl(index:i, token:i < parts.count ? parts[i] : "", rotation:rotation,
                                choose: { selectedField = selectedField == i ? nil : i; library = false }) { steps in
                        guard parts.count <= 5 else { return }
                        model.book.turn(i,by:steps)
                        withAnimation(reduce ? nil : .spring(duration:0.24,bounce:0.19)) {
                            rotation += (i % 2 == 0 ? 1 : -1)*steps
                        }
                        if book.sound { Detent.shared.click() }
                        selectedField = nil; library = false
                    }.disabled(parts.count > 5)
                }
            }.frame(height:142)
            HStack {
                Screw()
                Spacer()
                Text("Drag or click a gear   •   Click its label for options   •   * means any value")
                    .font(.system(size:12)).foregroundStyle(Color.mist)
                Spacer()
                Screw()
            }.padding(.horizontal,12).frame(height:24)
        }.padding(.vertical,5).background(Well())
    }

    func choices(_ field:Int) -> some View {
        VStack(alignment:.leading,spacing:10) {
            HStack {
                Text(Schedule.labels[field] + " options").font(.system(size:17,weight:.bold,design:.serif))
                Spacer()
                Button("Cancel") { selectedField = nil }.buttonStyle(Plate())
            }
            let options = GearChoice.groups[field]
            LazyVGrid(columns:[GridItem(.flexible()),GridItem(.flexible())],spacing:8) {
                ForEach(options.indices,id:\.self) { index in
                    let choice = options[index]
                    Button {
                        model.book.select(choice.token,for:field)
                        withAnimation(reduce ? nil : .spring(duration:0.24,bounce:0.19)) {
                            rotation += field % 2 == 0 ? 1 : -1
                        }
                        if book.sound { Detent.shared.click() }
                        selectedField = nil
                    } label: {
                        HStack {
                            Text(choice.title)
                            Spacer(minLength:3)
                            Text(choice.token).font(.system(size:13,weight:.semibold,design:.monospaced)).foregroundStyle(Color.peach)
                        }.padding(.horizontal,12).frame(height:43).background(Well()).contentShape(Rectangle())
                    }.buttonStyle(.plain)
                }
            }
            Text(["Minutes run from 0 to 59.","Hours run from 0 to 23 in your local time zone.","A month skips any day it doesn't have.","Months run from 1 to 12, starting with January.","Sunday is 0 or 7. Monday is 1 and Saturday is 6."][field])
                .foregroundStyle(Color.mist)
        }.padding(.vertical,4)
    }
    var naming: some View {
        HStack(spacing:9) {
            TextField(book.saved.isEmpty ? "Name your first schedule" : "Schedule name",text:Binding(get:{book.title},set:{ model.book.title = String($0.prefix(64)) }))
                .textFieldStyle(.plain).padding(.horizontal,12).frame(height:34).background(Well())
                .accessibilityLabel("Schedule name")
            if !book.saved.isEmpty {
                Button("New") { model.book.draft = "* * * * *"; model.book.title = ""; selectedField = nil; library = false }
                    .buttonStyle(Plate())
            }
            let update = book.match != nil
            let pin = book.pin == nil
            Button {
                model.book.save()
                selectedField = nil; library = true
                deleting = nil
            } label: {
                Label((update ? "Update" : "Save") + (pin ? " & pin" : ""),systemImage:pin ? "pin.fill" : "bookmark.fill")
            }.buttonStyle(Plate(primary:true)).disabled(!book.canSave)
                .keyboardShortcut("s",modifiers:.command)
        }.frame(height:34)
    }

    var collection: some View {
        VStack(spacing:6) {
            HStack {
                Text("Saved schedules").font(.system(size:17,weight:.bold,design:.serif))
                Spacer()
                Text("Pin one for the Dock countdown").font(.system(size:12)).foregroundStyle(Color.mist)
            }.frame(height:24)
            if book.saved.isEmpty {
                message("No schedules yet","Enter a name above, then choose Save & pin.")
            } else {
                ScrollView {
                    LazyVStack(spacing:5) {
                        ForEach(book.saved) { entry in
                            HStack {
                                Button {
                                    model.book.draft = entry.expression
                                    model.book.title = entry.name
                                    selectedField = nil; library = false
                                    deleting = nil
                                } label: {
                                    VStack(alignment:.leading,spacing:3) {
                                        Text(entry.name).font(.system(size:14, weight:.semibold))
                                        Text(entry.expression).font(.system(size:12,design:.monospaced)).foregroundStyle(Color.mist)
                                    }.lineLimit(1).frame(maxWidth:.infinity,alignment:.leading).contentShape(Rectangle())
                                }.buttonStyle(.plain).help("Load \(entry.name)")
                                if deleting == entry.id {
                                    Button("Cancel") { deleting = nil }.buttonStyle(Plate())
                                    Button("Delete") { model.book.remove(entry); deleting = nil }.buttonStyle(Plate(primary:true))
                                } else {
                                    let pinned = book.pinned == entry.id
                                    Button { model.book.pinned = entry.id } label: {
                                        Label(pinned ? "Pinned" : "Pin",systemImage:pinned ? "pin.fill" : "pin")
                                    }.buttonStyle(Plate(primary:pinned))
                                    Button { deleting = entry.id } label: { Image(systemName:"trash") }
                                        .buttonStyle(Plate()).accessibilityLabel("Delete \(entry.name)")
                                }
                            }.padding(8).background(Well())
                        }
                    }
                }
            }
        }
    }
    var syntax: some View {
        VStack(alignment:.leading,spacing:12) {
            Text("Five fields, separated by spaces").font(.system(size:18,weight:.bold,design:.serif))
            ForEach(0..<5,id:\.self) { i in
                HStack {
                    Text(Schedule.labels[i]).frame(width:90,alignment:.leading).foregroundStyle(Color.peach)
                    Text(["0–59","0–23, in local time","1–31, depending on the month","1–12 or Jan–Dec","0–7 or Sun–Sat. Both 0 and 7 mean Sunday."][i])
                }
            }
            Text("Use * for any value, commas for lists, a dash for ranges and / for steps. For example, */15 in the minute field means every 15 minutes.")
                .foregroundStyle(Color.mist).fixedSize(horizontal:false,vertical:true)
        }.padding(16).frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.leading).background(Well())
    }
    func message(_ title: String,_ hint:String) -> some View {
        VStack(spacing:9) {
            GearPair(engaged:false).frame(width:68,height:68)
            Text(title).font(.system(size:20,weight:.bold,design:.serif))
            Text(hint).foregroundStyle(Color.mist)
        }.frame(maxWidth:.infinity,maxHeight:.infinity)
    }
}

struct Plate: ButtonStyle {
    var primary = false
    @Environment(\.isEnabled) var enabled
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.font(.system(size:13,weight:.semibold))
            .padding(.horizontal,10).frame(height:30)
            .foregroundStyle(primary ? .ink : Color.cream)
            .background(RoundedRectangle(cornerRadius:7).fill(primary ? Color.peach : Color(0x274043)))
            .overlay(RoundedRectangle(cornerRadius:7).strokeBorder(Color.cream.opacity(0.19)))
            .opacity(!enabled ? 0.58 : configuration.isPressed ? 0.73 : 1)
    }
}
struct Well: View {
    var body: some View {
        RoundedRectangle(cornerRadius:10).fill(Color.ink.opacity(0.84))
            .overlay(RoundedRectangle(cornerRadius:10).strokeBorder(Color.peach.opacity(0.27)))
    }
}

struct GearControl: View {
    let index: Int
    let token: String
    let rotation: Int
    let choose: () -> Void
    let turn: (Int)->Void
    @Environment(\.accessibilityReduceMotion) var reduceMotion
    @State private var dragStep = 0
    @State private var hover = false
    var label: String { Schedule.labels[index] }
    var body: some View {
        let alt = index % 2 == 1
        let ok = (try? Schedule.parse(token,index:index)) != nil
        let value = !ok ? "?" : token.count > 5 || (token.count > 3 && token.contains(where: { $0.isLetter })) ? (token.contains(",") ? "List" : "Set") : token
        VStack(spacing:2) {
            ZStack {
                Wheel(turns:Double(alt ? -rotation : rotation),alternate:alt)
                    .frame(width:112,height:112)
                    .shadow(color:hover ? Color.peach.opacity(0.46) : .black.opacity(0.7),radius:hover ? 4 : 2,y:2)
                Text(value)
                    .font(.system(size:value.count == 1 ? 28 : value.count == 2 ? 23 : 17,weight:.bold,design:.serif))
                    .monospacedDigit().foregroundStyle(ok ? Color.cream : Color(0xff896d))
                    .shadow(color:.black,radius:0.5,y:-1)
                    .lineLimit(1).minimumScaleFactor(0.64).frame(width:42)
                    .offset(y:value == "*" ? 5 : 0)
                    .contentTransition(.numericText())
                    .animation(reduceMotion ? nil : .easeOut(duration:0.16),value:value)
            }.frame(width:101,height:112).contentShape(Rectangle())
                .onHover { hover = $0 }
                .gesture(DragGesture(minimumDistance:3,coordinateSpace:.local)
                    .onChanged { value in
                        let t = value.translation
                        let step = Int((abs(t.width) > abs(t.height) ? t.width : -t.height)/15)
                        if step != dragStep { turn(step-dragStep); dragStep = step }
                    }.onEnded { _ in dragStep = 0 }
                    .exclusively(before:TapGesture().onEnded { turn(1) }))
                .accessibilityLabel("\(label) \(token)").accessibilityAdjustableAction { turn($0 == .increment ? 1 : -1) }
                .help("\(label)   \(token)   •   Drag right or up to increase")
            HStack(spacing:0) {
                arrow(-1)
                Button(action: choose) {
                    HStack(spacing:1) {
                        Text(label).font(.system(size:11,weight:.semibold)).fixedSize()
                        Image(systemName:"chevron.down").font(.system(size:10,weight:.semibold)).foregroundStyle(Color.peach)
                    }.frame(width:61,height:24).contentShape(Rectangle())
                }.buttonStyle(.plain).help("Choose a pattern for " + label.lowercased())
                arrow(1)
            }.frame(height:24)
        }.frame(width:101)
    }
    func arrow(_ n:Int) -> some View {
        Button { turn(n) } label: {
            Image(systemName:n > 0 ? "chevron.right" : "chevron.left")
                .font(.system(size:12,weight:.bold)).foregroundStyle(Color.peach)
                .frame(width:20,height:24).contentShape(Rectangle())
        }.buttonStyle(.plain).accessibilityLabel((n > 0 ? "Increase " : "Decrease ") + label.lowercased())
    }
}

struct RunSheet: View {
    let schedule: Schedule
    let now: Date
    let zone: TimeZone
    func formatter(_ zone: TimeZone) -> DateFormatter {
        let f = DateFormatter()
        f.locale = Locale(identifier:"en_US_POSIX")
        f.timeZone = zone
        f.dateFormat = "EEE, MMM dd yyyy"
        return f
    }
    var body: some View {
        let local = formatter(zone)
        let universal = formatter(TimeZone(secondsFromGMT:0)!)
        let times = schedule.next(after:now,zone:zone)
        VStack(spacing:2) {
            HStack {
                Text("Next ten runs").font(.system(size:17,weight:.bold,design:.serif))
                Spacer()
                Image(systemName:"globe").foregroundStyle(Color.patina)
                Text(zone.identifier.replacingOccurrences(of:"_",with:" ")).font(.system(size:12)).foregroundStyle(Color.mist)
            }.lineLimit(1).frame(height:22)
            HStack(spacing:0) {
                Text("Local time").frame(width:238,alignment:.leading)
                Text("UTC").frame(width:222,alignment:.leading)
            }.font(.system(size:12,weight:.bold)).foregroundStyle(Color.peach).padding(.leading,30)
                .frame(maxWidth:.infinity,alignment:.leading).frame(height:17)
            ForEach(times.indices,id:\.self) { i in
                HStack(spacing:0) {
                    Text(String(i+1)).frame(width:30).font(.system(size:11,weight:.medium))
                        .foregroundStyle(i == 0 ? Color.patina : Color.mist)
                    stamp(times[i],local,first:i == 0).frame(width:238,alignment:.leading)
                    stamp(times[i],universal,first:i == 0)
                    Spacer(minLength:0)
                }
                .frame(maxHeight:.infinity)
                .background(RoundedRectangle(cornerRadius:4).fill(i == 0 ? Color.patina.opacity(0.15) : Color.black.opacity(i%2 == 0 ? 0.17 : 0)))
            }
        }.monospacedDigit().lineLimit(1)
    }
    func stamp(_ date:Date,_ formatter:DateFormatter,first:Bool) -> some View {
        let parts = formatter.calendar.dateComponents(in:formatter.timeZone,from:date)
        return HStack(spacing:10) {
            Text(formatter.string(from:date)).frame(width:133,alignment:.leading)
            Text(String(format:"%02d:%02d",parts.hour!,parts.minute!)).font(.system(size:13,weight:.bold,design:.monospaced))
        }.font(.system(size:13,weight:.medium)).foregroundStyle(first ? Color.patina : Color.cream)
    }
}
