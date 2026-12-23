import SwiftUI
import DockMagicKit

struct GlassButton:ButtonStyle {
    var shade:Color = mint
    var selected = false
    func makeBody(configuration:Configuration)->some View {
        configuration.label.font(.system(size:13,weight:.semibold,design:.rounded))
            .padding(.horizontal,11).frame(minHeight:32)
            .foregroundStyle(selected ? ink:shade)
            .background(RoundedRectangle(cornerRadius:11).fill(
                LinearGradient(colors:[shade.opacity(selected ? 1:0.22),shade.opacity(selected ? 0.76:0.06)],startPoint:.top,endPoint:.bottom))
                .overlay(RoundedRectangle(cornerRadius:11).strokeBorder(shade.opacity(0.42))))
            .opacity(configuration.isPressed ? 0.6:1)
    }
}
struct Desk:View {
    let c:PopupContext
    @ObservedObject var model = Shelf.shared
    init(c:PopupContext) {
        self.c = c
        if c.isPreview {
            _page = State(initialValue:c.previewExample ?? "Home")
            _name = State(initialValue:"Japanese")
            _weekly = State(initialValue:"5")
            _target = State(initialValue:"100")
        }
    }
    @State var page = "Home"
    @State var minutes = "15"
    @State var skill = Skill.listening
    @State var date = Date()
    @State var editing:UUID?
    @State var name = ""
    @State var weekly = ""
    @State var target = ""
    @State var warning = ""
    @State var confirm = false
    var snap:Snapshot {Snapshot(model,c.isPreview,c.previewState)}
    var l:Language {snap.book.current}
    var day:Int {model.today}
    var week:[Session] {l.week(day)}
    func keepDraft(){
        guard !c.isPreview, ["Settings","New language","Log session","Edit session"].contains(page) else {return}
        guard [name,weekly,target,minutes].allSatisfy({$0.utf8.count < 2048}) else {return}
        model.keep(.init(page:page,name:name,weekly:weekly,target:target,minutes:minutes,skill:skill,day:Day.number(date),editing:editing))
    }
    func restore(){
        guard !c.isPreview,let d = model.book.draft,(-25567...Day.number()).contains(d.day) else {return}
        page = d.page
        name = d.name
        weekly = d.weekly
        target = d.target
        minutes = d.minutes
        skill = d.skill
        date = Day.date(d.day)
        editing = d.editing
    }
    func go(_ next:String){
        if model.book.draft != nil {model.keep(nil)}
        if next == "Home" && page != "Home" {minutes = "15"}
        page = next
        confirm = false
        warning = ""
    }
    func commit(_ updated:Language,drop:UUID? = nil){
        var j = model.book
        j.current = updated
        model.change(j,drop:drop)
    }
    var body:some View {
        VStack(spacing:14){
            HStack {
                Text(page == "Home" ? "Immersion Jar":page).font(.system(size:23,weight:.bold,design:.serif))
                Spacer()
                if page != "Home" { Button("Back"){go("Home")} }
                else if snap.status.isEmpty || model.ready && !c.isPreview {
                    Button {go("Languages")} label:{
                        HStack{Text(l.name).lineLimit(1);Image(systemName:"chevron.down")}
                    }.frame(maxWidth:185,alignment:.trailing)
                }
            }
            if !snap.status.isEmpty && (c.isPreview || !model.ready) {
                Spacer()
                Jar(entries:[]).frame(height:260)
                Text(snap.status == "Opening" ? "Opening your study log" : model.error.isEmpty ? "Could not open your study log." : model.error)
                if snap.status != "Opening" {Button("Try again"){model.load()}}
                Spacer()
                legend
            } else {
                if !model.error.isEmpty {
                    HStack { Text(model.error).foregroundStyle(coral);Button("Retry"){model.save()} }
                }
                if !warning.isEmpty {Text(warning).foregroundStyle(gold)}
                ScrollView {
                    VStack(spacing:14){
                        switch page {
                        case "Languages": languages
                        case "Settings","New language": settings
                        case "History": history
                        case "Edit session","Log session": editor
                        default: home
                        }
                    }.padding(1)
                }.scrollIndicators(.hidden)
            }
        }.padding(18).frame(width:c.size.width,height:c.size.height)
        .background(RadialGradient(colors:[sea,ink],center:.init(x:0.16,y:0.32),startRadius:5,endRadius:410))
        .foregroundStyle(.white).font(.system(size:14,weight:.medium,design:.rounded)).buttonStyle(GlassButton())
        .environment(\.locale,Locale(identifier:"en_US"))
        .onAppear {model.today = Day.number();restore()}
        .onChange(of:model.ready){_,ready in if ready {restore()}}
        .onChange(of:[name,weekly,target,minutes,skill.rawValue,String(Day.number(date))]){_,_ in keepDraft()}
    }
    var legend:some View {
        HStack {
            ForEach(Skill.allCases,id:\.self){ k in
                HStack(spacing:4){Charm(skill:k).frame(width:22,height:22);Text(k.rawValue).foregroundStyle(k.color)}
                    .frame(maxWidth:.infinity)
            }
        }.font(.system(size:12,weight:.semibold))
    }
    var home:some View {
        let sum = week.reduce(0){$0+$1.minutes}
        let low = l.least(day)
        let pace = l.mix(day-13,day).reduce(0,+)
        return Group {
            HStack(spacing:18){
                VStack(spacing:4){
                    Jar(entries:week,last:model.last).frame(width:150,height:225)
                    Text("One object per session").font(.system(size:12,weight:.medium)).foregroundStyle(pearl)
                }
                VStack(alignment:.leading,spacing:8){
                    Text("THIS WEEK").tracking(1.6).font(.system(size:11,weight:.bold)).foregroundStyle(mint)
                    HStack(alignment:.firstTextBaseline){
                        Text(l.sessions.isEmpty ? "Start a jar":duration(sum)).font(.system(size:30,weight:.bold,design:.serif))
                        Text("Goal \(l.weekly)h").foregroundStyle(pearl)
                    }
                    GeometryReader { geo in
                        Capsule().fill(sea).overlay(alignment:.leading){
                            Capsule().fill(mint.gradient).frame(width:geo.size.width*min(1,CGFloat(sum)/CGFloat(l.weekly*60)))
                        }
                    }.frame(height:7)
                    if l.sessions.isEmpty {
                        Text("Choose minutes below, then tap a skill to add your first session.").foregroundStyle(pearl).fixedSize(horizontal:false,vertical:true)
                    } else {
                        Text(pace == 0 ? "No study in 14 days" : low.isEmpty ? "Balanced over 14 days" : "Least in 14 days · "+low.map(\.rawValue).joined(separator:", ")).foregroundStyle(low.first?.color ?? mint).fixedSize(horizontal:false,vertical:true)
                        HStack{Text("Lifetime");Spacer();Text(String(format:"%.2f",Double(l.total)/60).replacingOccurrences(of:"0$",with:"",options:.regularExpression).replacingOccurrences(of:"[.]0$",with:"",options:.regularExpression)+" h").bold() }
                        HStack{Text("\(l.target)h at 14-day pace");Spacer();Text(l.forecast(day)).foregroundStyle(gold)}
                    }
                }.font(.system(size:13,weight:.medium,design:.rounded))
            }
            VStack(spacing:7){
                HStack{Text("Four weeks").bold();Spacer();Text("Monday start").foregroundStyle(pearl)}.font(.system(size:13))
                ForEach((0..<4).reversed(),id:\.self){ w in
                    let start = Day.monday(day)-w*7
                    let mix = l.mix(start,min(day,start+6))
                    let total = mix.reduce(0,+)
                    HStack {
                        Text(w == 0 ? "This week":Day.label(start,year:false)).frame(width:64,alignment:.leading)
                        GeometryReader { geo in
                            HStack(spacing:0){
                                ForEach(mix.indices,id:\.self){ i in
                                    Rectangle().fill(Skill.allCases[i].color.gradient)
                                        .frame(width:geo.size.width*CGFloat(mix[i])/CGFloat(max(1,total)))
                                }
                            }.frame(width:geo.size.width,alignment:.leading).background(sea).clipShape(Capsule())
                        }.frame(height:10)
                        Text(total == 0 ? "—":duration(total)).frame(width:48,alignment:.trailing)
                    }.font(.system(size:12,weight:.medium,design:.rounded)).foregroundStyle(pearl)
                }
            }.padding(11).background(.white.opacity(0.045),in:RoundedRectangle(cornerRadius:15))
            HStack {
                Text("Minutes").foregroundStyle(pearl)
                ForEach([5,10,15,30,45,60],id:\.self){ m in
                    Button("\(m)"){minutes = String(m)}.buttonStyle(GlassButton(selected:minutes == String(m)))
                }
                Spacer()
                Button("Custom"){edit(nil)}
            }
            HStack(spacing:6){
                ForEach(Skill.allCases,id:\.self){ k in
                    Button {log(k,day,nil)} label:{
                        HStack(spacing:4){
                            Charm(skill:k).frame(width:23,height:23)
                            Text(k.rawValue)
                        }.frame(maxWidth:.infinity,minHeight:42)
                    }.buttonStyle(GlassButton(shade:k.color))
                }
            }
            HStack {
                Button("History"){go("History")}
                Spacer()
                Button("Goals & language"){configure(false)}
            }
        }
    }
    func configure(_ new:Bool){
        name = new ? "" : l.name
        weekly = new ? "5":String(l.weekly)
        target = new ? "100":String(l.target)
        go(new ? "New language":"Settings")
    }
    @ViewBuilder var languages:some View {
        Jar(entries:week).frame(height:200)
        ForEach(Array(snap.book.languages.enumerated()),id:\.element.id){ i,lang in
            Button {
                var j = model.book
                guard j.languages.indices.contains(i) else {return}
                j.index = i
                model.change(j)
                go("Home")
            } label:{
                HStack {Text(lang.name);Spacer();Text(duration(lang.total))}
            }.buttonStyle(GlassButton(selected:lang.id == l.id))
        }
        Button("Add language"){configure(true)}
    }
    func field(_ label:String,_ value:Binding<String>)->some View {
        HStack{
            Text(label).foregroundStyle(pearl)
            Spacer()
            TextField(label,text:value).textFieldStyle(.plain).padding(10).frame(width:210)
                .background(sea,in:RoundedRectangle(cornerRadius:9))
        }
    }
    @ViewBuilder var settings:some View {
        Jar(entries:page == "Settings" ? week:[]).frame(height:142)
        field("Language",$name)
        field("Weekly hours · 1–168",$weekly)
        field("Lifetime goal · 1–1,000,000 h",$target)
        Button("Save"){
            let n = name.trimmingCharacters(in:.whitespacesAndNewlines)
            let new = page == "New language"
            guard !n.isEmpty,n.utf8.count <= 256,!model.book.languages.contains(where:{(new || $0.id != l.id) && $0.name.lowercased() == n.lowercased()}) else {warning = "Use a unique language name up to 256 bytes.";return}
            guard let w = amount(weekly,max:168),let t = amount(target,max:1000000) else {warning = "Use whole hours in the ranges shown.";return}
            var j = model.book
            if new {j.languages.append(Language(name:n));j.index = j.languages.count-1}
            j.current.name = n
            j.current.weekly = w
            j.current.target = t
            model.change(j)
            go("Home")
        }.buttonStyle(GlassButton(selected:true))
        if page == "Settings" {
            Button(confirm ? "Confirm deletion of \(l.name) and all its sessions":"Delete language"){
                if !confirm {confirm = true;return}
                var j = model.book
                j.languages.remove(at:j.index)
                j.index = 0
                model.change(j.languages.isEmpty ? Journal():j)
                go("Home")
            }.buttonStyle(GlassButton(shade:coral))
        }
    }
    func edit(_ s:Session?){
        editing = s?.id
        skill = s?.skill ?? .listening
        date = s.map{Day.date($0.day)} ?? Date()
        minutes = s.map{String($0.minutes)} ?? "15"
        go(s == nil ? "Log session":"Edit session")
    }
    func log(_ k:Skill,_ d:Int,_ id:UUID?){
        let today = Day.number()
        model.today = today
        let s = Session(id:id ?? UUID(),day:d,skill:k,minutes:amount(minutes,max:1440) ?? 0)
        var updated = l
        guard updated.valid(s,today:today) else {warning = "Use whole minutes, up to 1,440 per day.";return}
        if let id {updated.sessions.removeAll{$0.id == id}}
        updated.sessions.append(s)
        commit(updated,drop:s.id)
        if page != "Home" {minutes = "15"}
        go("Home")
    }
    @ViewBuilder var history:some View {
        Button("Log session"){edit(nil)}
        if l.sessions.isEmpty {
            Jar(entries:[]).frame(height:210)
            Text("No sessions for \(l.name) yet.")
        }
        LazyVStack {
            ForEach(l.sessions.reversed().sorted{$0.day > $1.day}){ s in
                Button { edit(s) } label:{
                    HStack {
                        Charm(skill:s.skill).frame(width:24,height:24)
                        Text(s.skill.rawValue)
                        Spacer()
                        Text(Day.label(s.day))
                        Text("\(s.minutes)m").frame(width:65)
                        Text("Edit")
                    }
                }.buttonStyle(GlassButton(shade:s.skill.color))
            }
        }
    }
    @ViewBuilder var editor:some View {
        HStack {
            ForEach(Skill.allCases,id:\.self){ k in
                Button {skill = k} label:{Text(k.rawValue).frame(maxWidth:.infinity)}
                    .buttonStyle(GlassButton(shade:k.color,selected:k == skill))
            }
        }
        field("Minutes",$minutes)
        DatePicker("Session date",selection:$date,in:Day.date(-25567)...Day.date(day).addingTimeInterval(40000),displayedComponents:.date)
            .datePickerStyle(.graphical).labelsHidden().tint(mint).scaleEffect(1.45).frame(width:230,height:240).padding(8).background(sea,in:RoundedRectangle(cornerRadius:14))
        HStack {
            if let id = editing {
                Button(confirm ? "Confirm deletion":"Delete session"){
                    if !confirm {confirm = true;return}
                    var updated = l
                    updated.sessions.removeAll{$0.id == id}
                    commit(updated)
                    go("History")
                }.buttonStyle(GlassButton(shade:coral))
            }
            Spacer()
            Button("Save session"){log(skill,Day.number(date),editing)}.buttonStyle(GlassButton(selected:true))
        }
    }
}
