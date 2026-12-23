import DockMagicKit
import SwiftUI

struct GutDiaryPopup: View {
    let c: PopupContext
    @ObservedObject var model = DiaryModel.shared
    @State private var window = ReportWindow()
    @State private var fixedTime: Int?
    @State private var type = 0
    @State private var urgency: Urgency = .none
    @State private var blood = false
    @State private var pain = false
    @State private var editID: UUID?
    @State private var removal: Record?
    @State private var picker = false
    @State private var warning = ""
    @State private var copied = false

    init(c: PopupContext) {
        self.c = c
        if c.isPreview && c.previewExample == "Earlier weeks" {
            let current = Days.adding(60,to:Sample.today)
            var history = ReportWindow()
            history.pick(Sample.today,today:current)
            history.select(Days.adding(-12,to:Sample.today),today:current)
            _window = State(initialValue:history)
        }
    }
    var today: Date {
        if !c.isPreview { return model.today }
        return c.previewExample == "Earlier weeks" ? Days.adding(60,to:Sample.today) : Sample.today
    }
    var selected: Date { window.selected(today:today) }
    var editing: Bool { editID != nil || (c.isPreview && c.previewExample == "Edit entry") }
    var phase: Phase {
        if !c.isPreview { return model.ledger.phase }
        return c.previewState == .failed ? .failed : c.previewState == .loading ? .loading : .ready
    }
    var records: [Record] {
        if c.isPreview { return c.previewState == .empty || phase != .ready ? [] : Sample.records(c.previewExample) }
        return model.ledger.records
    }
    var end: Date { window.end(today:today) }
    var now: Date { c.isPreview ? Days.time(today,minute:1032) : Days.local() }
    var activeType: Int { c.isPreview && phase == .ready && c.previewState != .empty ? 4 : type }
    var body: some View {
        let report = Report(records,ending:end)
        ZStack {
            Teak(radius:20)
            VStack(spacing:9) {
                editor
                history(report)
            }.padding(11)
                .disabled(phase != .ready || model.busy || removal != nil || picker)
            if phase != .ready {
                veil
                VStack(spacing:12) {
                    Star().fill(Color.rust).frame(width:36,height:36)
                    Text(phase == .failed ? "Couldn’t open Gut Diary" : "Opening Gut Diary")
                        .font(.custom("Georgia-Bold",size:20))
                    Text(phase == .failed ? "Your saved file has been left untouched." : "Reading entries on this Mac.")
                    if phase == .failed {
                        Button { Task { await model.start(retry:true) } } label: {
                            Text("Try again").frame(width:112,height:34)
                        }.buttonStyle(Key.green)
                    }
                }.padding(28).background(Porcelain())
            } else if let entry = removal {
                veil.onTapGesture { removal = nil }
                VStack(spacing:14) {
                    Text("Delete this entry?").font(.custom("Georgia-Bold",size:20))
                    Text(Days.format(entry.date,"MMM d, yyyy  ·  HH:mm") + "  ·  Type \(entry.type)")
                    HStack(spacing:10) {
                        Button { removal = nil } label: { Text("Cancel").frame(width:90,height:32) }.buttonStyle(Key())
                        Button {
                            Task {
                                let ok = await model.commit(entry,deleting:true)
                                if ok {
                                    if editID == entry.id { reset() }
                                    copied = false
                                }
                                removal = nil
                            }
                        } label: { Text("Delete").frame(width:90,height:32) }.buttonStyle(Key.red)
                    }.disabled(model.busy)
                }.padding(26).background(Porcelain())
            } else if picker || (c.isPreview && c.previewExample == "Choose time") {
                veil.onTapGesture { picker = false }
                DatePanel(date:Days.time(selected,minute:fixedTime ?? Days.minute(now)),today:today) { date in
                    if let date {
                        window.pick(date,today:today)
                        fixedTime = Days.minute(date)
                        clearFeedback()
                    }
                    picker = false
                }
            }
        }
        .font(roundFont(13,.semibold)).foregroundStyle(Color.ink)
        .frame(width:668,height:646)
        .task { if !c.isPreview { await model.start() } }
        .onChange(of:c.isKey) { _,key in if key { model.syncDay() } }
        .onChange(of:model.today) { _,_ in
            window.showToday()
            // Do not let an edit of an older record silently acquire today's date.
            if editing { reset() }
            fixedTime = nil
            copied = false
            picker = false
            removal = nil
        }
    }
    var veil: some View { RoundedRectangle(cornerRadius:19).fill(Color(0x061f1e).opacity(0.68)) }

    func clearFeedback() {
        warning = ""
        copied = false
        model.notice = ""
    }
    func reset() {
        type = 0
        urgency = .none
        blood = false
        pain = false
        editID = nil
        fixedTime = selected == today ? nil : Days.minute(now)
        clearFeedback()
    }
    func edit(_ e: Record) {
        clearFeedback()
        editID = e.id
        type = e.type
        urgency = e.urgency
        blood = e.blood
        pain = e.pain
        window.select(e.date,today:today)
        fixedTime = Days.minute(e.date)
    }
    func save() {
        let instant = now
        let date = Days.time(window.chosen ?? Days.day(instant),minute:fixedTime ?? Days.minute(instant))
        let e = Record(id:editID ?? UUID(),date:date,type:type,urgency:urgency,blood:blood,pain:pain)
        if let error = e.problem(at:instant) { warning = error; return }
        Task {
            if await model.commit(e) {
                window.select(e.date,today:today)
                reset()
            }
        }
    }
    var editor: some View {
        VStack(spacing:0) {
            HStack(spacing:8) {
                Star().fill(Color.rust).frame(width:33,height:33)
                Text("Gut Diary").font(.custom("Georgia-Bold",size:29)).tracking(-0.9).fixedSize()
                Spacer()
                if editing {
                    Button { reset() } label: { Text("Cancel edit").frame(width:83,height:30) }.buttonStyle(Key())
                }
                Button { picker = true } label: {
                    HStack(spacing:8) {
                        Image(systemName:"calendar")
                        Text(Days.format(selected,editing ? "MMM d, yyyy" : "EEE, MMM d, yyyy")).fixedSize()
                        Rectangle().fill(Color.ink.opacity(0.25)).frame(width:1,height:16)
                        Image(systemName:"clock")
                        Text(fixedTime.map { Days.format(Days.time(selected,minute:$0),"HH:mm") } ?? (c.isPreview && editing ? "10:58" : selected == today ? "Now" : Days.format(now,"HH:mm"))).monospacedDigit().fixedSize()
                        Image(systemName:"chevron.down").font(roundFont(11,.bold))
                    }.padding(.horizontal,12).frame(height:32)
                }.buttonStyle(Key())
                if window.chosen != nil || fixedTime != nil || (c.isPreview && editing) {
                    Button { window.showToday(); fixedTime = nil; clearFeedback() } label: {
                        Text("Now").frame(width:45,height:32)
                    }.buttonStyle(Key())
                }
            }.frame(height:36).lineLimit(1)
            HStack {
                Text(editing ? "EDIT BRISTOL TYPE" : "BRISTOL TYPE").tracking(1.6).font(roundFont(11,.heavy))
                Rectangle().fill(Color(0xb99969)).frame(height:1)
                if !model.notice.isEmpty || !warning.isEmpty {
                    Text(model.notice.isEmpty ? warning : model.notice).foregroundStyle(Color.rust).font(roundFont(12,.bold)).fixedSize()
                } else {
                    Text(activeType == 0 ? "Choose one shape" : "Type \(activeType) selected").font(roundFont(12,.semibold))
                }
            }.frame(height:27)
            HStack(spacing:6) {
                ForEach(1...7,id:\.self) { i in
                    let active = i == activeType
                    Button { type = i; clearFeedback() } label: {
                        VStack(spacing:3) {
                            HStack(spacing:3) {
                                if active { Image(systemName:"checkmark").font(roundFont(11,.heavy)) }
                                Text("Type \(i)").font(roundFont(13,.bold))
                            }.foregroundStyle(active ? Color.cream : Color.ink)
                                .padding(.horizontal,6).frame(height:19)
                                .background(Capsule().fill(active ? Color.lagoon : .clear))
                            BristolDrawing(type:i)
                            Text(Record.shapes[i-1]).font(roundFont(11.5,.semibold))
                                .multilineTextAlignment(.center).lineLimit(2).frame(height:30)
                        }.frame(maxWidth:.infinity).frame(height:102)
                    }.buttonStyle(Key(color:active ? Color(0xd5ebd6) : .cream))
                        .overlay(RoundedRectangle(cornerRadius:8).strokeBorder(active ? Color.lagoon : .clear,lineWidth:2.3).allowsHitTesting(false))
                }
            }
            HStack(alignment:.bottom,spacing:13) {
                VStack(alignment:.leading,spacing:4) {
                    Text("Urgency")
                    HStack(spacing:3) {
                        ForEach(Urgency.allCases,id:\.self) { u in
                            Button { urgency = u; clearFeedback() } label: {
                                Text(u.rawValue).frame(width:u == .medium ? 70 : 51,height:29)
                            }.buttonStyle(u == urgency ? Key.green : Key())
                        }
                    }
                }
                flag("Blood",$blood)
                flag("Pain",$pain)
                Spacer(minLength:0)
                Button { save() } label: {
                    HStack(spacing:6) {
                        Image(systemName:"checkmark").font(roundFont(14,.heavy))
                        Text(editing ? "Save edit" : "Save entry").font(roundFont(15,.bold))
                    }.frame(width:132,height:42)
                }.buttonStyle(Key.red).keyboardShortcut(.defaultAction)
            }.padding(.top,9)
        }.padding(.horizontal,14).frame(height:246).background(Porcelain())
    }
    func flag(_ title: String,_ binding: Binding<Bool>) -> some View {
        VStack(alignment:.leading,spacing:4) {
            Text(title)
            HStack(spacing:3) {
                ForEach([false,true],id:\.self) { value in
                    Button { binding.wrappedValue = value; clearFeedback() } label: {
                        Text(value ? "Yes" : "No").frame(width:42,height:29)
                    }.buttonStyle(binding.wrappedValue == value ? Key.green : Key())
                        .accessibilityLabel(title + (value ? " yes" : " no"))
                }
            }
        }
    }
    func history(_ report: Report) -> some View {
        let list = report.entries[selected] ?? []
        return VStack(spacing:0) {
            HStack(spacing:10) {
                Text(end == today ? "Last 4 weeks" : "4 weeks").font(.custom("Georgia-Bold",size:19))
                Text(report.range).font(roundFont(12,.medium)).foregroundStyle(Color.cream.opacity(0.85))
                Spacer()
                if end != today {
                    Button { window.showToday(); reset() } label: { Text("Today").frame(width:65,height:28) }.buttonStyle(Key())
                }
                Button {
                    let message = report.text
                    Task {
                        do { try await DM.copy(message); copied = true }
                        catch { warning = "Couldn’t copy. Please try again." }
                    }
                } label: {
                    HStack(spacing:5) {
                        Image(systemName:copied ? "checkmark" : "doc.on.doc")
                        Text(copied ? "Copied" : "Copy text")
                    }.frame(width:105,height:28)
                }.buttonStyle(Key(color:.brass))
            }.frame(height:32)
            TrayGrid(report:report,selected:selected,landing:c.isPreview ? nil : model.landing) { d in
                if d != selected || editing {
                    window.select(d,today:today)
                    reset()
                }
            }.padding(.top,4)
            HStack(spacing:0) {
                ForEach(0..<3,id:\.self) { i in
                    if i > 0 { Spacer() }
                    Stone(group:i,tilt:-12).frame(width:22,height:17).padding(.trailing,7)
                    Text(Report.labels[i]).font(roundFont(13,.medium))
                    Text(Report.dayCount(report.counts[i])).font(roundFont(14,.bold)).padding(.leading,9)
                }
            }.padding(.horizontal,5).frame(height:35)
            Text("Each date counts once in every matching group.").font(roundFont(11.5,.medium)).foregroundStyle(Color.cream.opacity(0.82))
            Rectangle().fill(Color.brass.opacity(0.4)).frame(height:1).padding(.vertical,8)
            HStack {
                Text(Days.label(selected,today:today)).font(.custom("Georgia-Bold",size:16))
                Text("·  " + Report.entryCount(list.count)).font(roundFont(13,.bold)).foregroundStyle(Color.brass)
                Spacer()
                Text("Select a day to view or add entries").font(roundFont(11.5,.medium))
            }.frame(height:21)
            if list.isEmpty {
                HStack(spacing:11) {
                    Star().fill(Color.brass).frame(width:26,height:26)
                    Text("Choose a type above, set the details and save your first stone for this day.")
                        .font(roundFont(13))
                }.frame(maxWidth:.infinity,maxHeight:.infinity)
                    .background(Well(radius:9)).padding(.top,6)
            } else {
                ScrollView {
                    LazyVStack(spacing:4) {
                        ForEach(list.reversed()) { e in
                            HStack(spacing:9) {
                                Stone(group:e.group,tilt:-12).frame(width:19,height:15)
                                Text(Days.format(e.date,"HH:mm")).monospacedDigit().foregroundStyle(Color.brass)
                                Text(e.details).font(roundFont(12.5))
                                Spacer()
                                Button { edit(e) } label: { Text("Edit").frame(width:47,height:23) }.buttonStyle(Key())
                                Button { removal = e } label: { Text("Delete").frame(width:58,height:23) }.buttonStyle(Key())
                            }.padding(.horizontal,8).frame(height:32)
                                .background(RoundedRectangle(cornerRadius:7).fill(Color.black.opacity(0.18)))
                        }
                    }
                }.id(selected).padding(.top,5)
            }
        }.padding(.horizontal,15).padding(.vertical,11)
            .foregroundStyle(Color.cream).background(Well())
    }
}
