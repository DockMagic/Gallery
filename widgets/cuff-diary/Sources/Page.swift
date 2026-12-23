import SwiftUI
import DockMagicKit

struct Page:View {
    let c:PopupContext
    @ObservedObject var m = Diary.shared
    @State private var trigger = 0
    @State private var selection:Int?
    @State private var message = ""
    @State private var confirming = false
    @State private var exporting = false
    var b:Book { c.isPreview ? m.example(c.previewState) : m.book }
    var today:Int { b.index(m.now) }
    var day:Int { min(max(0,selection ?? today),min(6,max(0,today))) }
    func date(_ i:Int) -> String {
        let d = b.day(i,now:m.now)
        return ["Jan","Feb","Mar","Apr","May","Jun","Jul","Aug","Sep","Oct","Nov","Dec"][Book.cal.component(.month,from:d)-1] + " " + String(Book.cal.component(.day,from:d))
    }
    var body:some View {
        let unavailable = c.isPreview ? c.previewState == .failed || c.previewState == .loading : m.loading || m.failed
        VStack(spacing:10) {
            HStack(spacing:10) {
                Gauge(values:unavailable ? [] : b.mean()).padding(6).frame(width:72,height:70)
                    .overlay(RoundedRectangle(cornerRadius:6).strokeBorder(brass,lineWidth:2))
                VStack(alignment:.leading,spacing:2) {
                    Text("Cuff Diary").font(.system(size:26,weight:.bold,design:.serif))
                    Text(unavailable ? "Blood pressure and pulse" : "\(date(0)) – \(date(6))   ·   \(b.rows.count) of 28 saved")
                }
                Spacer()
                VStack(alignment:.trailing) {
                    Text("7-day average · mmHg").bold()
                    Text(b.average.isEmpty ? "No average yet" : b.average)
                        .font(.system(size:b.average.isEmpty ? 16:26,weight:.bold,design:.rounded)).monospacedDigit()
                }.opacity(unavailable ? 0:1)
            }
            Rectangle().fill(ink).frame(height:2)
            if c.isPreview ? c.previewState == .loading : m.loading {
                Spacer()
                Label("Opening your diary",systemImage:"clock")
                Spacer()
            } else if c.isPreview ? c.previewState == .failed : m.failed {
                Spacer()
                Text("Couldn’t open the saved diary.")
                Button("Try again") { m.load() }
                Spacer()
            } else if confirming || c.previewExample == "New week" {
                Spacer()
                VStack(spacing:18) {
                    Text("Start a new week?").font(.system(size:23,weight:.bold,design:.serif))
                    Text("Starting today replaces this week’s readings and drafts. Save a copy first if you want to keep the readings. The table excludes drafts.")
                        .multilineTextAlignment(.center).frame(width:350)
                    Button { export() } label: {
                        Label("Save table (.txt)",systemImage:"arrow.down.doc")
                            .padding(10).foregroundStyle(paper).background(ink,in:RoundedRectangle(cornerRadius:6))
                    }.disabled(b.rows.isEmpty || exporting)
                    Text(exporting ? "Exporting table" : b.rows.isEmpty ? "No saved readings to export" : message)
                    HStack(spacing:32) {
                        Button("Cancel") { confirming = false; message = "" }
                        Button("Start a new week") {
                            guard !c.isPreview else { return }
                            m.now = Date()
                            m.book.startNewWeek(m.now)
                            m.rise = -1
                            selection = nil
                            message = ""
                            confirming = false
                            m.persist()
                        }.bold().foregroundStyle(redInk)
                    }.disabled(exporting)
                }
                Spacer()
            } else {
                HStack {
                    Text("Daily averages · mmHg").bold()
                    Spacer()
                    Text("● Systolic").foregroundStyle(redInk)
                    Text("■ Diastolic").foregroundStyle(blueInk)
                }
                Trace(book:b,rising:m.rise,trigger:trigger).frame(height:184)
                    .overlay {
                        if b.rows.isEmpty {
                            Text("Save a reading to start the chart").padding(6).background(paper)
                        }
                    }
                HStack(spacing:0) {
                    ForEach(0..<7,id:\.self) { i in
                        Button {
                            selection = i
                            message = ""
                        } label:{
                            Text(date(i)).font(.system(size:12,weight:.semibold))
                                .frame(maxWidth:.infinity).frame(height:26)
                                .foregroundStyle(day==i ? paper:ink)
                                .background(day==i ? ink:Color.clear,in:RoundedRectangle(cornerRadius:5))
                        }.disabled(i>today)
                    }
                }.padding(.leading,32)
                Text("The average includes every saved reading on days 2–7. Day 1 stays on the chart.")
                    .font(.system(size:12)).frame(maxWidth:.infinity,alignment:.leading)
                HStack {
                    Text(day==today ? "Today" : date(day)).frame(width:94,alignment:.leading)
                    ForEach(["Systolic","Diastolic","Pulse bpm"],id:\.self) { label in Text(label).frame(width:84) }
                    Spacer()
                }.font(.system(size:13,weight:.bold,design:.serif))
                ForEach(0..<4,id:\.self) { n in
                    row(day*4+n).id(day*4+n)
                }
                Spacer(minLength:0)
                HStack {
                    if m.unsaved {
                        Button("Not saved · Retry") { m.persist() }.bold()
                    } else {
                        Text(message.isEmpty ? (today>6 ? "Week ended" : "\(b.missing(m.now)) readings left today") : message).font(.system(size:12)).fixedSize(horizontal:false,vertical:true)
                    }
                    Spacer()
                    if b.start != nil && !m.unsaved {
                        Button("Start a new week") { confirming = true }
                            .bold().foregroundStyle(blueInk).disabled(exporting)
                        Spacer()
                    }
                    Button { export() } label:{
                        Label("Save table (.txt)",systemImage:"arrow.down.doc").padding(.horizontal,12).frame(height:32).foregroundStyle(paper).background(ink,in:RoundedRectangle(cornerRadius:6))
                    }.disabled(b.rows.isEmpty || exporting)
                }
            }
        }
        .buttonStyle(.plain).font(.system(size:13)).foregroundStyle(ink)
        .padding(18).frame(width:diarySize.width,height:diarySize.height).background(paper)
        .overlay(RoundedRectangle(cornerRadius:15).strokeBorder(brass,lineWidth:3).allowsHitTesting(false))
        .environment(\.colorScheme,.light)
        .onAppear { m.now = Date() }
    }

    func row(_ i:Int) -> some View {
        let dirty = b.drafts?[i] != nil
        let saved = b.rows[i] != nil
        return HStack {
            Text(Book.slot(i)).frame(width:94,alignment:.leading)
            ForEach(0..<3,id:\.self) { j in
                TextField("—",text:Binding(get:{ b.fields(i)[j] },set:{ s in
                    guard !c.isPreview else { return }
                    guard s.utf8.count <= 1024 else { message = "Input too long"; return }
                    var f = m.book.fields(i)
                    f[j] = s
                    m.book.edit(i,fields:f,now:Date())
                    selection = i/4
                    message = ""
                    m.persist()
                }))
                .accessibilityLabel(Book.slot(i)+" "+["systolic","diastolic","pulse"][j])
                .textFieldStyle(.plain).multilineTextAlignment(.center)
                .font(.system(size:16,weight:.medium,design:.monospaced))
                .frame(width:84,height:29).background(.white.opacity(0.62))
                .overlay(alignment:.bottom) { Rectangle().fill(ink.opacity(0.4)).frame(height:1) }
                .onSubmit { if dirty { save(i) } }
            }
            Spacer()
            Button(saved && !dirty ? "Saved" : "Save") { save(i) }
                .bold().frame(width:52,height:28)
                .foregroundStyle(dirty ? paper:ink)
                .background(dirty ? blueInk:ink.opacity(0.09),in:RoundedRectangle(cornerRadius:5))
                .disabled(!dirty)
            Button {
                m.book.edit(i,fields:b.rows[i]?.fields ?? ["","",""],now:m.now)
                message = ""
                m.persist()
            } label:{ Image(systemName:"arrow.uturn.backward").frame(width:20,height:24) }
                .help("Discard changes").disabled(!dirty).opacity(dirty ? 1:0)
        }
    }
    func save(_ i:Int) {
        guard !c.isPreview else { return }
        guard Reading.parse(b.fields(i)) != nil else {
            message = "Whole numbers 1–999 · Systolic > diastolic"
            return
        }
        m.rise = i/4
        if m.book.commit(i) { trigger += 1; message = ""; m.persist() }
    }
    func export() {
        exporting = true
        let data = Data(b.report(m.now).utf8)
        Task {
            defer { exporting = false }
            do {
                try await DM.saveFile(name:"Cuff Diary.txt",data:data)
                message = "Table exported"
            } catch { message = "Table wasn’t exported" }
        }
    }
}
