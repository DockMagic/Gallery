import SwiftUI
import DockMagicKit

private struct KeyStyle: ButtonStyle {
    var primary = false
    @Environment(\.isEnabled) var enabled
    func makeBody(configuration: Configuration) -> some View {
        let down = configuration.isPressed
        let cap = RoundedRectangle(cornerRadius:7,style:.continuous)
        let colors = primary ? [Rail.gold, Color.orange] : [Rail.slate,Rail.well]
        configuration.label
            .font(.system(size:12,weight:.semibold))
            .padding(.horizontal,10).frame(height:30)
            .foregroundStyle(primary ? Rail.night : Rail.ice)
            .background(cap.fill(LinearGradient(colors:down ? Array(colors.reversed()) : colors,startPoint:.top,endPoint:.bottom))
                .shadow(color:.black.opacity(0.4),radius:1,y:down ? 0 : 2))
            .overlay(cap.strokeBorder((primary ? Rail.gold : Rail.lip).opacity(0.9)))
            .contentShape(cap)
            .opacity(enabled ? 1 : 0.48)
    }
}

private struct Stripes: View {
    var body: some View {
        Canvas { g,size in
            for i in 0..<3 {
                let x = CGFloat(8*i)
                var p = Path()
                p.move(to:CGPoint(x:x,y:20))
                p.addLine(to:CGPoint(x:x+7,y:0))
                p.addLine(to:CGPoint(x:x+13,y:0))
                p.addLine(to:CGPoint(x:x+6,y:20))
                p.closeSubpath()
                g.fill(p,with:.color(Rail.gold))
            }
        }.frame(width:30,height:20)
    }
}

private extension View {
    func recess(_ radius: CGFloat = 9) -> some View {
        background(RoundedRectangle(cornerRadius:radius).fill(Rail.night))
            .overlay(RoundedRectangle(cornerRadius:radius).strokeBorder(Rail.lip.opacity(0.65)))
    }
    func tagType() -> some View {
        font(.system(size:11,weight:.bold)).tracking(1.1).foregroundStyle(Rail.mist)
    }
}

struct StationPopup: View {
    let c: PopupContext
    @ObservedObject var m: Station
    @State private var saved = false
    @State private var editing: Int?
    @State private var page = 0
    @State private var run = 0
    @State private var today = Date()
    @FocusState private var field: Input?
    enum Input { case range, list }
    var count: Int { m.report.tickets.count }
    var trimmed: String { m.book.range.trimmingCharacters(in:.whitespacesAndNewlines) }
    var duplicate: Bool { m.book.saved.contains { $0.range == trimmed } }
    func replay() { run &+= 1 }
    func reset() { editing = nil; page = 0; saved = false }
    func binding(_ key: WritableKeyPath<Notebook,String>) -> Binding<String> {
        Binding(get:{ m.book[keyPath:key] },set:{ new in
            var book = m.book
            book[keyPath:key] = new
            if m.change(book,reversible:false) { page = 0; saved = false }
        })
    }

    var header: some View {
        HStack(spacing:9) {
            Stripes()
            Text("Version Turnstile").font(.system(size:21,weight:.bold,design:.rounded))
            Spacer()
            if m.phase == .ready {
                if m.undo != nil {
                    Button {
                        let previousPage = page
                        let restoringBookmark = (m.undo?.saved.count ?? 0) > m.book.saved.count
                        m.restore()
                        reset()
                        if restoringBookmark { page = previousPage }
                    } label: { Label("Undo",systemImage:"arrow.uturn.backward") }
                }
                Button {
                    saved.toggle()
                    field = nil
                } label: {
                    Label(saved || c.previewExample == "Saved ranges" ? "Back to lanes" : "Saved (\(m.book.saved.count))",systemImage:saved || c.previewExample == "Saved ranges" ? "arrow.left" : "bookmark.fill")
                }
            }
        }
    }
    func fieldLabel(_ text: String, _ key: WritableKeyPath<Notebook,String>, _ focus: Input) -> some View {
        HStack(spacing:10) {
            Text(text.uppercased()).tagType().frame(width:75,alignment:.leading)
            Rectangle().fill(Rail.lip).frame(width:1,height:19)
            ZStack(alignment:.leading) {
                if m.book[keyPath:key].isEmpty {
                    Text(focus == .range ? "Enter a version range" : "Separate versions with commas or spaces")
                        .font(.system(size:13,design:.monospaced))
                        .foregroundStyle(Rail.mist).padding(.leading,5).allowsHitTesting(false)
                }
                TextEditor(text:binding(key))
                    .scrollContentBackground(.hidden)
                    .font(.system(size:14,weight:.medium,design:.monospaced))
                    .focused($field,equals:focus).tint(Rail.gold)
                    .frame(height:focus == .range || m.book.versions.count < 45 && !m.book.versions.contains("\n") ? 21 : 41)
            }
            if !m.book[keyPath:key].isEmpty {
                Button {
                    var book = m.book
                    book[keyPath:key] = ""
                    if m.change(book) { page = 0; saved = false; field = focus }
                } label: {
                    Image(systemName:"xmark.circle.fill").foregroundStyle(Rail.mist).frame(width:22,height:26)
                }.buttonStyle(.plain).accessibilityLabel("Clear \(text)")
            }
        }
        .padding(.horizontal,12).frame(height:focus == .range ? 42 : 54).recess()
        .overlay(RoundedRectangle(cornerRadius:9).strokeBorder(field == focus ? Rail.gold : .clear))
    }
    var inputs: some View {
        VStack(spacing:9) {
            HStack(spacing:10) {
                fieldLabel("Range",\.range,.range)
                Button {
                    var book = m.book
                    let mark = Bookmark(range:trimmed,changed:Date())
                    if let i = editing, book.saved.indices.contains(i) { book.saved[i] = mark }
                    else { book.saved.insert(mark,at:0) }
                    if m.change(book) { reset() }
                } label: {
                    Label(editing != nil ? "Update" : duplicate ? "Saved" : "Save",systemImage:duplicate ? "bookmark.fill" : "bookmark")
                }
                .disabled(m.report.rule == nil || duplicate)
                if editing != nil { Button("Cancel") { editing = nil } }
            }
            fieldLabel("Versions",\.versions,.list)
        }
    }

    var limits: some View {
        HStack(alignment:.top,spacing:10) {
            Text(m.report.issue != nil ? "CHECK" : "BOUNDS").tagType().frame(width:75,alignment:.leading).padding(.top,2)
            ScrollView {
                Text(verbatim:m.report.issue ?? m.report.rule?.bounds ?? "Use ^ or ~, wildcards, hyphens or comparisons. Join choices with ||.")
                    .foregroundStyle(m.report.issue != nil ? Rail.stop : Rail.gold)
                    .font(.system(size:14,weight:.medium)).monospacedDigit()
                    .frame(maxWidth:.infinity,alignment:.leading).textSelection(.enabled)
            }
        }.padding(.horizontal,12).padding(.vertical,9).frame(height:55)
        .background(RoundedRectangle(cornerRadius:9).fill(Rail.slate.opacity(0.6)))
    }
    var control: some View {
        HStack(spacing:8) {
            Text("LANES").tagType()
            Text(m.report.summary).font(.system(size:17,weight:.semibold,design:.rounded)).monospacedDigit()
            Spacer()
            if count > 4 {
                Button { page = max(0,page-1) } label: { Image(systemName:"chevron.left") }
                    .disabled(page == 0).accessibilityLabel("Previous lanes")
                Text("\(page*4+1)–\(min(page*4+4,count))" + (count>page*4+4 ? "  +\(count-page*4-4)" : ""))
                    .font(.system(size:12,weight:.medium)).monospacedDigit()
                Button { page += 1 } label: { Image(systemName:"chevron.right") }
                    .disabled(count <= page*4+4).accessibilityLabel("Next lanes")
            }
            Button { replay() } label: { Label("Replay",systemImage:"arrow.clockwise") }
                .buttonStyle(KeyStyle(primary:true)).keyboardShortcut(.return,modifiers:.command)
        }
    }
    func row(_ ticket: Ticket, _ rule: RangeRule, _ index: Int, height: CGFloat) -> some View {
        let ink = Rail.lamp(ticket.pass)
        return HStack(spacing:12) {
            ScrollView(.vertical) {
                Text(verbatim:ticket.text).font(.system(size:14,weight:.semibold,design:.monospaced))
                    .frame(maxWidth:.infinity,alignment:.leading).textSelection(.enabled)
            }.frame(width:133,height:min(height-14,CGFloat(18 * max(1,(ticket.text.count+13)/14))))
            Lane(pass:ticket.pass,run:run,delay:0.1*Double(index % 4),preview:c.isPreview,still:c.previewExample == "In transit" ? [0.51,0.28,0.55,0.13][index % 4] : 1)
                .frame(width:180,height:min(height-4,69)).recess(7)
            VStack(alignment:.leading,spacing:3) {
                HStack(spacing:5) {
                    Image(systemName:ticket.pass ? "checkmark.circle.fill" : "xmark.octagon.fill")
                    Text(ticket.pass ? "Pass" : "Blocked").fontWeight(.bold)
                }.foregroundStyle(ink).font(.system(size:13))
                let reason = ticket.reason(rule)
                ScrollView {
                    Text(verbatim:reason).font(.system(size:12)).foregroundStyle(Rail.ice.opacity(0.9))
                        .frame(maxWidth:.infinity,alignment:.leading).textSelection(.enabled)
                }.frame(height:min(height-31,reason.count > 31 ? 30 : 16))
            }
        }
        .padding(.horizontal,14).frame(height:height)
        .background(RoundedRectangle(cornerRadius:11).fill(LinearGradient(colors:[Rail.slate,Rail.well],startPoint:.top,endPoint:.bottom)))
        .overlay(RoundedRectangle(cornerRadius:11).strokeBorder(Rail.lip.opacity(0.52)))
    }
    var lanes: some View {
        VStack(spacing:8) {
            control
            GeometryReader { area in
                let indices = m.report.tickets.dropFirst(page*4).prefix(4).indices
                let h = min(100,(area.size.height-6*CGFloat(indices.count-1))/CGFloat(max(1,indices.count)))
                VStack(spacing:6) {
                    if let rule = m.report.rule {
                        ForEach(Array(m.report.tickets[indices].enumerated()),id:\.offset) { i,ticket in row(ticket,rule,i,height:h) }
                    }
                }
            }
        }
        .task(id:m.book) {
            try? await Task.sleep(for:.milliseconds(250))
            if !Task.isCancelled && !c.isPreview { replay() }
        }
        .onChange(of:page) { _,_ in replay() }
    }
    var library: some View {
        VStack(alignment:.leading,spacing:10) {
            Text("SAVED RANGES").tagType()
            if m.book.saved.isEmpty {
                quiet("No saved ranges","Enter a range and choose Save to keep it here.")
            } else {
                ScrollView {
                    LazyVStack(spacing:7) {
                        ForEach(Array(m.book.saved.enumerated()),id:\.offset) { i,mark in
                            HStack(spacing:8) {
                                Text(verbatim:mark.range).font(.system(size:14,weight:.medium,design:.monospaced))
                                    .frame(maxWidth:.infinity,alignment:.leading)
                                Text(mark.stamp(now:today)).foregroundStyle(Rail.mist).font(.system(size:12))
                                Button("Use") { use(mark,nil) }
                                Button("Edit") { use(mark,i); field = .range }
                                Button("Delete") {
                                    m.deleteBookmark(at:i)
                                    editing = nil
                                }
                            }.padding(10).recess()
                        }
                    }
                }
            }
        }
    }
    func use(_ mark: Bookmark, _ index: Int?) {
        var book = m.book
        book.range = mark.range
        m.change(book)
        reset()
        editing = index
    }
    func quiet(_ title: String, _ caption: String) -> some View {
        VStack(spacing:9) {
            Spacer(minLength:0)
            ZStack {
                Canvas { g, size in
                    let cx = size.width/2
                    let y = size.height * 0.72
                    for lane in -1...1 {
                        let x = cx + CGFloat(lane) * 142
                        let pool = CGRect(x:x-65,y:y-10,width:130,height:24)
                        g.fill(Path(ellipseIn:pool), with:.radialGradient(
                            Gradient(colors:[Rail.lip.opacity(0.75),Rail.night.opacity(0)]),
                            center:CGPoint(x:x,y:y),startRadius:3,endRadius:65))
                        for side: CGFloat in [-1,1] {
                            var rail = Path()
                            rail.move(to:CGPoint(x:x+side*32,y:y-40))
                            rail.addLine(to:CGPoint(x:x+side*69,y:y+29))
                            g.stroke(rail, with:.linearGradient(Gradient(colors:[Rail.lip.opacity(0),Rail.lip,Rail.lip.opacity(0)]),startPoint:CGPoint(x:x,y:y-40),endPoint:CGPoint(x:x,y:y+29)),lineWidth:2.5)
                        }
                        for n in -3...3 {
                            let a = x + 12*CGFloat(n)
                            var stripe = Path()
                            stripe.move(to:CGPoint(x:a-2,y:y+17))
                            stripe.addLine(to:CGPoint(x:a+2,y:y+11))
                            g.stroke(stripe,with:.color(Rail.gold.opacity(0.58)),lineWidth:6)
                        }
                    }
                }
                HStack(spacing:22) {
                    ForEach(0..<3,id:\.self) { _ in Crossing(pass:nil).frame(width:120,height:120) }
                }.offset(y:-8)
            }.frame(height:160)
            Text(title).font(.system(size:19,weight:.bold,design:.rounded))
            Text(caption).font(.system(size:14)).foregroundStyle(Rail.mist)
                .multilineTextAlignment(.center).frame(maxWidth:400)
            if m.phase == .failed {
                Button("Retry") { Task { await m.load() } }.buttonStyle(KeyStyle(primary:true))
            }
            Spacer(minLength:0)
        }.frame(maxWidth:.infinity,maxHeight:.infinity)
        .background(RoundedRectangle(cornerRadius:14).fill(LinearGradient(colors:[Rail.well,Rail.night],startPoint:.top,endPoint:.bottom)))
    }

    var body: some View {
        VStack(spacing:11) {
            header
            if m.phase != .ready {
                if m.phase == .failed { quiet("Couldn’t read your ranges","Your stored data is untouched. Try reading it again.") }
                else { quiet("Opening the gates","Reading your ranges and version list.") }
            } else {
                inputs
                if m.unsaved || m.warning != nil {
                    HStack {
                        Text(m.warning ?? "Changes are in memory only. Saving failed.").foregroundStyle(Rail.stop)
                        Spacer()
                        if m.warning != nil { Button("Dismiss") { m.warning = nil } }
                        else { Button("Retry") { Task { await m.flush() } } }
                    }.frame(height:55)
                } else { limits }
                if saved || c.previewExample == "Saved ranges" { library }
                else if m.report.issue != nil { quiet("Check the range","Your versions will wait here while you edit the range.") }
                else if count > 0 { lanes }
                else {
                    quiet(m.report.rule == nil ? "Ready for a range" : "Ready for versions", "Enter a range and a list of full versions to watch each one try the gate.")
                }
                HStack(spacing:6) {
                    Image(systemName:"info.circle")
                    Text("A prerelease needs a tag on the same major, minor and patch in the matching choice.")
                    Spacer()
                }.font(.system(size:12)).foregroundStyle(Rail.mist)
            }
        }
        .padding(16).frame(width:c.size.width,height:c.size.height)
        .background(LinearGradient(colors:[Rail.slate,Rail.well,Rail.night],startPoint:.topLeading,endPoint:.bottomTrailing))
        .foregroundStyle(Rail.ice).buttonStyle(KeyStyle()).task { await m.load() }
        .onReceive(NotificationCenter.default.publisher(for:.NSCalendarDayChanged)) { _ in today = Date() }
    }
}
