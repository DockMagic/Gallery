import DockMagicKit
import SwiftUI

struct Panel:View {
    let c:PopupContext
    @ObservedObject var r:Recorder
    @State private var copyLabel = "Copy history"
    @State private var deletion: UUID?
    @State private var cancel = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var seconds:Double { c.isPreview ? 83 : r.elapsed }
    var body: some View {
        VStack(spacing:12) {
            HStack(spacing:20) {
                Dial(d:150).overlay {
                    if r.running && !r.clockError {
                        DMAnimation(c,fps:12) { _ in
                            let value = seconds
                            Instrument(d:150,seconds:value,minutes:reduceMotion ? nil : value)
                        }
                    } else if let glide = r.parking, !reduceMotion {
                        DMAnimation(c,fps:24) { _ in Instrument(d:150,seconds:glide.position,minutes:0) }
                    } else { Instrument(d:150,seconds:0,minutes:0) }
                }.shadow(color:.black.opacity(0.4),radius:5,y:4)
                VStack(spacing:6) {
                    Text("Episode Clock").font(.system(size:24,weight:.bold,design:.serif))
                    if let s = r.status {
                        Text(r.failed ? "History unavailable" : r.clockError ? "Check system time" : s).font(.body)
                        if !r.loading { key("Retry") { r.clockError = false; Task { await r.load() } } }
                    } else {
                        if r.running {
                            Group {
                                if reduceMotion && !c.isPreview {
                                    // The system timer text keeps counting when DockMagic suspends animation.
                                    Text(timerInterval: Date().addingTimeInterval(-seconds)...Date.distantFuture, countsDown: false)
                                } else {
                                    DMAnimation(c, fps: 1) { _ in
                                        Text(elapsedText(seconds))
                                    }
                                }
                            }.font(.system(size:34,weight:.bold)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.42)
                        } else {
                            Text(r.days).font(.system(size:25,weight:.semibold))
                            if !r.book.entries.isEmpty { Text("since last episode").font(.callout) }
                        }
                        key(r.action,primary:true) { cancel = false; r.act(r.action.lowercased()) }
                        if r.running {
                            if cancel {
                                HStack {
                                    key("Discard") { r.act("cancel"); cancel = false }
                                    key("Keep") { cancel = false }
                                }
                            } else { Button("Cancel timer") { cancel = true }.foregroundStyle(gold) }
                        }
                    }
                }.frame(maxWidth:.infinity)
            }.frame(height:165)
            Rectangle().fill(brass).frame(height:1)
            if r.unsaved {
                HStack { Text("Unsaved changes. Copy history for backup.").fixedSize(horizontal:false,vertical:true)
                    key("Retry") { r.save() }.frame(width:76)
                }
            }
            VStack(spacing:10) {
                HStack {
                    Text("History").font(.system(size:20,weight:.bold,design:.serif))
                    Spacer()
                    if r.status == nil && !r.book.entries.isEmpty {
                        key(copyLabel) {
                            Task {
                                do { try await DM.copy(r.book.report); copyLabel = "Copied" }
                                catch { copyLabel = "Retry copy" }
                            }
                        }.frame(width:118)
                    }
                }
                Rectangle().fill(gold.opacity(0.55)).frame(height:1)
                if r.status != nil {
                    Spacer()
                    Image(systemName:"book.closed").font(.title).foregroundStyle(gold)
                    Text(r.loading ? "Opening local history" : r.failed ? "Couldn’t read the log. Saved data is unchanged." : "The saved start is in the future. Check the date and retry.")
                        .multilineTextAlignment(.center)
                    Spacer()
                } else if r.book.entries.isEmpty {
                    Spacer()
                    Image(systemName:"book.closed").font(.title).foregroundStyle(gold)
                    Text(r.running ? "Timing in progress" : "Your log is empty").font(.headline)
                    Text(r.running ? "Stop to log the duration and add notes." : "Press Start to time your first episode.\nStop saves the duration and opens notes.")
                        .multilineTextAlignment(.center).lineSpacing(4)
                    Spacer()
                } else {
                    ScrollView {
                        LazyVStack(spacing:10) {
                            if let e = r.book.entries.first(where:{$0.id == r.book.editing}) { editor(e) }
                            ForEach(r.book.months()) { m in
                                VStack(alignment:.leading,spacing:5) {
                                    Text(stamp(m.id,month:true)).font(.headline).foregroundStyle(gold)
                                    Text(m.summary).font(.callout).monospacedDigit()
                                    ForEach(m.entries) { e in
                                        Button {
                                            r.book.editing = e.id; r.save()
                                        } label:{
                                            VStack(alignment:.leading,spacing:5) {
                                                HStack {
                                                    Text(stamp(e.start))
                                                    Spacer()
                                                    Text(elapsedText(e.duration)).font(.headline).monospacedDigit()
                                                    Image(systemName:"pencil").foregroundStyle(gold)
                                                }
                                                if !e.detail.isEmpty { Text(e.detail).multilineTextAlignment(.leading).fixedSize(horizontal:false,vertical:true) }
                                            }.padding(10).background(ocean,in:RoundedRectangle(cornerRadius:9))
                                        }
                                    }
                                }.frame(maxWidth:.infinity,alignment:.leading)
                            }
                        }
                    }.id(r.book.editing)
                }
            }
            .frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.top)
            .padding(14)
            .padding(.leading,6)
            .background {
                RoundedRectangle(cornerRadius:14).fill(LinearGradient(colors:[ink,ocean.opacity(0.6)],startPoint:.topLeading,endPoint:.bottomTrailing))
                RoundedRectangle(cornerRadius:14).strokeBorder(brass,lineWidth:1.5)
                RoundedRectangle(cornerRadius:11).strokeBorder(gold.opacity(0.35)).padding(4)
                HStack {
                    VStack(spacing:23) {
                        ForEach(0..<7,id:\.self) { _ in Capsule().fill(brass).frame(width:12,height:4) }
                    }.offset(x:-4)
                    Spacer()
                }
            }
        }.padding(18).frame(maxWidth:.infinity,maxHeight:.infinity)
        .foregroundStyle(ivory).background(casePaint).buttonStyle(.plain)
        .environment(\.locale,Locale(identifier:"en_US"))
        .onChange(of:r.book.editing) { _,_ in deletion = nil }
        .onChange(of:r.saving) { _,_ in copyLabel = "Copy history" }
    }
    func key(_ title:String,primary:Bool = false,_ action:@escaping ()->Void) -> some View {
        Button(action:action) {
            Text(title).font(.system(size:primary ? 20 : 13,weight:.bold))
                .frame(maxWidth:.infinity).frame(height:primary ? 42 : 29)
                .foregroundStyle(primary ? ink : ivory)
                .background(primary ? gold : ocean,in:Capsule())
                .overlay(Capsule().strokeBorder(gold.opacity(0.75)))
        }
    }
    func editor(_ e:Entry) -> some View {
        VStack(alignment:.leading,spacing:9) {
            HStack {
                Text(stamp(e.start)).font(.callout)
                Spacer()
                Text(elapsedText(e.duration)).font(.headline)
            }
            field("What I saw",e,\.notes)
            field("Location",e,\.place)
            field("Possible trigger",e,\.trigger)
            HStack {
                if deletion == e.id || (c.isPreview && c.previewExample == "Delete confirmation") {
                    Text("Delete this entry?").font(.headline)
                    key("Keep") { deletion = nil }
                    key("Delete") {
                        if r.book.deleteEditing(e.id) { r.save() }
                        deletion = nil
                    }
                } else {
                    Text(r.unsaved ? "Unsaved" : r.saving ? "Saving" : "Saved locally").font(.callout)
                    Spacer()
                    key("Delete entry") { deletion = e.id }.frame(width:108)
                    key("Done") { r.book.editing = nil; r.save() }.frame(width:72)
                }
            }
        }.padding(12).background(ocean,in:RoundedRectangle(cornerRadius:12))
        .overlay(RoundedRectangle(cornerRadius:12).strokeBorder(gold.opacity(0.75)))
    }
    func field(_ title:String,_ e:Entry,_ path:WritableKeyPath<Entry,String>) -> some View {
        HStack {
            Text(title).font(.system(size:13,weight:.medium)).frame(width:106,alignment:.leading)
            TextField("",text:Binding(get:{
                r.book.entries.first(where:{$0.id == e.id})?[keyPath:path] ?? ""
            },set:{ v in
                if let i = r.book.entries.firstIndex(where:{$0.id == e.id}) {
                    r.book.entries[i][keyPath:path] = v
                    r.save()
                }
            }),axis:.vertical)
            .environment(\.colorScheme,.light).textFieldStyle(.plain).lineLimit(1...5).padding(8).foregroundStyle(ink).tint(ocean)
            .background(ivory,in:RoundedRectangle(cornerRadius:6)).accessibilityLabel(title)
        }
    }
}
