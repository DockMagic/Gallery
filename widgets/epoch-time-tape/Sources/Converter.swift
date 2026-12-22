import SwiftUI
import DockMagicKit

struct Converter: View {
    let c:PopupContext
    @ObservedObject var book = TapeBook.shared
    @State var feedback = ""
    @State var reset:Task<Void,Never>?
    var sample:Record {
        if !c.isPreview { return book.record }
        if c.previewExample == "Invalid number" { return Record(raw:"123abc") }
        if c.previewState == .empty || c.previewState == .loading || c.previewState == .failed { return Record() }
        return Record(raw:"1797724800123",recent:[1797724800123,1797654321000,1700000000000])
    }
    func copy(_ string:String) {
        Task { @MainActor in
        do { try await DM.copy(string); feedback = "Copied" } catch { feedback = "Copy failed" }
        reset?.cancel()
        reset = Task { @MainActor in
            try? await Task.sleep(for:.seconds(1))
            if !Task.isCancelled { feedback = "" }
        }
        }
    }
    func select(_ ms:Int64) {
        book.edit(String(ms),.milliseconds)
    }
    var body:some View {
        TimelineView(.periodic(from:.now,by:1)) { t in
            content(c.isPreview ? Date(timeIntervalSince1970:1797984000) : t.date)
        }
        .environment(\.locale,Locale(identifier:"en_GB"))
        .environment(\.colorScheme,.light)
    }
    func content(_ now:Date)->some View {
        let r = sample
        let ready = c.isPreview ? c.previewState != .loading && c.previewState != .failed : book.ready
        let failed = c.isPreview ? c.previewState == .failed : book.error
        let ms = r.millis ?? Int64(now.timeIntervalSince1970)*1000
        let date = Date(timeIntervalSince1970:Double(ms)/1000)
        return VStack(spacing:12) {
            HStack {
                Machine().frame(width:64,height:21)
                Text("Epoch Tape").font(.system(size:22,weight:.bold,design:.serif))
                Spacer()
                Button { copy(String(Int(Date().timeIntervalSince1970))) } label:{
                    Label(feedback.isEmpty ? "Copy now" : feedback,systemImage:feedback.isEmpty ? "doc.on.doc" : "checkmark")
                        .font(.system(size:13,weight:.semibold)).padding(.horizontal,12).frame(height:30)
                        .background(ink,in:Capsule()).foregroundStyle(paper)
                }.buttonStyle(.plain)
            }
            if ready {
                HStack {
                    TextField("Paste a Unix timestamp",text:Binding(get:{r.raw},set:{book.edit($0,r.unit)}))
                        .textFieldStyle(.plain).font(.system(size:18,weight:.semibold,design:.monospaced))
                    if !r.raw.isEmpty {
                        Button { book.edit("",.auto) } label:{ Image(systemName:"xmark.circle.fill").frame(width:24,height:24) }.buttonStyle(.plain).accessibilityLabel("Reset to now")
                    }
                }.padding(.horizontal,10).frame(height:38).background(.white.opacity(0.75),in:RoundedRectangle(cornerRadius:8))
                Picker("Input unit",selection:Binding(get:{r.unit},set:{book.edit(r.raw,$0)})) {
                    ForEach(Units.allCases,id:\.self) { Text($0.rawValue).tag($0) }
                }.labelsHidden().pickerStyle(.segmented)
                HStack {
                    Text("Local date").fontWeight(.semibold)
                    Spacer()
                    DatePicker("Local date",selection:Binding(get:{date},set:{select(Int64(floor($0.timeIntervalSince1970))*1000)}),in:Date(timeIntervalSince1970:Double(Record.bounds)/1000)...Date(timeIntervalSince1970:Double(Record.last/1000)),displayedComponents:[.date,.hourAndMinute])
                        .labelsHidden().datePickerStyle(.field)
                    Stepper(String(format:"%02d sec",Calendar.current.component(.second,from:date)),value:Binding(get:{Calendar.current.component(.second,from:date)},set:{select((Int64(floor(Double(ms)/1000))-Int64(Calendar.current.component(.second,from:date))+Int64($0))*1000)}),in:0...59).fixedSize()
                }
                VStack(spacing:6) {
                    Punches(tick:0,pitch:12).frame(height:4)
                    if r.millis == nil && !r.raw.isEmpty {
                        VStack(spacing:8) {
                            Text("Check the timestamp").font(.headline)
                            Text("Enter seconds or whole milliseconds.\nChoose a unit for dates from 1600 to 9999.")
                                .multilineTextAlignment(.center)
                        }.frame(maxHeight:.infinity)
                    } else {
                        HStack {
                            Text(r.raw.isEmpty ? "Current time" : Record.relative(ms,now:now))
                                .font(.system(size:18,weight:.bold,design:.serif))
                            Spacer()
                            Image(systemName:"clock")
                        }
                        row("Local",Record.stamp(ms))
                        row("UTC",Record.stamp(ms,zone:TimeZone(secondsFromGMT:0)!))
                        row("Seconds",Record.seconds(ms),true)
                        row("Milliseconds",String(ms),true)
                    }
                    Punches(tick:0,pitch:12).frame(height:4)
                }.padding(10).frame(height:162).background(.white.opacity(0.54),in:RoundedRectangle(cornerRadius:9))
                HStack {
                    Text(failed ? "Couldn’t save changes" : "Recent conversions").font(.headline)
                    Spacer()
                    if !r.recent.isEmpty || !r.raw.isEmpty {
                        Button("Clear all"){book.clear()}.buttonStyle(.plain).underline()
                    }
                }.frame(height:20)
                VStack(spacing:2) {
                    if r.recent.isEmpty {
                        Text("Paste a number or pick a date to start your history.")
                            .frame(maxWidth:.infinity,alignment:.leading)
                    }
                    ForEach(r.recent,id:\.self) { value in
                        Button { select(value) } label:{
                            HStack {
                                Image(systemName:"arrow.uturn.backward")
                                Text(String(value)+" ms").fontWeight(.medium)
                                Spacer()
                                Text(String(Record.stamp(value).dropLast(4)))
                            }.monospacedDigit().frame(height:21).contentShape(Rectangle())
                        }.buttonStyle(.plain)
                    }
                }.font(.system(size:12)).frame(maxHeight:.infinity,alignment:.top)
            } else {
                Spacer()
                Machine().frame(width:140,height:46)
                Text(failed ? "Couldn’t open your history" : "Preparing the tape").font(.headline)
                if failed { Button("Try again"){Task {await book.load()}} }
                else { Text("Loading saved conversions") }
                Spacer()
            }
        }.font(.system(size:13)).foregroundStyle(ink).padding(16)
        .frame(maxWidth:.infinity,maxHeight:.infinity)
        .background(LinearGradient(colors:[paper,Color(red:0.94,green:0.85,blue:0.72)],startPoint:.top,endPoint:.bottom))
    }
    func row(_ title:String,_ value:String,_ canCopy:Bool = false)->some View {
        HStack(spacing:4) {
            Text(title).fontWeight(.medium)
            Spacer(minLength:2)
            Text(value).font(.system(size:13,weight:.semibold,design:.monospaced)).lineLimit(1)
            if canCopy {
                Button { copy(value) } label:{Image(systemName:"doc.on.doc").frame(width:22,height:21)}.buttonStyle(.plain).accessibilityLabel("Copy "+title)
            }
        }.frame(height:21)
    }
}
