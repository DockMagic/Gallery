import DockMagicKit
import SwiftUI

struct Press: ButtonStyle {
    var color: Color = .ivory
    var ink: Color = .ink
    var height: CGFloat = 32
    var expand = false
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size:14,weight:.bold,design:.rounded))
            .foregroundStyle(ink)
            .padding(.horizontal,9)
            .frame(maxWidth:expand ? .infinity:nil,minHeight:height)
            .background {
                RoundedRectangle(cornerRadius:4)
                    .fill(color.gradient)
                    .overlay(RoundedRectangle(cornerRadius:4).strokeBorder(.white.opacity(0.27)))
                    .shadow(color:Color(0x461905).opacity(0.52),radius:configuration.isPressed ? 0.4:1,y:configuration.isPressed ? 0:2)
            }
            .offset(y:configuration.isPressed ? 1:0)
            .contentShape(Rectangle())
    }
}

struct HuntPopup: View {
    let c: PopupContext
    @ObservedObject var file: CaseFile
    @State private var history = false
    @State private var showWindow = false
    @State private var removing: UUID?
    var stats: Findings { file.stats }
    var ready: Bool { file.state != .loading && file.state != .failed }
    var logOpen: Bool { history || c.previewExample == "Log" }
    var face: Face { Face(stats:stats,state:.ready) }

    var body: some View {
        VStack(spacing:12) {
            HStack(spacing:12) {
                HStack(spacing:10) {
                    Tack(red:false).frame(width:13,height:13)
                    Text("Trigger Hunt").font(.system(size:25,weight:.heavy,design:.serif))
                }.padding(.horizontal,16).frame(height:43)
                    .background(Paper()).rotationEffect(.degrees(-1.6))
                Spacer()
                if ready && file.book.draft == nil {
                    Button { showWindow.toggle() } label: {
                        HStack {
                            Text("Window").font(.system(size:12,weight:.medium,design:.monospaced))
                            Text("\(file.book.hours) " + (file.book.hours == 1 ? "hour":"hours"))
                            Image(systemName:showWindow ? "chevron.up":"chevron.down").font(.system(size:11,weight:.heavy))
                        }
                    }.buttonStyle(Press(color:.gold,height:36))
                } else {
                    Text("FOOD & SYMPTOM LOG").font(.system(size:13,weight:.bold,design:.monospaced))
                        .foregroundStyle(Color.ivory).padding(7).background(Color.ink.opacity(0.87))
                }
            }
            if !ready {
                unavailable
            } else {
                if file.state == .unsaved || file.state == .full {
                    HStack {
                        Text(file.state == .full ? "Log full. Shorten or remove an entry to save." : "Changes are only in memory. Save again.").bold()
                        Spacer()
                        Button("Retry") { file.save() }.buttonStyle(Press(height:26))
                    }.padding(6).foregroundStyle(Color.white).background(Color.rust)
                }
                if let d = file.book.draft {
                    EntryEditor(file:file,draft:d,page:c.previewExample == "Time" ? 2:(c.previewExample == "Hour" ? 1:0))
                } else if showWindow || c.previewExample == "Window" {
                    WindowSheet(file:file,close:{ showWindow = false })
                } else {
                    HStack(spacing:12) {
                        Button { start(.meal) } label: { Label("Add meal",systemImage:"fork.knife") }
                            .buttonStyle(Press(color:.sea,ink:.white,height:38,expand:true))
                        Button { start(.symptom) } label: { Label("Log symptom",systemImage:"waveform.path.ecg") }
                            .buttonStyle(Press(color:.rust,ink:.white,height:38,expand:true))
                    }
                    Evidence(amount:face.amount,linked:stats.leader != nil,captions:captions,surface:.popup(c),
                             count:stats.leader?.meals ?? (stats.results.isEmpty ? stats.closest?.meals ?? 0:0),
                             hits:stats.leader?.matches ?? 0)
                        .id("\(face.title)-\(face.amount ?? -1)")
                        .frame(height:108).padding(.horizontal,12)
                    HStack(spacing:10) {
                        Text(stats.days > 0 ? stats.daysLabel + " logged" : "New case").bold()
                        Rectangle().fill(Color.faded.opacity(0.5)).frame(width:1,height:14)
                        Text(summary).lineLimit(1).minimumScaleFactor(0.83)
                    }.font(.system(size:13,design:.monospaced))
                        .padding(.horizontal,13).frame(height:29)
                        .background(Paper(color:.gold,radius:1,depth:1))
                    sheet
                }
            }
        }
        .padding(20).frame(maxWidth:.infinity,maxHeight:.infinity)
        .background(Cork(radius:15,frame:8))
        .foregroundStyle(Color.ink)
        .environment(\.locale,Locale(identifier:"en_US"))
        .task { if !c.isPreview { await file.load() } }
    }

    func start(_ kind: RecordKind) {
        removing = nil
        file.update(recount:false) { $0.draft = Draft(kind) }
    }

    var captions: [String] {
        if let top = stats.leader { return [top.name,top.percent + " after"] }
        if !stats.results.isEmpty { return ["Meals","No matches"] }
        return [stats.closest?.name ?? "Meals","Symptoms"]
    }

    var summary: String {
        if let top = stats.leader { return "Symptoms after \(top.matches) of \(top.meals) meals" }
        if !stats.results.isEmpty { return "No links in this window" }
        if let food = stats.closest, food.waiting > 0 { return "\(food.meals) of 5 meals counted" }
        if stats.closest != nil { return face.detail + " with this food" }
        return "Start with a meal"
    }

    var sheet: some View {
        VStack(spacing:9) {
            HStack(spacing:8) {
                ForEach([false,true],id:\.self) { log in
                    Button(log ? (file.book.entries.isEmpty ? "Log":"Log (\(file.book.entries.count))") : "Patterns") {
                        history = log
                        removing = nil
                    }.buttonStyle(Press(color:log == logOpen ? .ink:Color(0xefd8a7),ink:log == logOpen ? .ivory:.faded,height:30))
                }
                Spacer()
                if stats.waiting > 0 {
                    Text(stats.waitingLabel).font(.system(size:13,weight:.bold))
                        .foregroundStyle(Color.ink).lineLimit(1).minimumScaleFactor(0.85)
                        .padding(.horizontal,8).padding(.vertical,4)
                        .background(Paper(color:.gold,radius:2,depth:1))
                }
                Tack(red:false).frame(width:13,height:13)
            }
            if logOpen && !file.book.entries.isEmpty {
                logList
            } else if stats.meals + stats.waiting == 0 {
                instructions
            } else {
                comparisons
            }
            VStack(spacing:3) {
                Text("Patterns, not causes.").font(.system(size:14,weight:.heavy,design:.serif)).foregroundStyle(Color.rust)
                Text("Each meal counts once, when symptoms start or its window closes.")
                    .font(.system(size:12,weight:.medium)).foregroundStyle(Color.faded)
            }
        }
        .padding(14).frame(maxWidth:.infinity,maxHeight:.infinity)
        .background(Paper(color:Color(0xfff4d9)))
    }

    var instructions: some View {
        VStack(alignment:.leading,spacing:12) {
            Text(logOpen ? "Your log is empty" : "How to start your case")
                .font(.system(size:20,weight:.bold,design:.serif))
            ForEach(["Add a meal and tag each food you ate.","Log when a symptom began and how strong it felt.","Compare rates after five counted meals with the same food."],id:\.self) { line in
                HStack(alignment:.top,spacing:9) {
                    Circle().fill(Color.sea).frame(width:7,height:7).padding(.top,5)
                    Text(line).font(.system(size:14,weight:.medium)).fixedSize(horizontal:false,vertical:true)
                }.frame(maxWidth:.infinity,alignment:.leading).padding(.bottom,4)
                    .overlay(alignment:.bottom) { Rectangle().fill(Color.sea.opacity(0.21)).frame(height:1) }
            }
        }.padding(.horizontal,8).frame(maxHeight:.infinity)
    }

    var comparisons: some View {
        VStack(spacing:5) {
            if !stats.results.isEmpty {
                HStack(spacing:12) {
                    Text("Food").frame(maxWidth:.infinity,alignment:.leading)
                    Text("With food").frame(width:117)
                    Text("Without food").frame(width:117)
                }.font(.system(size:13,weight:.bold,design:.monospaced)).foregroundStyle(Color.faded)
                .padding(.trailing,9)
            }
            ScrollView {
                LazyVStack(alignment:.leading,spacing:0) {
                    ForEach(stats.results) { row in
                        HStack(spacing:12) {
                            Text(row.name).font(.system(size:15,weight:.bold,design:.serif)).lineLimit(nil)
                                .frame(maxWidth:.infinity,alignment:.leading).fixedSize(horizontal:false,vertical:true)
                            rate(row.matches,row.meals,.rust)
                            rate(row.otherMatches,row.otherMeals,.sea)
                        }.padding(.vertical,9)
                        Divider().overlay(Color.faded.opacity(0.3))
                    }
                    if !stats.pending.isEmpty {
                        Text("Five counted meals needed per food (\(stats.pending.count))").font(.system(size:13,weight:.semibold)).foregroundColor(.faded).padding(.vertical,8)
                        ForEach(stats.pending) { row in
                            HStack {
                                Text(row.name).font(.system(size:15,weight:.semibold,design:.serif)).fixedSize(horizontal:false,vertical:true)
                                Spacer()
                                Text(row.waiting > 0 ? "\(row.meals) of 5 · \(row.waiting) waiting" : "\(row.meals) of 5 meals").font(.system(size:13,weight:.medium,design:.monospaced)).fixedSize()
                            }.padding(.vertical,5)
                        }
                    }
                }.padding(.trailing,9)
            }
        }
    }

    func rate(_ hits:Int,_ total:Int,_ color:Color) -> some View {
        VStack(spacing:4) {
            if total > 0 {
                HStack(spacing:4) {
                    Text("\(hits)/\(total)").font(.system(size:12,weight:.medium)).foregroundStyle(Color.faded)
                    Text(FoodResult.percent(hits,total)).font(.system(size:14,weight:.bold)).foregroundStyle(color)
                }.lineLimit(1).minimumScaleFactor(0.84).monospacedDigit()
                Capsule().fill(color.opacity(0.15)).frame(width:107,height:5)
                    .overlay(alignment:.leading) { Capsule().fill(color).frame(width:107*CGFloat(hits)/CGFloat(total)) }
            } else {
                Text("No meals").font(.system(size:13,weight:.medium)).foregroundStyle(Color.faded)
            }
        }.frame(width:117)
    }

    var logList: some View {
        ScrollView {
            LazyVStack(spacing:0) {
                ForEach(file.book.entries.sorted { $0.time > $1.time }) { e in
                    HStack {
                        VStack(alignment:.leading,spacing:4) {
                            Text(e.kind == .meal ? e.foods.joined(separator:" · ") : "Symptom · strength \(e.strength) of 5")
                                .font(.system(size:15,weight:.bold,design:.serif))
                                .foregroundColor(e.kind == .meal ? .sea:.rust).fixedSize(horizontal:false,vertical:true)
                            Text(Clock.label(e.time,"MMM d, yyyy  ·  HH:mm")).font(.system(size:12,design:.monospaced))
                        }
                        Spacer()
                        if removing == e.id {
                            Button("Keep") { removing = nil }.buttonStyle(Press(height:28))
                            Button("Confirm delete") {
                                file.update { $0.delete(e.id) }
                                removing = nil
                            }.buttonStyle(Press(color:.rust,ink:.white,height:28))
                        } else {
                            Button("Edit") {
                                file.update(recount:false) { $0.draft = Draft(editing:e) }
                                removing = nil
                            }.buttonStyle(Press(color:.sea,ink:.white,height:28))
                            Button("Delete") { removing = e.id }.buttonStyle(Press(ink:.rust,height:28))
                        }
                    }.padding(.vertical,12)
                    Divider().overlay(Color.faded.opacity(0.4))
                }
            }.padding(.trailing,10)
        }
    }

    var unavailable: some View {
        let failed = file.state == .failed
        return VStack(spacing:24) {
            Spacer()
            Evidence(amount:nil,linked:false,captions:["Meals","Symptoms"],surface:.popup(c)).frame(height:146)
            VStack(spacing:16) {
                Tack().frame(width:14,height:14)
                Text(failed ? "Couldn’t open your log" : "Opening your log")
                    .font(.system(size:22,weight:.bold,design:.serif))
                Text(failed ? "Your stored log has been left untouched. Try reading it again." : "Reading meals and symptoms saved on this Mac.")
                    .multilineTextAlignment(.center).font(.system(size:15,weight:.medium))
                if failed {
                    Button("Try again") { Task { await file.load() } }.buttonStyle(Press(color:.sea,ink:.white))
                }
            }.padding(24).frame(maxWidth:.infinity).background(Paper()).rotationEffect(.degrees(-1))
            Spacer()
        }.padding(.horizontal,16)
    }
}

struct WindowSheet: View {
    @ObservedObject var file: CaseFile
    let close: () -> Void
    func choose(_ n:Int) { file.update { $0.hours = Journal.window(n) } }
    var body: some View {
        VStack(spacing:18) {
            Tack().frame(width:15,height:15)
            Text("Time after each meal").font(.system(size:24,weight:.heavy,design:.serif))
            HStack(spacing:24) {
                Button("−") { choose(file.book.hours-1) }.disabled(file.book.hours==1).accessibilityLabel("One hour less")
                Text("\(file.book.hours) " + (file.book.hours == 1 ? "hour":"hours"))
                    .font(.system(size:26,weight:.bold,design:.monospaced)).frame(width:175)
                Button("+") { choose(file.book.hours+1) }.disabled(file.book.hours==168).accessibilityLabel("One hour more")
            }.buttonStyle(Press(color:.gold,height:36))
            HStack {
                ForEach([1,6,12,24,48,72,168],id:\.self) { hours in
                    Button("\(hours)h") { choose(hours) }
                        .buttonStyle(Press(color:hours == file.book.hours ? .sea:Color(0xefd8a7), ink:hours == file.book.hours ? .white:.ink))
                }
            }
            Text("A symptom that starts after a meal and within this window counts as a match. It can match several meals. Strength doesn’t affect the rates.")
            Text("Until a symptom starts or the window closes, the meal stays out of both rates. After five counted meals with a food, compare its rate with meals without it.")
            Spacer(minLength:0)
            Button("Done",action:close).buttonStyle(Press(color:.sea,ink:.white,height:38,expand:true))
        }.font(.system(size:15,weight:.medium)).lineSpacing(3).padding(24).frame(maxHeight:.infinity).background(Paper())
    }
}
