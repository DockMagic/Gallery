import DockMagicKit
import SwiftUI

enum Editing { case raceDay, goal, recent }

struct RaceSplitsPopup: View {
    let c: PopupContext
    @ObservedObject private var store = RaceStore.shared
    @State private var editing: Editing?
    @State private var savingFile = false
    @State private var exportStatus = ""
    var body: some View {
        let (p, phase) = store.display(c.isPreview,c.previewState,c.previewExample)
        let editor: Editing? = c.isPreview ?
            (c.previewExample == "Calendar" ? .raceDay : c.previewExample == "Time" ? .goal : nil) : editing
        ZStack {
            Weave()
            HStack(spacing: 16) {
                VStack(spacing: 0) {
                    BibTop(title: "Race Splits", big: true).frame(height: 54)
                    if phase == .ready {
                        form(p)
                    } else {
                        Spacer()
                        Image(systemName:"figure.run").font(.system(size:68,weight:.black))
                        Text(phase == .failed ? "Couldn’t read your race" : "Opening your race")
                            .font(.bib(32)).padding(.vertical,8)
                        if phase == .failed {
                            Text("Your saved plan is untouched.").font(.body)
                            Button("Try again") { Task { await store.load() } }
                                .buttonStyle(TicketButton(active:true)).padding(.top,12)
                        }
                        Spacer()
                        Checks().frame(height: 27)
                    }
                }
                .frame(maxWidth:.infinity,maxHeight:.infinity)
                .background(Stock())
                .clipShape(RoundedRectangle(cornerRadius: 9))
                .overlay(RoundedRectangle(cornerRadius: 9).strokeBorder(.white.opacity(0.35)))
                Wristband(plan:p, phase:phase, preview: c.isPreview && c.previewExample == "Unrolling" ? 0.53 : nil) { value in change(p, \.miles, value) }
                    .frame(width: 238)
            }.padding(16)
                .disabled(editor != nil)
            if let editor {
                Color.ink.opacity(0.59).onTapGesture { editing = nil }
                VStack(spacing: 14) {
                    BibTop(title: editor == .raceDay ? "Race day" : editor == .goal ? "Goal time" : "Recent time", big:true)
                        .frame(height: 46)
                    if editor == .raceDay {
                        CalendarPicker(day: p.day) { value in
                            change(p, \.day, value, deleting: value == nil)
                            editing = nil
                        } cancel: { editing = nil }
                    } else {
                        let field: WritableKeyPath<Plan,Int?> = editor == .goal ? \.goal : \.result
                        ClockPicker(seconds: p[keyPath:field]) { value in
                            change(p, field, value, deleting: value == nil)
                            editing = nil
                        } cancel: { editing = nil }
                    }
                }.frame(width: 346).background(Stock())
                    .clipShape(RoundedRectangle(cornerRadius: 10))
            }
        }.foregroundStyle(Color.ink).environment(\.colorScheme, .light)
            .environment(\.locale, Locale(identifier: "en_US"))
            .font(.stamp(13)).lineLimit(1)
    }
    func change<T>(_ p: Plan, _ field: WritableKeyPath<Plan,T>, _ value: T, deleting: Bool = false) {
        guard !c.isPreview else { return }
        var new = p
        new[keyPath:field] = value
        store.edit(new, deleting: deleting)
        exportStatus = ""
    }

    private func form(_ p: Plan) -> some View {
        let band = p.band
        let days = p.day?.days(from:store.now)
        return VStack(spacing: 0) {
            distance(p, recent:false)
            Spacer(minLength: 4)
            HStack(spacing: 10) {
                Button { editing = .goal } label: {
                    VStack(alignment:.leading,spacing: -2) {
                        HStack {
                            Text("GOAL TIME")
                            Image(systemName:"pencil").font(.system(size:12,weight:.bold))
                        }.foregroundStyle(Color.brick)
                        Text(p.goal.map(Band.clock) ?? "Set goal")
                            .font(.bib(57)).minimumScaleFactor(0.60)
                    }.frame(maxWidth:.infinity, alignment:.leading).contentShape(Rectangle())
                }.buttonStyle(.plain)
                VStack(alignment:.trailing, spacing: 0) {
                    Text(p.miles ? "AVG PACE / MI" : "AVG PACE / KM")
                    Text(band?.pace ?? "—").font(.bib(45)).minimumScaleFactor(0.55)
                        .foregroundStyle(Color.brick)
                }.frame(width: 114,alignment:.trailing)
            }.frame(height: 79)
            Spacer(minLength: 4)
            HStack {
                Button { editing = .raceDay } label: {
                    Label(p.day?.label ?? "Choose race day",systemImage:"calendar")
                        .frame(minWidth: 128)
                }.buttonStyle(TicketButton())
                Spacer()
                if let days {
                    Text(days < 0 ? "Race over" : days == 0 ? "Race day today" :
                         days == 1 ? "Tomorrow" : "\(days) days left")
                        .font(.stamp(17)).foregroundStyle(days <= 1 ? Color.brick : .ink)
                }
            }
            Spacer(minLength: 6)
            Tear()
            Spacer(minLength: 5)
            PaceSlider(value: Binding(get:{ p.bias }, set:{ change(store.plan, \.bias, $0) }))
            Spacer(minLength: 5)
            Tear()
            Spacer(minLength: 5)
            distance(p, recent:true)
            Spacer(minLength: 6)
            HStack(spacing: 6) {
                Button { editing = .recent } label: {
                    Label(p.result.map(Band.clock) ?? "Set time",systemImage:"stopwatch")
                }.buttonStyle(TicketButton())
                Image(systemName:"arrow.right")
                if let prediction = p.prediction {
                    Text(Band.clock(prediction)).font(.bib(25))
                    Spacer(minLength: 0)
                    Button("Use as goal") { change(p, \.goal, prediction) }
                        .buttonStyle(TicketButton(active:true))
                } else {
                    Text(p.result == nil ? "Predict your finish" : p.previous == nil || p.km == nil ?
                         "Check distances" : "Outside time range")
                        .font(.stamp(15))
                    Spacer()
                }
                if p.result != nil || !p.previousKM.isEmpty {
                    Button {
                        var clean = p
                        clean.result = nil
                        clean.previousKM = ""
                        clean.recent = .ten
                        store.edit(clean, deleting:true)
                    } label: { Image(systemName:"trash").accessibilityLabel("Delete recent result") }
                    .buttonStyle(TicketButton())
                }
            }.frame(height: 31)
            Spacer(minLength: 5)
            HStack {
                Text("Riegel  ·  time × (goal km / recent km) ^ 1.06").font(.system(size: 12,weight:.medium))
                Spacer()
            }
            Spacer(minLength: 5)
            Tear()
            Spacer(minLength: 5)
            footer(p)
        }.padding(.horizontal, 17).padding(.vertical, 13)
    }
    func footer(_ p: Plan) -> some View {
        HStack(spacing: 6) {
            if store.saveError {
                Text("Changes aren’t saved").foregroundStyle(Color.brick)
                Button("Retry") { store.persist() }.buttonStyle(TicketButton(active:true))
            } else if store.tooLong {
                Text("Distance is too long. Shorten the entry.")
                Button("OK") { store.tooLong = false }.buttonStyle(TicketButton())
            } else {
                if let undo = store.undo {
                    Button("Undo delete") { store.edit(undo) }.buttonStyle(TicketButton())
                } else if p != Plan() {
                    Button("Clear plan") { store.edit(Plan(), deleting:true); exportStatus = "" }
                        .buttonStyle(TicketButton())
                }
                Spacer(minLength: 0)
                if !exportStatus.isEmpty { Text(exportStatus).font(.stamp(12)) }
                if let band = p.band {
                    Button {
                        savingFile = true
                        exportStatus = ""
                        Task {
                            defer { savingFile = false }
                            do {
                                try await DM.saveFile(name:"Race Splits.txt", data: Data(band.export(day:p.day).utf8))
                                exportStatus = "Saved"
                            } catch DMError.cancelled { }
                            catch DMError.permissionDenied { exportStatus = "Allow file saving" }
                            catch { exportStatus = "Save failed" }
                        }
                    } label: {
                        Label(savingFile ? "Saving" : "Save band .txt",systemImage:"arrow.down.doc.fill")
                            .frame(minHeight: 31)
                    }.buttonStyle(TicketButton(active:true,red:true)).disabled(savingFile)
                } else { Text(p.km == nil ? "Check your distance" : "Set a goal to save a band") }
            }
        }.frame(height: 34)
    }
    private func distance(_ p: Plan, recent: Bool) -> some View {
        let choice: WritableKeyPath<Plan,Event> = recent ? \.recent : \.event
        let field: WritableKeyPath<Plan,String> = recent ? \.previousKM : \.custom
        let current = p[keyPath:choice]
        let km = current.km(p[keyPath:field])
        return VStack(spacing: 5) {
            HStack {
                Text(recent ? "RECENT RESULT" : "RACE DISTANCE").tracking(0.8)
                Spacer(minLength:4)
                if current == .custom {
                    if km == nil { Text("0.1–1000 km").foregroundStyle(Color.brick).font(.stamp(12)) }
                    TextField("km",text:Binding(get: { p[keyPath:field] },set: { change(store.plan, field, $0) }))
                        .textFieldStyle(.plain).multilineTextAlignment(.trailing)
                        .padding(.horizontal,5).frame(width:90,height:24)
                        .background(.white,in: RoundedRectangle(cornerRadius:4))
                        .overlay(RoundedRectangle(cornerRadius:4).strokeBorder(km == nil ? Color.brick : .ink))
                        .accessibilityLabel(recent ? "Recent kilometres" : "Goal kilometres")
                    if km != nil { Text("km") }
                } else if let km { Text(Band.number(km)+" km").font(.stamp(15)) }
            }.frame(height: 24)
            HStack(spacing: 5) {
                ForEach(Event.allCases,id:\.self) { e in
                    Button { change(p,choice,e) } label: {
                        Text(e.rawValue).frame(maxWidth:.infinity)
                    }.buttonStyle(TicketButton(active: e == current))
                }
            }
        }
    }
}

struct PaceSlider: View {
    @Binding var value: Int
    var body: some View {
        VStack(spacing: 2) {
            HStack {
                Text("TIME PER HALF").tracking(0.7)
                Spacer()
                Text("1st  \(50-value)%    /    2nd  \(50+value)%").font(.stamp(15))
            }
            GeometryReader { g in
                let span = max(1,g.size.width - 20)
                let x = 10 + span * CGFloat(value+10)/20
                ZStack(alignment:.leading) {
                    Capsule().fill(Color.ink).frame(height: 5)
                    ForEach(0..<21,id:\.self) { i in
                        Rectangle().fill(Color.ink).frame(width: 1.5,height:i%5 == 0 ? 13 : 8)
                            .offset(x: 9+span*CGFloat(i)/20)
                    }
                    Circle().fill(Color.vermilion.gradient).frame(width:20,height:20)
                        .overlay(Circle().strokeBorder(.white,lineWidth:2))
                        .shadow(color:.ink.opacity(0.45),radius:1,y:1)
                        .offset(x:x-10)
                }.frame(height:26).contentShape(Rectangle())
                    .gesture(DragGesture(minimumDistance:0).onChanged { event in
                        let ratio = min(1,max(0,(event.location.x-10)/span))
                        let next = Int((ratio*20).rounded())-10
                        if next != value { value = next }
                    })
            }.frame(height:26)
                .accessibilityElement().accessibilityLabel("Time per half")
                .accessibilityValue("\(50-value) and \(50+value) percent")
                .accessibilityAdjustableAction { dir in value = min(10,max(-10,value+(dir == .increment ? 1 : -1))) }
            HStack {
                ForEach([-1,0,1],id:\.self) { sign in
                    Button { value = sign*3 } label: {
                        Text(sign < 0 ? "Negative" : sign == 0 ? "Even" : "Positive")
                            .frame(maxWidth: .infinity, minHeight:20,alignment: sign < 0 ? .leading : sign == 0 ? .center : .trailing)
                            .foregroundStyle(value.signum() == sign ? Color.brick : .ink)
                            .contentShape(Rectangle())
                    }.buttonStyle(.plain)
                }
            }
        }
    }
}
