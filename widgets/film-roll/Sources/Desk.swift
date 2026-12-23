import SwiftUI
import DockMagicKit

struct InkButton: ButtonStyle {
    var hot = false
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.font(mono()).lineLimit(1).padding(.horizontal,11).frame(height:30)
            .foregroundStyle(hot ? black : paper)
            .background(hot ? wax : Color(white:0.2),in:RoundedRectangle(cornerRadius:5))
            .opacity(configuration.isPressed ? 0.55 : 1)
    }
}
struct Feed: View {
    let count: Int
    @Environment(\.accessibilityReduceMotion) var reduced
    var body: some View {
        HStack(spacing:0) {
            ForEach(0..<7,id:\.self) { _ in Holes().frame(width:80,height:5) }
        }.offset(x:-80)
        .id(count)
        .transition(reduced ? .identity : .asymmetric(insertion:.offset(x:80),removal:.identity))
        .animation(reduced ? nil : .easeOut(duration:0.28),value:count)
        .frame(width:480,height:5,alignment:.leading).clipped()
    }
}
struct Desk: View {
    let c: PopupContext
    @ObservedObject var j = Journal.shared
    @State var page = ""
    @State var opened: UUID?
    @State var frame: Int?
    @Environment(\.accessibilityReduceMotion) var reduced
    @State var confirming = false
    @State var message = ""
    var book: Book { c.isPreview ? (c.previewState == .empty ? Book() : Book.sample) : j.book }
    var roll: Roll? { c.previewExample == "Finished" ? book.rolls.last : opened.flatMap { id in book.rolls.first { $0.id == id } } ?? book.active }
    var screen: String {
        if c.previewExample == "Finished" { return "Sheet" }
        if c.previewExample == "Shelf" { return "Shelf" }
        if !page.isEmpty { return page }
        return roll == nil ? (book.rolls.isEmpty ? "Load" : "Shelf") : "Sheet"
    }
    func go(_ p:String, _ id:UUID? = nil) {
        page = p
        opened = id
        confirming = false
        frame = nil
        message = ""
    }
    func update(_ id:UUID,_ f:(inout Roll)->Void) {
        j.change { b in
            if let i = b.rolls.firstIndex(where:{$0.id == id}) { f(&b.rolls[i]) }
        }
    }
    var body: some View {
        VStack(spacing:12) {
            HStack(spacing:6) {
                Text("Roll Notes").font(.custom("ChalkboardSE-Bold",size:25)).foregroundStyle(wax).rotationEffect(.degrees(-3))
                Spacer()
                if c.isPreview ? (c.previewState != .loading && c.previewState != .failed) : j.ready {
                if book.active != nil && (screen != "Sheet" || opened != nil) { Button("In use"){ go("Sheet") } }
                if screen != "Shelf" { Button("Shelf \(book.rolls.count)"){ go("Shelf") } }
                if screen != "Load" { Button("Load roll"){ go("Load") } }
                }
            }
            Divider().overlay(muted.opacity(0.4))
            if c.isPreview ? c.previewState == .failed : j.failed {
                idle("Couldn’t read your rolls. Saved data is untouched.", retry:true)
            } else if c.isPreview ? c.previewState == .loading : !j.ready {
                idle("Opening your rolls…")
            } else {
                if !c.isPreview && j.unsaved {
                    HStack { Text("Unsaved changes").foregroundStyle(redInk); Button("Retry"){ j.save() } }
                }
                if screen == "Load" { setup }
                else if screen == "Shelf" { shelf }
                else if let r = roll { sheet(r).id(r.id) }
                if !message.isEmpty { Text(message).foregroundStyle(wax) }
            }
            Spacer(minLength:0)
        }.padding(20).frame(width:520,height:598)
        .font(mono()).foregroundStyle(paper).buttonStyle(InkButton())
        .background(LinearGradient(colors:[Color(white:0.16),black,Color(white:0.105)],startPoint:.topLeading,endPoint:.bottomTrailing))
        .preferredColorScheme(.dark)
    }
    func idle(_ s:String, retry:Bool = false)->some View {
        VStack(spacing:18) {
            Can(label:"ISO").frame(height:98).rotationEffect(.degrees(-9))
            Text(s).multilineTextAlignment(.center)
            if retry { Button("Try again"){ j.reload() }.buttonStyle(InkButton(hot:true)) }
        }.frame(maxWidth:.infinity,maxHeight:.infinity)
    }
    func field(_ title:String,_ hint:String,_ binding:Binding<String>)->some View {
        VStack(alignment:.leading,spacing:5) {
            Text(title).foregroundStyle(muted)
            TextField("",text:binding,prompt:Text(hint).foregroundColor(Color(white:0.55)))
                .textFieldStyle(.plain).font(mono(14)).lineLimit(1).tint(wax)
                .padding(9).background(Color.black.opacity(0.5),in:RoundedRectangle(cornerRadius:4))
                .overlay(alignment:.bottom){ Rectangle().fill(wax.opacity(0.55)).frame(height:1) }
        }.frame(maxWidth:.infinity)
    }
    func input(_ k:WritableKeyPath<Setup,String>)->Binding<String> {
        Binding(get:{ (book.setup ?? Setup())[keyPath:k] },set:{ v in
            message = ""
            j.change { $0.setup?[keyPath:k] = v }
        })
    }
    var setup: some View {
        VStack(spacing:20) {
            HStack(spacing:26) {
                Can(label:"ISO").frame(height:104).rotationEffect(.degrees(-8))
                VStack(alignment:.leading,spacing:6) {
                    Text("Load a roll").font(.title2.bold()).foregroundStyle(wax)
                    Text("Start a new contact sheet.\nSwitch cameras anytime on the shelf.").lineSpacing(4).lineLimit(nil).fixedSize(horizontal:false,vertical:true)
                }
            }.padding(.vertical,16)
            HStack { field("Film stock","Stock name",input(\.stock)); field("Camera","Camera name",input(\.camera)) }
            HStack { field("ISO","400",input(\.iso)); field("Exposures","36",input(\.count)); field("Push / pull","0",input(\.shift)) }
            Text("Use + for push and − for pull, in stops.").foregroundStyle(muted)
            Button("Load roll") {
                if let e = book.setup?.error { message = e }
                else { j.change { $0.load() }; go("Sheet") }
            }.buttonStyle(InkButton(hot:true))
            Holes().frame(height:6)
        }
    }
    func date(_ d:Date)->String {
        let f = DateFormatter()
        f.locale = Locale(identifier:"en_US_POSIX")
        f.dateFormat = "MMM d, yyyy · HH:mm"
        return f.string(from:d)
    }
    @ViewBuilder var shelf: some View {
        if book.rolls.isEmpty { idle("Your shelf is empty. Load a roll to begin.") }
        else {
            ScrollView {
                LazyVStack(alignment:.leading,spacing:12) {
                    ForEach([false,true],id:\.self) { done in
                        let list = book.rolls.filter { ($0.status != nil) == done }
                        Text(done ? "Finished rolls" : "Loaded cameras").foregroundStyle(wax).font(.headline)
                        if list.isEmpty { Text(done ? "Finished rolls will appear here." : "No film loaded.").foregroundStyle(muted) }
                        ForEach(list) { r in
                            HStack(spacing:14) {
                                Can(label:r.setup.iso.count <= 3 ? r.setup.iso : "ISO").frame(height:63)
                                VStack(alignment:.leading,spacing:4) {
                                    Text(r.setup.stock).font(.headline)
                                    Text(r.setup.camera + " · \(r.frames.count)/\(r.setup.limit)")
                                    Text(date(r.loaded)).foregroundStyle(muted)
                                }.lineLimit(1)
                                Spacer()
                                VStack(alignment:.trailing,spacing:4) {
                                    Text(r.status ?? (book.current == r.id ? "In use" : "Loaded")).foregroundStyle(wax)
                                    Button(done ? "View roll" : "Use camera"){
                                        if !done { j.change { $0.current = r.id } }
                                        go("Sheet",done ? r.id : nil)
                                    }
                                }.fixedSize()
                            }.padding(.bottom,8).overlay(alignment:.bottom){ Rectangle().fill(muted.opacity(0.45)).frame(height:3) }
                        }
                    }
                }.padding(.trailing,8)
            }
        }
    }
    func shot(_ r:Roll,_ index:Int?,_ key:WritableKeyPath<Shot,String>)->Binding<String> {
        Binding(get:{
            let s = index.flatMap { r.frames.indices.contains($0) ? r.frames[$0] : nil } ?? r.draft
            return s[keyPath:key]
        },set:{ value in
            message = ""
            update(r.id) { item in
                if let i = index {
                    if item.frames.indices.contains(i) { item.frames[i][keyPath:key] = value }
                } else { item.draft[keyPath:key] = value }
            }
        })
    }
    @ViewBuilder func sheet(_ r:Roll)->some View {
        HStack(spacing:12) {
            Can(label:r.setup.iso.count <= 3 ? r.setup.iso : "ISO").frame(height:59)
            ScrollView(.horizontal,showsIndicators:false) {
                VStack(alignment:.leading,spacing:4) {
                    Text(r.setup.stock + "  ·  " + r.setup.camera).font(.system(size:17,weight:.bold))
                    Text("ISO \(r.setup.iso)   /   \(r.setup.shift) stops   /   \(date(r.loaded))").foregroundStyle(muted).font(mono(11))
                }.fixedSize()
            }
            Text("\(r.frames.count) / \(r.setup.limit)").font(mono(18)).foregroundStyle(wax).fixedSize()
        }
        let rows = frame != nil ? 2 : r.status != nil ? 4 : r.full ? 5 : 3
        ScrollViewReader { proxy in
            ScrollView {
                VStack(spacing:4) {
                    ForEach(0..<((r.setup.limit+5)/6),id:\.self) { row in
                        VStack(spacing:3) {
                            Feed(count:r.frames.count)
                            HStack(spacing:3) {
                                ForEach(0..<6,id:\.self) { col in
                                    cell(r,row*6+col)
                                }
                            }.padding(.horizontal,5)
                            .id(r.frames.count)
                            .transition(reduced ? .identity : .asymmetric(insertion:.offset(x:80),removal:.identity))
                            .animation(reduced ? nil : .easeOut(duration:0.28),value:r.frames.count)
                            Feed(count:r.frames.count)
                        }.padding(.vertical,2).background(filmBase).id(row)
                    }
                }
            }.onAppear { if r.status == nil && r.frames.count > rows*6 { proxy.scrollTo(max(0,r.frames.count-1)/6,anchor:.bottom) } }
            .onChange(of:r.frames.count) { _,n in proxy.scrollTo(max(0,n-1)/6,anchor:.bottom) }
        }.frame(maxHeight:CGFloat(rows*70-4))
        if let i = frame, r.frames.indices.contains(i) {
            HStack { Text("Frame \(i+1) · " + (r.frames[i].time.map(date) ?? "Time unknown")).foregroundStyle(wax); Spacer(); Button("Done"){ frame = nil; message = "" } }
            fields(r,i).id(i)
        } else if let status = r.status {
            Text("Development · \(status)").foregroundStyle(wax)
            HStack {
                ForEach(["Finished","At lab","Developed","Scanned"],id:\.self) { s in
                    Button(s){ update(r.id){ $0.status = s }; message = "" }.buttonStyle(InkButton(hot:s == status))
                }
            }
        } else if r.full { Text("Roll full · Finish this roll to move it to the shelf.").foregroundStyle(wax) }
        else { fields(r,nil).id(-1) }
        HStack {
            if confirming {
                Text("Finish with \(r.frames.count) frames?")
                Spacer()
                Button("Cancel"){ confirming = false }
                Button("Finish"){ j.change { $0.finish(r.id) }; go("Sheet",r.id) }.buttonStyle(InkButton(hot:true))
            } else {
                Button("Export CSV"){
                    message = ""
                    Task {
                        do {
                            try await DM.saveFile(name:r.csvName, data:r.csvData)
                            message = "CSV saved."
                        } catch DMError.cancelled {
                        } catch DMError.permissionDenied {
                            message = "Allow file saving to export, or use Copy CSV."
                        } catch { message = "Couldn’t save the CSV. Try again." }
                    }
                }
                Button("Copy CSV"){
                    Task { do { try await DM.copy(r.csv); message = "Roll CSV copied." } catch { message = "Copy failed. Try again." } }
                }
                if r.status == nil && frame == nil {
                    Button("Finish roll"){ confirming = true; message = "" }
                    Spacer()
                    if !r.full {
                        Button("Log frame \(r.frames.count+1)"){
                            guard r.draft.valid else { message = "Enter settings or a note first."; return }
                            message = ""
                            update(r.id){ $0.log() }
                        }.buttonStyle(InkButton(hot:true))
                    }
                }
            }
        }
    }
    @ViewBuilder func fields(_ r:Roll,_ i:Int?)->some View {
        HStack {
            field("Aperture","f/2.8",shot(r,i,\.aperture))
            field("Shutter","1/125",shot(r,i,\.shutter))
            field("Lens","50 mm",shot(r,i,\.lens))
        }
        field("Notes","A few words…",shot(r,i,\.note))
    }
    @ViewBuilder func cell(_ r:Roll,_ n:Int)->some View {
        if n >= r.setup.limit { Color.clear.frame(maxWidth:.infinity).frame(height:46) }
        else if r.frames.indices.contains(n) {
            Button { frame = n; confirming = false; message = "" } label:{
                PrintFrame(number:n+1,shot:r.frames[n],selected:(frame ?? (r.frames.count-1)) == n)
            }.buttonStyle(.plain)
        } else {
            PrintFrame(number:n+1,shot:nil,selected:false)
        }
    }
}
