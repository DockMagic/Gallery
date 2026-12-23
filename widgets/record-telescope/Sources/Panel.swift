import DockMagicKit
import SwiftUI

enum TimeLabel {
    static func stamp(_ date:Date, zone:TimeZone = .current) -> String {
        let format = DateFormatter()
        format.locale = Locale(identifier:"en_US_POSIX")
        format.timeZone = zone
        format.dateFormat = "MMM d, yyyy · HH:mm:ss"
        return format.string(from:date)
    }
}

struct ObservatoryPanel:View {
    let c: PopupContext
    @ObservedObject private var model = Observatory.shared
    @State private var selected: UUID?
    @State private var showLog = false
    @State private var deleting = false
    @State private var validation: String?
    var reading: Reading { Reading.get(model,c.isPreview,c.previewState,c.previewExample) }

    var body: some View {
        let r = reading
        let book = r.book
        let active = book.watches.first(where: { $0.id == selected }) ?? book.watches.first
        let editing = book.draft != nil || active == nil
        VStack(alignment:.leading,spacing:12) {
            HStack(spacing:8) {
                Text("Record Telescope").font(.system(size:26,weight:.medium,design:.serif)).foregroundStyle(Ink.pale)
                Spacer()
                if active != nil {
                    Button { model.check() } label: {
                        Label(r.checking ? "Checking" : "Check now",systemImage:"arrow.clockwise")
                    }.disabled(r.checking)
                    if !editing {
                        Button { begin(Draft()) } label: { Label("Add record",systemImage:"plus") }
                            .buttonStyle(BrassButton(primary:true))
                    }
                }
            }.frame(height:34)
            Chart(reading:r,selected:active?.id) { id in
                selected = id
                deleting = false
                showLog = false
            }.allowsHitTesting(!editing)
            if let message = model.saveMessage, !c.isPreview {
                HStack {
                    Text(message).foregroundStyle(Ink.coral).fixedSize(horizontal:false,vertical:true)
                    Spacer()
                    Button("Retry save") { Task { await model.flush() } }
                }
            }
            if r.readError || r.loading {
                recovery(r)
            } else if editing {
                form(book)
            } else if let watch = active {
                toolbar(r,watch)
                if deleting { confirm(watch) }
                else if showLog || c.previewExample == "Change log" { history(book) }
                else { detail(watch,r) }
            }
        }
        .buttonStyle(BrassButton())
        .font(.system(size:13)).foregroundStyle(.white)
        .padding(18)
        .frame(width:c.size.width,height:c.size.height,alignment:.topLeading)
        .background(LinearGradient(colors:[Ink.blue,Ink.deep,Ink.blue.opacity(0.85)],startPoint:.topLeading,endPoint:.bottomTrailing))
        .background(Ink.deep)
        .preferredColorScheme(.dark)
        .task { if !c.isPreview { await model.load() } }
    }

    func begin(_ draft: Draft) {
        validation = nil
        deleting = false
        showLog = false
        model.draft(draft)
    }

    func toolbar(_ r:Reading,_ w:Watch) -> some View {
        let book = r.book
        let count = book.watches.count
        let size = Chart.capacity
        let index = book.watches.firstIndex { $0.id == w.id } ?? 0
        let offset = index/size*size
        return HStack(spacing:7) {
            if let problem = r.problem {
                Text(problem.rawValue).foregroundStyle(Ink.coral)
            } else if r.checking {
                Text("Checking DNS").foregroundStyle(Ink.ice)
            } else if r.face != nil {
                Text("Awaiting answers").foregroundStyle(Ink.mist)
            } else {
                Text(book.countLabel + " matched").foregroundStyle(Ink.gold)
            }
            Spacer()
            if count > size {
                Button { selected = book.watches[max(0,offset-size)].id; deleting = false } label: {
                    Image(systemName:"chevron.left")
                }.disabled(offset==0).accessibilityLabel("Previous stars")
                Text("\(offset+1)–\(min(count,offset+size)) of \(count)").monospacedDigit()
                Button { selected = book.watches[min(count-1,offset+size)].id; deleting = false } label: {
                    Image(systemName:"chevron.right")
                }.disabled(offset+size>=count).accessibilityLabel("Next stars")
            }
            Button { showLog.toggle(); deleting = false } label: {
                Label(showLog || c.previewExample == "Change log" ? "Record" : "Change log",systemImage:showLog || c.previewExample == "Change log" ? "star" : "clock.arrow.circlepath")
            }
        }.font(.system(size:13,weight:.semibold)).frame(height:31)
    }

    func recovery(_ r:Reading) -> some View {
        VStack(spacing:17) {
            Label(r.loading ? "Opening the observation log" : "Couldn’t read the saved chart",systemImage:r.loading ? "book" : "exclamationmark.triangle")
                .font(.system(size:19,design:.serif)).foregroundStyle(Ink.gold)
            Text(r.loading ? "Your watches and past answers will appear here." : "Saving is paused to protect your records.").foregroundStyle(Ink.mist)
            if r.readError { Button("Try again") { Task { await model.load() } }.buttonStyle(BrassButton(primary:true)) }
        }.frame(maxWidth:.infinity,maxHeight:.infinity)
            .background(Firmament().opacity(0.45).clipShape(RoundedRectangle(cornerRadius:13))).plate()
    }

    func detail(_ watch:Watch,_ r:Reading) -> some View {
        let trouble = r.trouble[watch.id]
        return ScrollView {
            VStack(alignment:.leading,spacing:trouble == nil ? 15 : 10) {
                HStack(spacing:8) {
                    Text(watch.target.kind.rawValue).tagStyle()
                    Text(watch.target.host).font(.system(size:19,weight:.medium,design:.serif))
                        .foregroundStyle(Ink.pale).textSelection(.enabled).fixedSize(horizontal:false,vertical:true)
                    Spacer()
                    Button("Edit") {
                        let t = watch.target
                        begin(Draft(id:watch.id,host:t.host,kind:t.kind,value:t.editValue))
                    }
                    Button("Delete") { deleting = true }.buttonStyle(BrassButton(danger:true))
                }
                if let trouble {
                    Text(trouble.rawValue + (watch.answer == nil ? ". No saved answer yet." : ". Showing the last saved answer."))
                        .foregroundStyle(Ink.coral)
                }
                HStack(alignment:.top,spacing:14) {
                    fact(trouble == nil ? "Current answer" : "Saved answer",watch.answer?.lines ?? (r.checking ? "Looking up record" : "No answer yet"))
                    fact("Expected",watch.target.expected.isEmpty ? "\"\"" : watch.target.expected)
                }
                Rectangle().fill(Ink.mist.opacity(0.23)).frame(height:1)
                HStack {
                    Label(watch.status,systemImage:watch.matches ? "checkmark.circle.fill" : "circle.dashed")
                        .foregroundStyle(watch.matches ? Ink.gold : Ink.ice)
                    Spacer()
                    Text("Time to live (TTL)   " + (watch.answer?.ttl.map { "\($0) s" } ?? "Unavailable"))
                }.font(.system(size:13,weight:.semibold))
                if let ttl = watch.answer?.ttl {
                    Text("Caches may hold the old answer for up to \(ttl) \(ttl == 1 ? "second" : "seconds").")
                        .foregroundStyle(Ink.mist)
                }
                if let checked = watch.checked {
                    Text((trouble == nil ? "Last checked   " : "Saved on   ") + TimeLabel.stamp(checked)).font(.system(size:12)).foregroundStyle(Ink.mist)
                }
                if r.book.alertsOff == true { Text("First-match notifications are off. Check notification access.").foregroundStyle(Ink.coral) }
            }.padding(15).frame(maxWidth:.infinity,alignment:.leading)
        }.plate().id(watch.id)
    }

    func fact(_ caption:String,_ value:String) -> some View {
        VStack(alignment:.leading,spacing:6) {
            Text(caption.uppercased()).font(.system(size:11,weight:.semibold)).tracking(1.1).foregroundStyle(Ink.mist)
            Text(value).font(.system(size:14,weight:.medium,design:.monospaced)).foregroundStyle(.white)
                .fixedSize(horizontal:false,vertical:true).textSelection(.enabled)
        }.frame(maxWidth:.infinity,alignment:.leading)
    }

    func history(_ book:Book) -> some View {
        let log = book.history
        return VStack(alignment:.leading,spacing:0) {
            ScrollView {
                LazyVStack(alignment:.leading,spacing:10) {
                    Text("Change log").font(.system(size:20,design:.serif)).foregroundStyle(Ink.pale)
                    if log.isEmpty {
                        Text("The first answer and each change will appear here.").foregroundStyle(Ink.mist)
                    }
                    ForEach(log) { entry in
                        HStack {
                            Text(entry.kind.rawValue).tagStyle()
                            Text(entry.host).fontWeight(.semibold).fixedSize(horizontal:false,vertical:true)
                            Spacer()
                            Text(TimeLabel.stamp(entry.date)).font(.system(size:12)).foregroundStyle(Ink.mist)
                        }
                        Text(entry.answer.lines).font(.system(size:13,design:.monospaced))
                            .fixedSize(horizontal:false,vertical:true).textSelection(.enabled)
                        Rectangle().fill(Ink.mist.opacity(0.2)).frame(height:1)
                    }
                }.padding(15)
            }
            Text("Each record keeps its first reading and the latest \(Watch.changeLimit) changes, or fewer if the archive fills up.")
                .font(.system(size:12)).foregroundStyle(Ink.mist)
                .padding(.horizontal,15).padding(.vertical,9)
                .frame(maxWidth:.infinity,alignment:.leading)
                .overlay(alignment:.top) { Rectangle().fill(Ink.gold.opacity(0.28)).frame(height:1) }
        }.plate()
    }

    func confirm(_ watch:Watch) -> some View {
        VStack(spacing:16) {
            Text("Delete this record and its history?").font(.system(size:19,design:.serif)).foregroundStyle(Ink.pale)
            Text(watch.target.kind.rawValue+" · "+watch.target.host).lineLimit(2).truncationMode(.middle)
            HStack {
                Button("Keep record") { deleting = false }
                Button("Delete record") {
                    model.remove(watch.id)
                    selected = nil
                    deleting = false
                }.buttonStyle(BrassButton(primary:true,danger:true))
            }
        }.frame(maxWidth:.infinity,maxHeight:.infinity).plate()
    }

    func form(_ book:Book) -> some View {
        let draft = book.draft ?? Draft()
        let title = draft.id == nil ? "Watch record" : "Save changes"
        return ScrollView {
            VStack(alignment:.leading,spacing:11) {
                Text(draft.id == nil ? "New DNS record" : "Edit DNS record").font(.system(size:19,design:.serif)).foregroundStyle(Ink.pale)
                field("Hostname",prompt:"Public hostname",key:\.host,draft:draft)
                HStack(spacing:7) {
                    Text("Record type").foregroundStyle(Ink.mist).frame(width:105,alignment:.leading)
                    ForEach(Kind.allCases,id:\.self) { kind in
                        Button {
                            var edited = model.book.draft ?? draft
                            edited.kind = kind
                            begin(edited)
                        } label: {
                            Text(kind.rawValue).font(.system(size:12,weight:.bold,design:.monospaced)).lineLimit(1).frame(maxWidth:.infinity)
                        }.buttonStyle(BrassButton(primary:kind==draft.kind,inset:5))
                    }
                }
                field("Expected value",prompt:draft.kind.hint,key:\.value,draft:draft)
                if let validation { Text(validation).foregroundStyle(Ink.coral).fixedSize(horizontal:false,vertical:true) }
                Text("The public resolver receives the hostname and type. The expected value stays on this Mac.")
                    .font(.system(size:12)).foregroundStyle(Ink.mist).fixedSize(horizontal:false,vertical:true)
                HStack {
                    if !book.watches.isEmpty {
                        Button("Cancel") { model.draft(nil); validation = nil }
                    }
                    Spacer()
                    Button(title) {
                        let current = model.book.draft ?? draft
                        guard let target = current.target else { validation = current.issue; return }
                        if book.watches.contains(where: { $0.id != current.id && $0.target == target }) {
                            validation = "This record and expected value are already on your chart."
                            return
                        }
                        selected = model.commit(target,id:current.id)
                        showLog = false
                        validation = nil
                    }.buttonStyle(BrassButton(primary:true)).keyboardShortcut(.return,modifiers:[])
                }
            }.padding(15)
        }.plate()
    }

    func field(_ label:String,prompt:String,key:WritableKeyPath<Draft,String>,draft:Draft) -> some View {
        let binding = Binding<String>(get: { (model.book.draft ?? draft)[keyPath:key] },set: { text in
            var new = model.book.draft ?? draft
            new[keyPath:key] = text
            validation = nil
            model.draft(new)
        })
        return HStack(spacing:7) {
            Text(label).frame(width:105,alignment:.leading).foregroundStyle(Ink.mist)
            TextField("",text:binding,prompt:Text(prompt).foregroundColor(Ink.mist.opacity(0.84)))
                .textFieldStyle(.plain).accessibilityLabel(label).autocorrectionDisabled()
                .padding(.horizontal,10).frame(height:34).background(Ink.deep,in:RoundedRectangle(cornerRadius:7))
                .overlay(RoundedRectangle(cornerRadius:7).strokeBorder(Ink.gold.opacity(0.44)))
        }
    }
}

extension View {
    func plate() -> some View {
        background(LinearGradient(colors:[Ink.blue,Ink.deep],startPoint:.topLeading,endPoint:.bottomTrailing),in:RoundedRectangle(cornerRadius:13))
            .overlay(RoundedRectangle(cornerRadius:13).strokeBorder(Ink.gold.opacity(0.3),lineWidth:0.85))
    }
    func tagStyle() -> some View {
        font(.system(size:12,weight:.bold,design:.monospaced)).foregroundStyle(Ink.gold)
            .padding(.horizontal,7).padding(.vertical,4).background(Ink.gold.opacity(0.1),in:RoundedRectangle(cornerRadius:5))
    }
}
