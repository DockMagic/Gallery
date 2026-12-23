import SwiftUI
import DockMagicKit

private let ink = Color(red:0.15,green:0.32,blue:0.28)
private let rust = Color(red:0.52,green:0.20,blue:0.05)
private struct PlantTag:Shape {
    func path(in rect:CGRect)->Path {
        Path { p in
            p.move(to:CGPoint(x:0,y:rect.midY))
            p.addLine(to:CGPoint(x:16,y:0))
            p.addLine(to:CGPoint(x:rect.width,y:0))
            p.addLine(to:CGPoint(x:rect.width,y:rect.height))
            p.addLine(to:CGPoint(x:16,y:rect.height))
            p.closeSubpath()
        }
    }
}
private struct Daylight:View {
    var body:some View {
        LinearGradient(colors:[Color(red:0.74,green:0.89,blue:0.90),Color(red:1,green:0.96,blue:0.83),Color(red:0.94,green:0.80,blue:0.62)],startPoint:.top,endPoint:.bottom)
            .overlay {
                Canvas { g,size in
                    for x:CGFloat in [-110,84,278,472] {
                        var shaft = Path()
                        shaft.move(to:.init(x:x,y:0))
                        shaft.addLine(to:.init(x:x+158,y:0))
                        shaft.addLine(to:.init(x:x-52,y:size.height))
                        shaft.addLine(to:.init(x:x-210,y:size.height))
                        g.fill(shaft,with:.color(.white.opacity(0.28)))
                    }
                }
            }
    }
}

struct Panel:View {
    let c:PopupContext
    @ObservedObject var book = Book.shared
    @Environment(\.accessibilityReduceMotion) var reduce
    @State private var results = false
    @State private var growing:UUID?
    @State private var focusName = ""
    @State private var error = ""
    var j:Journal {c.isPreview ? sampleBook(c.previewState,c.previewExample) : book.journal}
    var showing:Bool {c.isPreview ? c.previewExample == "Results" : results}
    func field(_ title:String,_ binding:Binding<String>) -> some View {
        TextField(title,text:binding).textFieldStyle(.plain).padding(8).background(.white.opacity(0.88),in:RoundedRectangle(cornerRadius:7)).overlay(RoundedRectangle(cornerRadius:7).stroke(ink.opacity(0.25)))
            .onChange(of:binding.wrappedValue){_,_ in error = ""}
    }
    func action(_ title:String,_ run:@escaping ()->Void) -> some View {
        Button(action:run){Text(title).fontWeight(.bold).padding(.horizontal,12).frame(height:32).background(pine,in:RoundedRectangle(cornerRadius:8)).foregroundStyle(.white)}.buttonStyle(.plain)
    }
    func date(_ d:Date)->String {
        let f = DateFormatter()
        f.locale = Locale(identifier:"en_US_POSIX")
        f.dateFormat = "MMM d, yyyy"
        return f.string(from:d)
    }
    var form:some View {
        VStack(alignment:.leading,spacing:8){
            Text("New test").font(.system(size:16,weight:.bold,design:.serif))
            field("Packet name, e.g. Basil 2024",$book.journal.name)
            HStack {
                field("Seeds tested",$book.journal.count)
                field("Days to wait",$book.journal.days)
                action("Start test"){
                    guard let t = Trial.make(j.name,j.count,j.days) else {
                        error = "Enter a short packet name, 1–999,999,999 seeds and 1–36,500 whole days."
                        return
                    }
                    var copy = j
                    copy.trials.append(t)
                    copy.name = ""
                    copy.count = ""
                    copy.days = ""
                    guard (try? copy.encoded()) != nil else {error = "Journal full. Shorten your draft before saving."; return}
                    book.journal = copy
                    book.tick()
                    error = ""
                }
            }
            if !error.isEmpty {Text(error).foregroundStyle(rust).font(.caption)}
        }
    }
    func row(_ t:Trial)->some View {
        let ready = t.left(book.today) == 0
        let key = t.id.uuidString
        let draft = Binding<String>(get:{j.drafts?[key] ?? ""},set:{book.journal.drafts?[key] = $0})
        return VStack(alignment:.leading,spacing:7){
            HStack(alignment:.firstTextBaseline) {
                Text(t.name).font(.system(size:16,weight:.bold,design:.serif)).fixedSize(horizontal:false,vertical:true)
                Spacer()
                Text("Check " + date(t.due)).font(.caption).foregroundStyle(ink).fixedSize()
            }.padding(.horizontal,7)
            Sill(trial:t,strip:true)
                .shadow(color:.brown.opacity(0.14),radius:3,y:2)
                .overlay(alignment:.trailing) {
                    VStack(spacing:4) {
                        Text(t.status(book.today)).font(.system(size:15,weight:.bold,design:.rounded))
                            .frame(width:107,height:28).padding(.leading,15)
                            .background(PlantTag().fill(ready ? honey : leaf))
                            .overlay(PlantTag().stroke(ink.opacity(0.45),lineWidth:0.8))
                            .rotationEffect(.degrees(-3))
                        Text(String(t.tested) + (t.tested == 1 ? " seed" : " seeds")).font(.system(size:12,weight:.medium))
                        if t.tested > 60 {Text("60 shown").font(.system(size:10))}
                    }.padding(.trailing,20).padding(.top,13)
                }
                .padding(.vertical,-7)
            if ready {
                HStack{
                    field("Sprouted (0–\(t.tested))",draft)
                    action("Save result"){
                        var copy = j
                        guard copy.finish(t.id,draft.wrappedValue) else {error = "Enter a whole sprout count from 0 to \(t.tested)."; return}
                        guard (try? copy.encoded()) != nil else {error = "Journal full. Shorten your draft before saving."; return}
                        let animate = !reduce && (Int(draft.wrappedValue.trimmingCharacters(in:.whitespacesAndNewlines)) ?? 0) > 0
                        growing = animate ? t.id : nil
                        book.growth = animate ? 0 : 1
                        book.journal = copy
                        focusName = t.name.lowercased()
                        results = true
                        error = ""
                        if animate {
                            Task { @MainActor in
                                try? await Task.sleep(for:.milliseconds(60))
                                withAnimation(.easeOut(duration:0.86)){book.growth = 1}
                            }
                        }
                    }
                }
            }
        }.padding(.vertical,5)
    }
    var history:some View {
        let groups = j.history
        let names = groups.keys.sorted{a,b in a != b && (a == focusName || (b != focusName && a < b))}
        return ScrollView {
            LazyVStack(alignment:.leading,spacing:12) {
                if groups.isEmpty {Text("Save a sprout count to see results here.").foregroundStyle(ink)}
                ForEach(names,id:\.self){key in
                    let items = groups[key] ?? []
                    VStack(alignment:.leading,spacing:8){
                        Text(items.first?.name ?? key).font(.system(size:16,weight:.bold,design:.serif))
                        ForEach(items){t in
                            Sill(trial:t,wide:true,roots:growing == t.id ? book.growth : 1)
                                .frame(maxWidth:.infinity)
                            if t.tested > 60 {Text("Sample of 60 seeds").font(.caption).foregroundStyle(ink)}
                            Text("\(date(t.finished ?? t.due))  ·  \(String(t.sprouts ?? 0)) of \(String(t.tested)) sprouted").foregroundStyle(ink).font(.caption)
                            Text(t.result).bold().foregroundStyle(pine)
                        }
                    }.padding(12).background(.white.opacity(0.65),in:RoundedRectangle(cornerRadius:12))
                }
            }
        }
    }
    var body:some View {
        let failed = c.isPreview ? c.previewState == .failed : book.failed
        let loading = c.isPreview ? c.previewState == .loading : !book.loaded
        VStack(alignment:.leading,spacing:10){
            if failed || loading {
                VStack(spacing:16) {
                    Text("Sprout Test").font(.system(size:27,weight:.bold,design:.serif))
                    Sill(trial:nil).frame(width:316).clipShape(RoundedRectangle(cornerRadius:16))
                    Text(failed ? "Journal unavailable" : "Reading saved tests…").font(.headline)
                    if failed {
                        Text("Couldn’t read your journal. Your saved copy is untouched.").frame(width:280)
                        action("Try again"){Task {await book.load()}}
                    }
                }.multilineTextAlignment(.center).frame(maxWidth:.infinity,maxHeight:.infinity)
            } else {
                HStack {
                    VStack(alignment:.leading,spacing:6){
                        Text("Sprout Test").font(.system(size:27,weight:.bold,design:.serif))
                        Text(showing ? "Germination by packet" : j.readyCount(book.today) > 1 ? "\(j.readyCount(book.today)) ready" : j.active.first.map{"Next check · "+$0.status(book.today)} ?? "No active tests").foregroundStyle(ink)
                    }
                    Spacer()
                    Sill(trial:showing ? j.latest : (j.active.first ?? j.latest),roots:c.isPreview ? 1 : book.growth).frame(width:108)
                }
                Picker("Journal",selection:Binding(get:{showing},set:{results = $0; growing = nil; error = ""})){
                    Text("Tests (\(j.active.count))").tag(false)
                    Text("Results").tag(true)
                }.labelsHidden().pickerStyle(.segmented)
                if book.unsaved {
                    HStack{Text("Changes unsaved. Check storage.").foregroundStyle(rust); action("Retry"){book.save()}}
                }
                if showing {history}
                else {
                    form.padding(10).background(.white.opacity(0.46),in:RoundedRectangle(cornerRadius:12))
                    ScrollView {
                        LazyVStack(alignment:.leading,spacing:9){
                            if j.active.isEmpty {
                                Text("Fold the seeds into damp kitchen paper, then start a test above. Come back on the check date to count sprouts.").foregroundStyle(ink).lineSpacing(3).padding(.top,8)
                            }
                            ForEach(j.active){t in row(t)}
                        }.frame(maxWidth:.infinity,alignment:.leading)
                    }
                }
                if !book.warning.isEmpty {
                    HStack {Text(book.warning).font(.caption).foregroundStyle(rust); action("Retry"){book.remind()}}
                }
                Toggle("Remind me at 9 AM on check days",isOn:Binding(get:{j.alerts != false},set:{book.journal.alerts = $0})).toggleStyle(.switch).controlSize(.small)
            }

        }.font(.system(size:14)).foregroundStyle(pine).padding(18)
        .frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.topLeading)
        .background(Daylight())
        .environment(\.colorScheme,.light).tint(ink)
        .task {if !c.isPreview {await book.load(); book.tick()}}
    }
}
