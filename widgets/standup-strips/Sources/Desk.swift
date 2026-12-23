import SwiftUI
import DockMagicKit

extension View {
    func printBox(_ color:Color = paper,_ radius:CGFloat = 6)->some View {
        background(RoundedRectangle(cornerRadius:radius).fill(color.gradient).shadow(color:ink,radius:0,x:2,y:3))
        .overlay(RoundedRectangle(cornerRadius:radius).stroke(ink,lineWidth:2))
    }
}
struct Press:ButtonStyle {
    var fill:Color
    func makeBody(configuration:Configuration)->some View {
        configuration.label.font(type(13)).padding(.horizontal,9).frame(minHeight:26)
            .printBox(configuration.isPressed ? paints[0] : fill).offset(y:configuration.isPressed ? 2 : 0)
    }
}
struct Desk:View {
    let c:PopupContext
    @ObservedObject var store = Store.shared
    @Environment(\.accessibilityReduceMotion) var reduce
    @State var query = ""
    @State var deleting:Date?
    @State var history = false
    @State var hovering:String?
    @State var removing:String?
    @State var copied:String?
    @FocusState var focus:Bool
    var book:Book { c.isPreview ? (c.previewState == .empty ? Book() : Book.demo) : store.book }
    var state:String { c.isPreview ? (c.previewState == .failed ? "Retry" : c.previewState == .loading ? "Opening" : "") : store.status }
    var date:Date {c.isPreview ? book.page.day : Date()}
    var speech:Bool {c.previewExample == "Present" || book.end != nil}
    func change(_ block:(inout Book)->Void){if !c.isPreview {store.change(block)}}
    func field(_ hint:String,_ binding:Binding<String>)->some View {
        TextField("",text:binding).environment(\.colorScheme,.light).foregroundStyle(ink)
            .background(alignment:.leading){if binding.wrappedValue.isEmpty {Text(hint).foregroundStyle(ink.opacity(0.7))}}
            .textFieldStyle(.plain).font(.system(size:14,weight:.medium)).padding(9).printBox(.white).focused($focus)
    }
    func row(_ i:Int,_ n:Note)->some View {
        let key = String(i) + n.id.uuidString
        return VStack(alignment:.leading,spacing:5){
            HStack(alignment:.top,spacing:5){
                if i != 2 {
                    Button { change{$0.page.toggle(i,n.id)} } label:{
                        Image(systemName:n.done ? "checkmark.square.fill" : "square").font(.system(size:18,weight:.bold)).frame(width:22,height:22)
                    }.buttonStyle(.plain).accessibilityLabel(n.done ? "Mark unfinished" : "Mark done")
                }
                Text(n.text+(i == 2 ? n.age(date) : "")).font(.system(size:14,weight:.semibold,design:.rounded)).fixedSize(horizontal:false,vertical:true).padding(.top,2).frame(maxWidth:.infinity,alignment:.leading)
                if hovering == key && removing != key {
                    HStack(spacing:1){
                        Button {
                            change{$0.editing = n.id;$0.lane = i;$0.draft = n.text}
                            focus = true
                        } label:{ Image(systemName:"pencil").frame(width:21,height:22) }
                        .disabled(book.editing != nil || !(book.draft ?? "").isEmpty)
                        .help("Edit").accessibilityLabel("Edit")
                        Button { removing = key } label:{
                            Image(systemName:"trash").foregroundStyle(red).frame(width:21,height:22)
                        }.help("Remove").accessibilityLabel("Remove")
                    }.buttonStyle(.plain).font(.system(size:13,weight:.bold))
                }
            }
            if removing == key {
                HStack {
                    Spacer()
                    Button("Cancel"){removing = nil}
                    Button("Delete"){
                        change{ b in
                            b.page.rows[i].removeAll{$0.id == n.id}
                            if b.editing == n.id {b.editing = nil;b.draft = nil}
                        }
                        removing = nil
                    }.buttonStyle(Press(fill:paints[2]))
                }.buttonStyle(.plain).font(type(12)).frame(height:28)
            }
            Rectangle().fill(ink.opacity(0.23)).frame(height:1)
        }.contentShape(Rectangle()).onHover { inside in
            if inside { hovering = key } else if hovering == key { hovering = nil }
        }
    }
    func panel(_ i:Int, snapshot:Page? = nil)->some View {
        let page = snapshot ?? book.page
        let rows = page.rows[i]
        let count = i == 1 ? page.open : rows.count
        return VStack(spacing:0){
            HStack {
                Buddy(alert:i == 2 && count > 0).frame(width:38,height:38).rotationEffect(.degrees(Double(i-1)*12))
                Text(titles[i]).font(type(20))
                Spacer()
                Text("\(count)").font(type(21)).minimumScaleFactor(0.6)
            }.padding(10).background(Dots()).background(paints[i])
            Rectangle().frame(height:2)
            if rows.isEmpty {
                VStack(spacing:10){
                    Buddy().frame(width:58,height:58).rotationEffect(.degrees(-10))
                    Text(["What did you finish?","What’s on the list?","All clear!"][i]).font(type(15))
                }.frame(maxWidth:.infinity,maxHeight:.infinity)
            } else {
                ScrollView {LazyVStack(spacing:7){ForEach(rows){n in row(i,n)}}.padding(9)}
            }
            Button(i == 2 ? "+ Add blocker" : "+ Add task"){
                change{$0.lane = i}
                focus = true
            }.disabled(book.editing != nil).buttonStyle(Press(fill:paints[i])).padding(.bottom,11)
        }.frame(maxWidth:.infinity,maxHeight:.infinity).background(paper).clipShape(RoundedRectangle(cornerRadius:6)).printBox()
    }
    func commit(){
        let index = book.lane ?? 1
        change{ b in
            if b.page.put(index,b.draft ?? "",b.editing,Date()){
                b.draft = nil;b.editing = nil
            }
        }
    }
    var composer:some View {
        HStack(spacing:10){
            Text(titles[book.lane ?? 1]).font(type(15))
            field("Write a short update…",Binding(get:{book.draft ?? ""},set:{s in change{$0.draft = s}})).onSubmit{commit()}
            if book.draft != nil {
                Button("Cancel"){change{$0.editing = nil;$0.draft = nil}}
            }
            Button(book.editing == nil ? "Add" : "Save"){commit()}.buttonStyle(Press(fill:paints[0])).disabled(clean(book.draft ?? "").isEmpty)
        }
    }
    var archive:some View {
        let pages = book.search(query)
        return VStack{
            field("Search past strips…",$query)
            if pages.isEmpty {
                Buddy().frame(width:90,height:90).padding(.top,52)
                Text(query.isEmpty ? "Your first strip goes here next workday." : "No matching strips").font(type(19))
                Spacer()
            } else {
                ScrollView {
                    LazyVStack(spacing:12){
                        ForEach(pages,id:\.day){p in
                            VStack(alignment:.leading,spacing:6){
                                HStack {
                                    Text(stamp(p.day)).font(type(17)).padding(4).background(paints[0])
                                    Spacer()
                                    if deleting == p.day {
                                        Button("Cancel"){deleting = nil}
                                        Button("Delete strip"){change{$0.past.removeAll{$0.day == p.day}};deleting = nil}
                                    } else {Button("Remove"){deleting = p.day}}
                                }
                                Text(p.bullets(p.day)).fixedSize(horizontal:false,vertical:true)
                            }.frame(maxWidth:.infinity,alignment:.leading).padding(12).printBox()
                        }
                    }.padding(5)
                }
            }
        }
    }
    var presenting:some View {
        let i = book.panel ?? 0
        let list = book.page.lines(i,at:date)
        return VStack(spacing:2){
            VStack(spacing:12){
                Text(titles[i]).font(type(25)).padding(5).background(paints[i])
                GeometryReader { geo in
                    ScrollView {
                        Text(list.isEmpty ? (i == 2 ? "No blockers!" : "Nothing to report.") : list.joined(separator:"\n"))
                            .font(.system(size:list.count > 3 ? 31 : 39,weight:.bold,design:.rounded))
                            .multilineTextAlignment(.center).fixedSize(horizontal:false,vertical:true)
                            .frame(maxWidth:.infinity,minHeight:geo.size.height)
                    }
                }
            }.padding(18).padding(.bottom,32)
            .background {
                ReadingBubble().fill(.white).shadow(color:ink,radius:0,x:2,y:3)
                    .overlay(ReadingBubble().stroke(ink,style:StrokeStyle(lineWidth:3,lineJoin:.round)))
            }.id(i).transition(.scale(scale:0.68,anchor:.bottomLeading))
            HStack(spacing:15){
                Buddy().frame(width:63,height:63).rotationEffect(.degrees(-12))
                if let end = book.end {
                    PresentationClock(context:c, end:end).id(end)
                } else if c.isPreview {
                    Text("2:00").font(type(28))
                }
                Spacer()
                if i > 0 {Button("Back"){change{$0.panel = i-1}}}
                Button(i == 2 ? "Finish" : "Next panel"){
                    change{if i == 2 {$0.end = nil}else{$0.panel = i+1}}
                }.buttonStyle(Press(fill:paints[0]))
            }
        }.animation(reduce ? nil : .easeOut(duration:0.25),value:i)
    }
    var body:some View {
        VStack(spacing:15){
            HStack(spacing:12){
                Text("Standup Strips").font(type(27)).rotationEffect(.degrees(-3))
                Text(stamp(book.page.day)).font(type(13))
                Spacer()
                if state == "Unsaved" {Button("Unsaved · Retry"){change{_ in}};Button(history ? "Back" : "History"){history.toggle();change{$0.end = nil}}}
                else if state.isEmpty {
                    if speech {Button("Stop"){change{$0.end = nil}}}
                    else if history || c.previewExample == "History" {Button("Back to strip"){history = false}}
                    else {
                        Button("History"){history = true}
                        Button(copied == book.page.bullets(date) ? "Copied!" : copied == "failed" ? "Retry copy" : "Copy update"){
                            let s = book.page.bullets(date)
                            Task {do {try await DM.copy(s);copied = s} catch {copied = "failed"}
                            try? await Task.sleep(for:.seconds(2));copied = nil}
                        }
                        Button("Present"){change{$0.panel = 0;$0.end = Date().addingTimeInterval(120)}}.buttonStyle(Press(fill:paints[0]))
                    }
                }
            }
            if state == "Opening" || state == "Retry" {
                HStack{ ForEach(0..<3){i in
                    VStack(spacing:14){
                        Buddy(alert:i == 2 && state == "Retry").frame(width:78,height:78)
                        Text(titles[i]).font(type(20))
                    }.frame(maxWidth:.infinity,maxHeight:.infinity).background(Dots()).printBox(paints[i])
                }}
                if state == "Retry" {Button("Couldn’t read strips · Retry"){store.load()}}
                else {Text("Opening your strips…").font(type(16))}
            } else if speech {presenting}
            else if history || c.previewExample == "History" {archive}
            else {
                GeometryReader { geo in
                    let width = (geo.size.width - 20) / 3
                    HStack(spacing:10) {
                        Handoff(store:store,tile:false,visible:!c.isPreview,slots:2,gap:10) {
                            HStack(spacing:10){panel(0);panel(1)}
                        } cell: { page,index in panel(index,snapshot:page) }
                        .frame(width:width*2+10)
                        panel(2).frame(width:width)
                    }
                }
                composer
            }
        }.animation(reduce ? nil : .easeOut(duration:0.26),value:speech)
        .buttonStyle(Press(fill:paper)).foregroundStyle(ink).tint(ink).padding(18)
        .frame(maxWidth:.infinity,maxHeight:.infinity).background(Dots()).background(paints[1].gradient)
        .onAppear{if !c.isPreview {store.roll()}}
    }
}

struct PresentationClock: View {
    let context: PopupContext
    let end: Date
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var expired = false

    static func label(until end: Date, at now: Date) -> String {
        let remaining = end.timeIntervalSince(now)
        guard remaining.isFinite, remaining > 0 else { return "Time’s up!" }
        let seconds = Int(ceil(min(120, remaining)))
        return String(format: "%d:%02d", seconds / 60, seconds % 60)
    }

    var body: some View {
        Group {
            if expired || end <= Date() {
                Text("Time’s up!")
            } else if reduce {
                // DockMagic pauses animation frames under Reduce Motion.
                Text(timerInterval: end.addingTimeInterval(-120)...end, countsDown: true)
                    .frame(width: 100, alignment: .leading)
            } else {
                DMAnimation(context, fps: 1) { _ in
                    Text(Self.label(until: end, at: Date()))
                }
            }
        }
        .font(type(28)).monospacedDigit()
        .task(id: end) {
            // Remove the animation once, without writing the clock back to storage.
            let delay = end.timeIntervalSinceNow
            if delay.isFinite && delay > 0 {
                do { try await Task.sleep(for: .seconds(min(120, delay))) }
                catch { return }
            }
            expired = true
        }
    }
}

struct ReadingBubble: Shape {
    func path(in r: CGRect) -> Path {
        let w = r.width, h = r.height - 32
        var p = Path()
        p.move(to: CGPoint(x:32,y:0))
        p.addLine(to: CGPoint(x:w-32,y:0))
        p.addQuadCurve(to: CGPoint(x:w,y:32), control:CGPoint(x:w,y:0))
        p.addLine(to: CGPoint(x:w,y:h-32))
        p.addQuadCurve(to: CGPoint(x:w-32,y:h), control:CGPoint(x:w,y:h))
        p.addLine(to: CGPoint(x:138,y:h))
        p.addQuadCurve(to: CGPoint(x:48,y:h+32), control:CGPoint(x:108,y:h+28))
        p.addQuadCurve(to: CGPoint(x:76,y:h), control:CGPoint(x:72,y:h+16))
        p.addLine(to: CGPoint(x:32,y:h))
        p.addQuadCurve(to: CGPoint(x:0,y:h-32), control:CGPoint(x:0,y:h))
        p.addLine(to: CGPoint(x:0,y:32))
        p.addQuadCurve(to: CGPoint(x:32,y:0), control:.zero)
        p.closeSubpath()
        return p
    }
}
