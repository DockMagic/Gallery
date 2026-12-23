import SwiftUI
import DockMagicKit

struct Key:ButtonStyle {
    var dark = false
    func makeBody(configuration c:Configuration)->some View {
        c.label.font(.system(size:13,weight:.semibold,design:.monospaced))
            .foregroundStyle(dark ? paper:ink).padding(.horizontal,9).frame(minHeight:28)
            .background(RoundedRectangle(cornerRadius:5).fill(dark ? enamel:paper)
                .overlay(RoundedRectangle(cornerRadius:5).strokeBorder(ink.opacity(0.28)))
                .shadow(color:ink.opacity(0.48),radius:0,y:c.isPressed ? 0:2))
            .offset(y:c.isPressed ? 2:0)
    }
}
struct Plot:View {
    let b:Book
    let d:Int
    @Environment(\.accessibilityReduceMotion) var reduced
    @State var shown = 1.0
    var body:some View {
        GeometryReader {g in
            let last = max(d,b.due,b.start+1)
            let peak = max(b.goal,b.initial ?? 0,b.logs.values.max() ?? 0)
            let base = b.initial ?? 0
            let units = max(1,b.units(b.start,b.due))
            let point = { (day:Int,n:Int) in
                CGPoint(x:4+(g.size.width-8)*Double(day-b.start)/Double(last-b.start),
                        y:4+(g.size.height-8)*(1-Double(n)/Double(peak)))
            }
            ZStack {
                Canvas {ctx,size in
                    for i in 0...4 {
                        ctx.fill(Path(CGRect(x:0,y:4+(size.height-8)*Double(i)/4,width:size.width,height:1)),with:.color(ink.opacity(0.15)))
                    }
                    var path = Path()
                    path.move(to:point(b.start,base))
                    let step = max(1,(b.due-b.start)/400)
                    for day in stride(from:b.start,through:b.due,by:step){
                        path.addLine(to:point(day,base+(b.goal-base)*b.units(b.start,day)/units))
                    }
                    path.addLine(to:point(b.due,b.goal))
                    ctx.stroke(path,with:.color(red),style:StrokeStyle(lineWidth:2,dash:[6,4]))
                }
                Path {p in
                    p.move(to:point(b.start,base))
                    for day in b.logs.keys.sorted() where day<=d {p.addLine(to:point(day,b.logs[day] ?? 0))}
                    p.addLine(to:point(max(b.start,d),b.total(d)))
                }.trim(from:0,to:shown).stroke(enamel,style:StrokeStyle(lineWidth:3,lineCap:.round,lineJoin:.round))
                Circle().fill(enamel).frame(width:8,height:8).position(point(max(d,b.start),b.total(d))).opacity(shown)
            }.task(id:b.logs){
                guard !reduced else{return}
                shown=0
                try? await Task.sleep(for:.milliseconds(40))
                if !Task.isCancelled {withAnimation(.easeOut(duration:0.65)){shown=1}}
            }
        }
    }
}
struct CalendarSheet:View {
    @Binding var picked:Int
    @State var month:Int
    let close:()->Void
    var body:some View {
        let first = month-civil.component(.day,from:date(month))+1
        let length = civil.range(of:.day,in:.month,for:date(first))?.count ?? 30
        VStack(spacing:7){
            HStack {
                Button("Prev"){month=first-1}.disabled(first<=0)
                Spacer()
                Text(stamp(first,"MMMM yyyy")).font(type(19))
                Spacer()
                Button("Next"){month=first+length}.disabled(first+length>100000)
            }
            LazyVGrid(columns:Array(repeating:GridItem(.flexible()),count:7),spacing:6){
                ForEach(["Mo","Tu","We","Th","Fr","Sa","Su"],id:\.self){Text($0).bold()}
                ForEach(0..<(weekday(first)+length),id:\.self){i in
                    let day = first+i-weekday(first)
                    if day<first {Color.clear.frame(height:28)}
                    else {Button(String(day-first+1)){picked=day;close()}.buttonStyle(Key(dark:day==picked)).disabled(day>100000)}
                }
            }
            Button("Back",action:close)
        }
    }
}
struct Desk:View {
    let c:PopupContext
    @ObservedObject var shelf = Shelf.shared
    @State var tab = "Pace"
    @State var calendar = false
    @State var confirm = ""
    @State var note = ""
    var d:Int {shelf.day}
    var file:FileState {
        if c.isPreview {return FileState(book:c.previewState == .empty ? nil:Book.example(d))}
        return shelf.state
    }
    var book:Book? {file.book}
    var selected:Int {file.selected ?? book?.due ?? d+30}
    var page:String {book==nil ? "Plan":(c.previewExample ?? tab)}
    var face:String {phase(c.previewState,c.isPreview,shelf.face)}
    func field(_ key:String,_ fallback:String="")->Binding<String>{
        Binding(get:{file.fields?[key] ?? fallback},set:{s in
            var fields = file.fields ?? [:]
            fields[key]=s
            shelf.state.fields=fields
            note=""
        })
    }
    func input(_ label:String,_ value:Binding<String>)->some View {
        TextField("",text:value,prompt:Text(label).foregroundColor(ink.opacity(0.65))).textFieldStyle(.plain)
            .font(.system(size:15,design:.monospaced)).padding(8).background(.white.opacity(0.54))
            .overlay(alignment:.bottom){Rectangle().fill(ink.opacity(0.5)).frame(height:1)}
            .accessibilityLabel(label)
    }
    var body:some View {
        let b = face.isEmpty || face=="Unsaved" || face=="Storage full" ? book:nil
        let n = b?.total(d) ?? 0
        VStack(spacing:0){
            HStack(spacing:14){
                BoxArt(fraction:Double(n)/Double(b?.goal ?? 1),count:n,event:shelf.logEvent).frame(width:122,height:100)
                VStack(alignment:.leading,spacing:5){
                    Text("Draft Pace").font(type(30).bold())
                    if let b {
                        Text("\(fmt(n)) / \(fmt(b.goal)) words").font(type(17))
                        Text("Due "+stamp(b.due)).foregroundStyle(brass)
                    } else {Text("MANUSCRIPT  •  WORKING COPY").foregroundStyle(brass)}
                }.foregroundStyle(paper)
                Spacer()
            }.padding(.horizontal,19).padding(.vertical,7).background(LinearGradient(colors:[enamel,ink],startPoint:.topLeading,endPoint:.bottomTrailing))
            VStack(spacing:14){
                if face=="Loading" || face=="Read error" {
                    Spacer()
                    Text(face=="Loading" ? "Opening the manuscript box":"Couldn’t open the manuscript box").font(type(21))
                    if face != "Loading" {Text("Your saved copy is untouched.");Button("Try again"){shelf.load()}}
                    Spacer()
                } else if calendar || page=="Calendar" {
                    CalendarSheet(picked:Binding(get:{selected},set:{shelf.state.selected=$0}),month:selected){calendar=false}
                } else {
                    if let b {
                        HStack(spacing:10){
                            ForEach(["Pace","Journal","Chapters","Plan"],id:\.self){t in
                                Button(t){tab=t;note="";confirm=""}.buttonStyle(Key(dark:t==page))
                            }
                        }
                        if page=="Pace" {pace(b)}
                        if page=="Journal" {journal(b)}
                        if page=="Chapters" {chapters(b)}
                    }
                    if page=="Plan" {plan}
                    if !note.isEmpty {Text(note).foregroundStyle(red)}
                    if !face.isEmpty {HStack{Text(face+" • Changes only in memory").foregroundStyle(red);Button("Retry"){shelf.save()}}}
                }
                Spacer(minLength:0)
            }.padding(18).frame(maxWidth:.infinity,maxHeight:.infinity)
            .background(Canvas{ctx,size in
                for y in stride(from:22.0,to:size.height,by:24){
                    ctx.fill(Path(CGRect(x:0,y:y,width:size.width,height:1)),with:.color(enamel.opacity(0.09)))
                }
            })
        }.background(paper).foregroundStyle(ink).font(.system(size:13,design:.monospaced))
        .buttonStyle(Key()).environment(\.colorScheme,.light).tint(enamel)
        .onAppear {shelf.day=today();if file.editing != nil || file.fields?["chapter"] != nil {tab="Chapters"}}
    }
    func pace(_ b:Book)->some View {
        let delta = b.delta(d)
        let status = b.status(d)
        let label = ["Done":"Target reached","Late":"Deadline passed","Reset":"No writing days left","Met":"Quota met","Rest":"Rest day","Wait":"Before start"]
        let key = "total\(d)"
        let value = field(key,b.logs[d].map{String($0)} ?? "")
        return VStack(spacing:11){
            HStack {
                Text(label[status ?? ""] ?? short(b.needed(d))+" words left today").font(type(20).bold())
                Spacer()
                Text(b.logs[d]==nil ? "No entry today":(delta>0 ? "+":"")+fmt(delta)+" today").foregroundStyle(delta<0 ? red:ink)
            }
            HStack {
                input("Manuscript total",value)
                Button(b.logs[d]==nil ? "Log total":"Update total"){
                    guard let n = words(value.wrappedValue) else {note="Enter a whole total from 0 to \(fmt(limit)).";return}
                    shelf.log(n,on:d)
                    note=""
                }.buttonStyle(Key(dark:true))
            }
            HStack {
                Text("Actual").foregroundStyle(enamel).bold()
                Text("– – Plan").foregroundStyle(red)
                Spacer()
                Text("Scale to "+fmt(max(b.goal,b.initial ?? 0,b.logs.values.max() ?? 0)))
            }
            Plot(b:b,d:d).frame(height:112)
            HStack{Text(stamp(b.start,"MMM d"));Spacer();Text(stamp(max(d,b.due),"MMM d"))}
            HStack {
                Text("Projected finish").bold()
                Spacer()
                Text(status=="Done" ? "Complete":b.projected(d).map{stamp($0)} ?? "No estimate yet")
            }
            Text("Based on net words per calendar day over the last two weeks or since starting.").foregroundStyle(ink.opacity(0.78)).fixedSize(horizontal:false,vertical:true)
        }
    }
    func remove(_ id:String,_ action:@escaping ()->Void)->some View {
        Button(confirm==id ? "Confirm":"Delete"){
            if confirm==id {action();confirm=""} else {confirm=id}
        }
    }
    func journal(_ b:Book)->some View {
        VStack(spacing:10){
            Text("Edit a total to recalculate the following day.")
            if b.logs.isEmpty {Text("Log your first total under Pace.").font(type(18)).padding(.top,60)}
            ScrollView {
                LazyVStack(spacing:11){
                    ForEach(b.logs.keys.sorted(by:>),id:\.self){day in
                        let key="total\(day)"
                        let value=field(key,String(b.logs[day] ?? 0))
                        let change=b.delta(day)
                        HStack {
                            VStack(alignment:.leading){
                                Text(journalDate(day,relativeTo:d)).font(.system(size:12,weight:.medium)).fixedSize(horizontal:false,vertical:true)
                                Text((change>0 ? "+":"")+fmt(change)).foregroundStyle(change<0 ? red:enamel)
                            }.frame(width:110,alignment:.leading)
                            input("Total",value)
                            Button("Save"){
                                guard let n=words(value.wrappedValue) else {note="Use 0 to \(fmt(limit)) whole words.";return}
                                shelf.log(n,on:day)
                                note="Total saved"
                            }
                            remove(key){shelf.state.book?.logs[day]=nil;shelf.state.fields?[key]=nil;note=""}
                        }
                    }
                }.padding(.bottom,4)
            }
        }
    }
    func clearChapter(_ s:inout FileState){
        s.fields?["chapter"]=nil
        s.fields?["target"]=nil
        s.editing=nil
    }
    func chapters(_ b:Book)->some View {
        let name=field("chapter"),target=field("target")
        return VStack(spacing:12){
            HStack{
                input("Chapter title",name)
                input("Words",target).frame(width:118)
                Button(file.editing==nil ? "Add":"Save"){
                    let title=name.wrappedValue.trimmingCharacters(in:.whitespacesAndNewlines)
                    guard !title.isEmpty,let n=words(target.wrappedValue),n>0 else {note="Add a title and 1 to \(fmt(limit)) words.";return}
                    var s=file, rows=b.chapters ?? []
                    let row=Chapter(id:s.editing ?? UUID(),name:title,target:n)
                    if let i=rows.firstIndex(where:{$0.id==row.id}) {rows[i]=row} else {rows.append(row)}
                    s.book?.chapters=rows
                    clearChapter(&s)
                    shelf.state=s
                    note=""
                }.buttonStyle(Key(dark:true))
                if file.editing != nil {Button("Cancel"){clearChapter(&shelf.state)}}
            }
            let rows=b.chapters ?? []
            Text(rows.isEmpty ? "Give each chapter a word target.":"Chapter targets • "+fmt(rows.reduce(0){$0+$1.target})+" words")
            ScrollView {
                LazyVStack(spacing:10){
                    ForEach(rows){row in
                        HStack{
                            Text(row.name).font(type(16)).fixedSize(horizontal:false,vertical:true)
                            Spacer()
                            Text(fmt(row.target))
                            Button("Edit"){
                                name.wrappedValue=row.name
                                target.wrappedValue=String(row.target)
                                shelf.state.editing=row.id
                            }
                            remove(row.id.uuidString){
                                if file.editing==row.id {clearChapter(&shelf.state)}
                                shelf.state.book?.chapters?.removeAll{$0.id==row.id}
                            }
                        }
                    }
                }.padding(.bottom,4)
            }
        }
    }
    var plan:some View {
        let goal=field("goal",book.map{String($0.goal)} ?? "")
        let base=field("base",String(book?.initial ?? 0))
        let weights=(0..<7).map{i in Int(file.fields?["w\(i)"] ?? "") .flatMap{(0...2).contains($0) ? $0:nil} ?? book?.weights[i] ?? (i<5 ? 2:0)}
        return VStack(spacing:13){
            if book==nil {Text("Plan your manuscript").font(type(23).bold())}
            HStack{Text("Word target").frame(width:158,alignment:.leading);input("Total words",goal)}
            HStack{Text("Starting words").frame(width:158,alignment:.leading);input("Before day one",base)}
            HStack{Text("Deadline");Spacer();Button(stamp(selected)+"  ▾"){calendar=true}}
            HStack(spacing:6){
                ForEach(0..<7,id:\.self){i in
                    VStack{
                        Text(["Mon","Tue","Wed","Thu","Fri","Sat","Sun"][i])
                        Button(["Off","Half","Full"][weights[i]]){
                            field("w\(i)").wrappedValue=String((weights[i]+1)%3)
                        }.buttonStyle(Key(dark:weights[i]==2))
                    }.frame(maxWidth:.infinity)
                }
            }
            Text("Click to cycle. Half days get half a quota.")
            HStack {
                Button(book==nil ? "Start plan":"Save plan"){
                    guard let n=words(goal.wrappedValue),n>0,let a=words(base.wrappedValue) else {note="Use whole words up to \(fmt(limit)) and a positive goal.";return}
                    guard selected>=d else {note="Pick today or a later deadline.";return}
                    var b=book ?? Book(start:d,due:selected,goal:n,weights:weights)
                    b.due=selected;b.goal=n;b.weights=weights;b.initial=a
                    guard b.valid,b.units(d,selected)>0 else {note="Choose a writing day before or on the deadline.";return}
                    var s=file
                    s.book=b
                    for k in ["goal","base"]+(0..<7).map({"w\($0)"}) {s.fields?[k]=nil}
                    s.selected=nil
                    shelf.state=s
                    note="";tab="Pace";confirm=""
                }.buttonStyle(Key(dark:true))
                if book != nil {
                    Button(confirm=="all" ? "Confirm delete all":"Delete plan"){
                        if confirm=="all" {shelf.state=FileState();confirm="";note=""}
                        else {confirm="all";note="This deletes all totals and chapters."}
                    }
                }
            }
        }
    }
}
