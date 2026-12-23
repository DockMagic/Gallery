import DockMagicKit
import SwiftUI

struct KeyCap:ButtonStyle {
    var color:Color
    @Environment(\.isEnabled) var enabled
    func makeBody(configuration:Configuration)->some View {
        configuration.label.font(typeface(13)).lineLimit(1).padding(.horizontal,10).frame(height:30)
            .foregroundStyle(ink)
            .background(LinearGradient(colors:[.white.opacity(0.38),.clear],startPoint:.top,endPoint:.bottom),in:RoundedRectangle(cornerRadius:10))
            .background(color,in:RoundedRectangle(cornerRadius:10))
            .shadow(color:color.opacity(0.42),radius:0,y:configuration.isPressed ? 0:3)
            .offset(y:configuration.isPressed ? 2:0).opacity(enabled ? 1:0.48)
    }
}
struct Panel:View {
    let c:PopupContext
    @ObservedObject var v=Vault.shared
    @Environment(\.accessibilityReduceMotion) var quiet
    @State private var page="Play"
    @State private var error=""
    var b:Bank {display(v.bank,c.isPreview,c.previewState,c.previewExample)}
    var status:String {message(v.status,c.isPreview,c.previewState)}
    var first:Bool {b.kids[0].name.isEmpty}
    var tab:String {first ? "Setup":["Countdown","Offline","Full chutes","Spending"].contains(c.previewExample ?? "") ? "Play":c.previewExample ?? page}
    func field(_ j:Int,_ hint:String)->some View {
        TextField("",text:Binding(get:{b.drafts?[j] ?? ""},set:{ text in
            error=""
            v.change{$0.drafts?[j]=text}
        }),prompt:Text(hint).foregroundColor(.white.opacity(0.65)))
        .textFieldStyle(.plain).font(typeface(14)).padding(10).background(ink,in:RoundedRectangle(cornerRadius:10))
        .overlay(RoundedRectangle(cornerRadius:10).stroke(.white.opacity(0.27)))
    }
    var body:some View {
        VStack(spacing:14){
            HStack {
                Text("Screen Tokens").font(typeface(24))
                Spacer()
                Text("1 token = 15 min").font(typeface(13)).foregroundStyle(lemon)
            }
            HStack(spacing:16) { forChild(0); forChild(1) }
            if !v.warning.isEmpty && !c.isPreview {
                Button(v.warning){v.change{_ in}}.buttonStyle(KeyCap(color:lemon))
            }
            if !status.isEmpty {
                Spacer()
                Text(status=="Loading" ? "Loading your tokens" : "Couldn’t read your saved tokens.").font(typeface(17))
                if status != "Loading" {Button("Try again"){v.load()}}
                Spacer()
            } else {
                if !first {
                    HStack {
                        ForEach(["Play","Jobs","Week log","Setup"],id:\.self){ t in
                            Button {page=t;error=""} label:{Text(t).frame(maxWidth:.infinity)}
                                .buttonStyle(KeyCap(color:t==tab ? mint:.white.opacity(0.74)))
                        }
                    }
                }
                if !error.isEmpty {Text(error).font(typeface(12)).foregroundStyle(lemon)}
                if tab=="Setup" {ScrollView {setup}}
                else if tab=="Week log" {history}
                else {jobs}
            }
        }.padding(18).frame(width:c.size.width,height:c.size.height,alignment:.top)
        .foregroundStyle(.white).buttonStyle(KeyCap(color:lemon))
        .background(LinearGradient(colors:[Color(red:0.24,green:0.21,blue:0.47),ink,Color(red:0.14,green:0.13,blue:0.32)],startPoint:.topLeading,endPoint:.bottomTrailing))
        .onAppear{if !c.isPreview {v.refresh()}}
    }
    func forChild(_ i:Int)->some View {
        let k=b.kids[i]
        let color=plastic(i)
        return VStack(spacing:10){
            HStack(spacing:9){
                Chute(i:i,count:b.balance(i),drop:v.drops[i],samplePhase:c.previewExample=="Spending" && i==0 ? 0.52:nil).frame(width:64,height:status.isEmpty ? 118:212)
                VStack(alignment:.leading,spacing:3){
                    Text(first ? (i==0 ? "Gold":"Aqua") : k.name).font(typeface(16)).lineLimit(2).help(k.name)
                    if !first {
                        Text(b.minutes(i)).font(typeface(25)).lineLimit(1).minimumScaleFactor(0.55).foregroundStyle(color)
                        Text(b.balance(i)==1 ? "1 token":"\(b.balance(i)) tokens").font(typeface(12))
                        if k.paid>0 {
                            Text(k.paid==1 ? "1 block ready to start":"\(k.paid) blocks ready to start")
                                .font(typeface(12)).foregroundStyle(color).fixedSize(horizontal:false,vertical:true)
                        }
                    } else {Text("Empty chute").font(typeface(13)).foregroundStyle(color)}
                }.frame(maxWidth:.infinity,alignment:.leading)
            }
            if !first && tab=="Play" {
                Button {v.spend(i,quiet:quiet)} label:{Text("Spend 1 token").frame(maxWidth:.infinity)}
                    .buttonStyle(KeyCap(color:color)).disabled(b.balance(i)==0)
                if let end=k.end {
                    Button { v.timer(i,stop:true) } label: {
                        BlockCountdown(context:c,end:end).id(end)
                            .monospacedDigit().frame(maxWidth:.infinity)
                    }.buttonStyle(KeyCap(color:color))
                } else if k.paid>0 {
                    Button {v.timer(i,stop:false)} label:{Text("Start 15 min").frame(maxWidth:.infinity)}
                        .buttonStyle(KeyCap(color:color))
                } else {
                    Text(b.balance(i)>0 ? "Spend a token first":"Earn a token first")
                        .font(typeface(13)).foregroundStyle(color).frame(height:30)
                }
                if k.alertFailed==true { Text(k.end==nil ? "Alert may still sound":"Notifications off").font(typeface(11)) }
            }
        }.padding(10).frame(maxWidth:.infinity)
        .background(ink.opacity(0.54),in:RoundedRectangle(cornerRadius:18))
        .overlay(RoundedRectangle(cornerRadius:18).stroke(color.opacity(0.5),lineWidth:1.5))
    }
    var setup:some View {
        VStack(alignment:.leading,spacing:first ? 12:7){
            Text(first ? "Set up both chutes" : "Weekly allowance").font(typeface(18))
            Text("Enter two different names and starting tokens per week.").font(.system(size:13))
            ForEach(0..<2,id:\.self){ i in
                HStack {
                    Text(i==0 ? "Gold":"Aqua").foregroundStyle(plastic(i)).font(typeface(14)).frame(width:44)
                    field(i,"Name")
                    field(i+2,"Tokens").frame(width:105)
                }
            }
            Text("Changes apply this week. Every Monday, up to 4 unused tokens carry over. Queued blocks expire.").font(.system(size:13)).fixedSize(horizontal:false,vertical:true)
            Button {
                let d=b.drafts ?? []
                var valid=false
                let wasFirst=first
                if v.change({valid=$0.configure(Array(d.prefix(2)),Array(d.dropFirst(2).prefix(2)))}) && valid {
                    page=wasFirst ? "Jobs":"Play";error=""
                } else {error="Use distinct names and 0–10080 whole tokens. Cover past spending."}
            } label:{Text(first ? "Set allowances":"Apply changes").frame(maxWidth:.infinity)}
            Spacer(minLength:0)
        }
    }
    var jobs:some View {
        VStack(spacing:10){
            if tab=="Jobs" {
                HStack {
                    field(4,"New job")
                    Button("Add job"){
                        var added=false
                        if v.change({added=$0.add($0.drafts?[4] ?? ""); if added {$0.drafts?[4]=""}}),added {error=""}
                        else {error="Enter a new job name."}
                    }
                }
            } else {
                HStack {Text("Give a token for a job").font(typeface(16));Spacer()}
            }
            if b.jobs.isEmpty {
                Spacer()
                Text("No jobs yet").font(typeface(16))
                if tab=="Play" {Button("List a job"){page="Jobs"}}
                else {Text("Add a job above to start awarding tokens.")}
                Spacer()
            } else {
                ScrollView {
                    LazyVStack(spacing:9){
                        ForEach(b.jobs,id:\.self){ job in
                            HStack {
                                if tab=="Jobs" {
                                    jobEditor(job)
                                } else {
                                    Text(job).fixedSize(horizontal:false,vertical:true)
                                    Spacer()
                                    ForEach(0..<2,id:\.self){ i in
                                        Button("+1 \(b.kids[i].name)"){v.change{_=($0.record(i,job:job))}}
                                            .buttonStyle(KeyCap(color:plastic(i))).frame(maxWidth:110)
                                    }
                                }
                            }.padding(6).background(.white.opacity(0.08),in:RoundedRectangle(cornerRadius:12))
                        }
                    }
                }
            }
        }.font(.system(size:14,weight:.semibold))
    }
    @ViewBuilder func jobEditor(_ job:String)->some View {
        if b.edits?[job] != nil {
            TextField("Job name",text:Binding(get:{b.edits?[job] ?? job},set:{ value in
                error=""
                v.change{$0.edits?[job]=value}
            }))
            .textFieldStyle(.plain).padding(9).background(ink,in:RoundedRectangle(cornerRadius:10))
            .overlay(RoundedRectangle(cornerRadius:10).stroke(mint.opacity(0.65)))
            .onSubmit {saveJob(job)}
            Button("Save"){saveJob(job)}.buttonStyle(KeyCap(color:mint))
            Button("Cancel"){error="";v.change{$0.edits?[job]=nil}}
                .buttonStyle(KeyCap(color:.white.opacity(0.8)))
        } else {
            Text(job).fixedSize(horizontal:false,vertical:true)
            Spacer()
            Button("Rename"){
                error=""
                v.change{ bank in
                    if bank.edits==nil {bank.edits=[:]}
                    bank.edits?[job]=job
                }
            }.buttonStyle(KeyCap(color:mint))
            Button("Remove"){error="";v.change{$0.jobs.removeAll{$0==job};$0.edits?[job]=nil}}
        }
    }
    func saveJob(_ job:String) {
        var saved=false
        if v.change({ bank in saved=bank.rename(job,to:bank.edits?[job] ?? "") }) {
            error=saved ? "" : "Enter a nonblank job name that isn’t already listed."
        }
    }
    var history:some View {
        let bank=b
        return ScrollView {
            VStack(alignment:.leading,spacing:10){
                Text("Week of "+bank.monday.formatted(.dateTime.locale(Locale(identifier:"en_US")).month().day())).font(typeface(17))
                ForEach(0..<2,id:\.self){i in
                    let k=bank.kids[i]
                    Text("\(k.name) • \(k.start) start + \(k.carry) carried").foregroundStyle(plastic(i))
                }
                if bank.log.isEmpty {Text("No jobs rewarded or blocks spent this week.")}
                ForEach(Array(bank.log.reversed()),id:\.id){ e in
                    HStack {
                        VStack(alignment:.leading,spacing:3){
                            Text(e.date.formatted(.dateTime.locale(Locale(identifier:"en_US")).weekday().hour().minute())).font(typeface(12))
                            Text(bank.kids[e.child].name+" • "+e.label).fixedSize(horizontal:false,vertical:true)
                        }
                        Spacer()
                        Text(e.delta>0 ? "+1 token":"−1 token").fixedSize()
                        Button("Undo"){error=v.undo(e.id)}
                            .buttonStyle(KeyCap(color:plastic(e.child))).fixedSize()
                            .accessibilityLabel("Undo "+e.label+" for "+bank.kids[e.child].name)
                    }.foregroundStyle(plastic(e.child)).padding(9).background(.white.opacity(0.08),in:RoundedRectangle(cornerRadius:10))
                }
            }.frame(maxWidth:.infinity,alignment:.leading)
        }.font(.system(size:14,weight:.semibold))
    }
}

struct BlockClock {
    let end:Date

    func remaining(at now:Date) -> Int {
        let interval=end.timeIntervalSince(now)
        guard interval.isFinite else { return 0 }
        return Int(min(900,max(0,ceil(interval))))
    }

    func label(at now:Date) -> String {
        let seconds=remaining(at:now)
        if seconds==0 { return "Time’s up • Done" }
        return String(format:"%d:%02d • Stop",seconds/60,seconds%60)
    }
}

private struct BlockCountdown:View {
    let context:PopupContext
    let end:Date
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var finished=false

    var body:some View {
        let clock=BlockClock(end:end)
        let now=Date()
        if finished || clock.remaining(at:now)==0 {
            Text("Time’s up • Done")
        } else if reduceMotion {
            // DockMagic pauses animation under Reduce Motion. Use bounded system timer text.
            HStack(spacing:4) {
                Text(timerInterval:now...end,countsDown:true).multilineTextAlignment(.trailing).frame(width:48)
                Text("• Stop").fixedSize()
            }
            .fixedSize()
            .task {
                do {
                    try await Task.sleep(for:.seconds(min(900,max(0,end.timeIntervalSinceNow))))
                    if !Task.isCancelled { finished=clock.remaining(at:Date())==0 }
                } catch { return }
            }
        } else {
            DMAnimation(context,fps:1) { _ in
                let instant=Date()
                Text(clock.label(at:instant))
                    .onChange(of:clock.remaining(at:instant)==0,initial:true) { _, expired in
                        if expired { finished=true }
                    }
            }
        }
    }
}
