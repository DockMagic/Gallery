import SwiftUI
import DockMagicKit

struct StampButton:ButtonStyle {
    var primary=false
    func makeBody(configuration:Configuration)->some View{
        configuration.label.font(.system(size:13,weight:.semibold,design:.serif))
            .padding(.horizontal,9).frame(minHeight:28)
            .foregroundStyle(primary ? ivory:wine)
            .background(primary ? wine:ivory.opacity(0.48),in:RoundedRectangle(cornerRadius:5))
            .overlay(RoundedRectangle(cornerRadius:5).stroke(wine.opacity(0.45)))
            .opacity(configuration.isPressed ? 0.55:1)
    }
}
struct Pages:View {
    let c:PopupContext
    @ObservedObject var m=Ledger.shared
    @State var search=""; @State var note=""
    @State var selected:Int?
    @State var pressing:Int?
    @State var phase=3
    @State var picking=false; @State var discard=false
    @State var month=Date()
    @Environment(\.accessibilityReduceMotion) var reduce
    var book:Book {
        guard c.isPreview else{return m.book}
        if c.previewState == .empty{return Book()}
        var b=Book.example
        if c.previewExample=="New decision" || c.previewExample=="Calendar"{b.draft=Entry(due:20270210)}
        return b
    }
    var body:some View{
        let b=book
        let status=c.isPreview ? face(c.previewState):m.state
        let pending=b.pending(c.isPreview ? 20260513:m.today)
        VStack(spacing:12){
            HStack{
                Seal(s:44).padding(.trailing,5)
                VStack(alignment:.leading,spacing:2){
                    Text("Decision Register").font(.system(size:26,weight:.bold,design:.serif))
                    if status.isEmpty || status=="Unsaved"{Text("\(pending.count) due for review  ·  \(b.rows.count) sealed").foregroundStyle(wine)}
                }
                Spacer()
                if status.isEmpty && b.draft==nil && !b.rows.isEmpty {
                    Button("New decision"){start(Entry())}.buttonStyle(StampButton(primary:true))
                }
            }
            rule
            if status=="Unavailable" || status=="Opening" || status=="Reading" {
                front(status=="Unavailable" ? "Register unavailable":"Opening the register",status=="Unavailable" ? "Your saved register has been left untouched.":"Reading your saved decisions.") {
                    if status=="Unavailable"{Button("Try again"){Task{await m.load()}}}
                }
            }else{
                if status=="Unsaved"{
                    HStack{Text("Unsaved changes · Check storage space").bold();Button("Retry"){m.update(b)}}
                }
                if let d=b.draft {
                    if picking || c.previewExample=="Calendar"{calendar(d)}else{form(d)}
                }else if b.rows.isEmpty{
                    front("A fresh page","Record what you chose and why, then seal it for the team."){
                        Button("Record the first decision"){start(Entry())}.buttonStyle(StampButton(primary:true))
                    }
                }else{spread(b,pending)}
                rule
                HStack{
                    Button(b.muted==true ? "Reminders off":"Reminders on"){var x=b;x.muted = b.muted != true;m.update(x)}
                    if !m.warning.isEmpty {
                        Button("Retry reminders"){m.refresh()}.help(m.warning)
                    }else{Text(b.muted==true ? "":"9 AM local").font(.system(size:12))}
                    Spacer()
                    if !b.rows.isEmpty{Button("Save Markdown"){Task{
                        do{_ = try await DM.saveFile(name:"Decision Register.md",data:Data(b.markdown.utf8));note="Export finished"}
                        catch{note="Export cancelled or unavailable"}
                    }}}
                }
                if !note.isEmpty || m.saving {Text(m.saving ? "Saving…":note).foregroundStyle(wine)}
            }
        }.padding(.leading,39).padding(.trailing,24).padding(.vertical,23)
        .frame(maxWidth:.infinity,maxHeight:.infinity)
        .font(.system(size:14,design:.serif)).foregroundStyle(ink)
        .buttonStyle(StampButton()).tint(wine).environment(\.colorScheme,.light)
        .background(BindingPaper(spine:19))
        .task(id:pressing){
            guard pressing != nil else{return}
            do {
                try await Task.sleep(for:.milliseconds(55))
                withAnimation(.easeIn(duration:0.26)){phase=1}
                try await Task.sleep(for:.milliseconds(260))
                withAnimation(.easeOut(duration:0.095)){phase=2}
                try await Task.sleep(for:.milliseconds(100))
                withAnimation(.easeOut(duration:0.21)){phase=3}
                try await Task.sleep(for:.milliseconds(220))
                pressing=nil
            }catch{}
        }
        .task{if !c.isPreview {if m.state.isEmpty {m.refresh()}else{await m.load()}}}
    }
    var rule:some View{Rectangle().fill(gold).frame(height:1)}
    func front<V:View>(_ title:String,_ caption:String,@ViewBuilder action:()->V)->some View{
        VStack(spacing:19){
            Seal(s:109).padding(.bottom,19)
            Text(title).font(.system(size:25,weight:.bold,design:.serif))
            Text(caption)
            action()
        }.frame(maxWidth:.infinity,maxHeight:.infinity).overlay(Rectangle().stroke(gold).padding(4).allowsHitTesting(false))
    }
    func start(_ d:Entry){
        var b=book;b.draft=d;note="";discard=false;m.update(b)
    }
    func field(_ name:String,_ key:WritableKeyPath<Entry,String>)->some View{
        VStack(alignment:.leading,spacing:3){
            Text(name).bold().foregroundStyle(wine)
            TextField("",text:Binding(get:{book.draft?[keyPath:key] ?? ""},set:{v in
                var b=book;b.draft?[keyPath:key]=v;m.update(b);note=""
            }),axis:.vertical).textFieldStyle(.plain).lineLimit(1...4)
            .padding(7).background(ivory.opacity(0.85)).overlay(rule,alignment:.bottom)
        }
    }
    func form(_ d:Entry)->some View{
        VStack(spacing:10){
            ScrollView{
                VStack(alignment:.leading,spacing:10){
                    Text(d.previous.map{"Replacing #\($0+1)"} ?? "New decision").font(.title3.bold())
                    field("Title",\.title)
                    field("What we chose",\.choice)
                    field("Options rejected and why",\.rejected)
                    field("Decided by",\.who)
                    HStack{Text("Revisit").bold();Button(stamp(d.due)){month=date(d.due) ?? Date();picking=true}}
                }.padding(2)
            }
            HStack{
                Button(discard ? "Confirm discard":"Discard"){if discard{var x=book;x.draft=nil;m.update(x);note=""}else{discard=true}}
                if discard{Button("Keep draft"){discard=false}}
                Spacer()
                Button("Seal decision"){
                    var x=book
                    guard x.seal() else{note="Complete all four fields before sealing.";return}
                    selected=x.rows.count-1;search="";note=""
                    if !reduce {pressing=selected;phase=0}
                    m.update(x)
                }.buttonStyle(StampButton(primary:true))
            }
        }
    }
    func calendar(_ d:Entry)->some View{
        let first=cal.dateInterval(of:.month,for:month)?.start ?? month
        let offset=cal.component(.weekday,from:first)-1
        let count=cal.range(of:.day,in:.month,for:first)?.count ?? 0
        return VStack{
            HStack{
                Button("Previous"){move(-1)}
                Spacer()
                Text(stamp(day(month),format:"MMMM yyyy")).font(.title2.bold())
                Spacer()
                Button("Next"){move(1)}
            }
            LazyVGrid(columns:Array(repeating:GridItem(.flexible()),count:7),spacing:6){
                ForEach(["Sun","Mon","Tue","Wed","Thu","Fri","Sat"],id:\.self){Text($0).bold()}
                ForEach(0..<(count+offset),id:\.self){i in
                    if i<offset{Color.clear}else if let t=cal.date(byAdding:.day,value:i-offset,to:first){
                        Button{var x=book;x.draft?.due=day(t);m.update(x);picking=false}label:{Text("\(i-offset+1)").frame(width:28)}
                            .buttonStyle(StampButton(primary:day(t)==d.due))
                    }
                }
            }
            Spacer()
            HStack{Button("Cancel"){picking=false};Spacer();Button("This month"){month=Date()}}
        }.padding(6)
    }
    func move(_ n:Int){if let t=cal.date(byAdding:.month,value:n,to:month),date(day(t)) != nil{month=t}}
    func jump(_ i:Int){search="";selected=i;note=""}
    func spread(_ b:Book,_ pending:[Int])->some View{
        let links=b.links
        let due=Set(pending)
        let list=b.rows.indices.reversed().filter{b.rows[$0].matches(search)}
        let active=selected ?? (c.previewExample=="History" ? 0:-1)
        let current=list.contains(active) ? active:b.oldest(in:list.filter(due.contains)) ?? list.first
        return HStack(alignment:.top,spacing:13){
            VStack{
                TextField("Word or person",text:$search).textFieldStyle(.plain).padding(8).background(ivory).overlay(rule,alignment:.bottom)
                ScrollView{
                    LazyVStack(spacing:4){
                        ForEach(list,id:\.self){i in
                            let e=b.rows[i]
                            Button{selected=i;note=""}label:{
                                VStack(alignment:.leading,spacing:4){
                                    Text("#\(i+1)  "+(links[i] != nil ? "Replaced":due.contains(i) ? "Due":e.outcome==nil ? "Upcoming":"Reviewed")).font(.system(size:12,weight:.semibold)).foregroundStyle(wine)
                                    Text(e.title).strikethrough(links[i] != nil).lineLimit(3).multilineTextAlignment(.leading)
                                }.padding(8).frame(maxWidth:.infinity,alignment:.leading).background(current==i ? gold.opacity(0.35):.clear).contentShape(Rectangle())
                            }.buttonStyle(.plain)
                        }
                    }
                }
            }.frame(width:159)
            Rectangle().fill(gold).frame(width:1)
            if let i=current {
                let e=b.rows[i]
                VStack(alignment:.leading,spacing:8){
                    HStack(spacing:10){
                        Impression(number:i+1,phase:c.previewExample=="Drop" ? 0:c.previewExample=="Contact" ? 2:pressing==i && !reduce ? phase:3,retired:links[i] != nil)
                            .grayscale(links[i]==nil ? 0:1).zIndex(1)
                        VStack(alignment:.leading,spacing:5){
                            Text(e.sealed.map{"Sealed "+stamp($0)} ?? "Seal date unknown").bold().foregroundStyle(wine)
                                .opacity((pressing==i && phase<2 && !reduce) || c.previewExample=="Drop" ? 0:1)
                            HStack{
                            Button("Copy entry"){Task{
                                do{try await DM.copy(b.text(i,links[i]));note="Copied #\(i+1)"}catch{note="Copy failed"}
                            }}
                            if links[i]==nil {Button("Replace"){var d=e;d.previous=i;d.outcome=nil;d.sealed=nil;d.due=Entry().due;start(d)}}
                            }
                        }
                    }.zIndex(1)
                    ScrollView{
                      VStack(alignment:.leading,spacing:9){
                        Text(e.title).font(.system(size:21,weight:.bold,design:.serif)).strikethrough(links[i] != nil)
                        if let n=links[i]{Button("Replaced by #\(n+1)"){jump(n)}}
                        if let p=e.previous{Button("Replaces #\(p+1)"){jump(p)}}
                        section("Chosen",e.choice)
                        section("Rejected and why",e.rejected)
                        section("Decided by",e.who)
                        rule
                        Text("Revisit · "+stamp(e.due)).bold()
                        if e.outcome != nil {Text(e.result)}
                        else if links[i]==nil {
                            HStack{Text("Worked well?").bold();Button("Yes"){review(i,true)};Button("No"){review(i,false)}}
                        }

                    }.frame(maxWidth:.infinity,alignment:.leading).padding(2)
                    }.id(i)
                }
            }else{front("No matches","Try another word."){Button("Clear search"){search=""}}}
        }
    }
    func section(_ name:String,_ value:String)->some View{
        VStack(alignment:.leading,spacing:3){Text(name).foregroundStyle(wine).bold();Text(value).fixedSize(horizontal:false,vertical:true)}
    }
    func review(_ i:Int,_ v:Bool){var x=book;if x.review(i,v){m.update(x);note="Outcome recorded"}}
}

extension Book {
    static var example:Book {
        Book(rows:[
            Entry(title:"Release window",choice:"Friday mornings",rejected:"Monday overlaps planning.",who:"Operations",due:20260410,sealed:20260301),
            Entry(title:"Design reviews",choice:"Meet every other week.",rejected:"Weekly left too little time to prototype.",who:"Design",due:20260504,sealed:20260404),
            Entry(title:"Release window",choice:"Ship on Tuesday mornings after the support handover.",rejected:"Friday releases left too little time to resolve issues before the weekend.",who:"Operations",due:20260512,previous:0,sealed:20260412),
            Entry(title:"Research archive",choice:"One shared index.",rejected:"Separate folders hid earlier work.",who:"Research",due:20270110,sealed:20260501)])
    }
}

struct Impression:View {
    let number:Int
    let phase:Int
    let retired:Bool
    var body:some View {
        ZStack{
            Wax().fill((retired ? Color.gray:wine).opacity(phase<2 ? 0:0.74))
                .scaleEffect(phase<2 ? 0.8:phase==2 ? 1.29:1.09)
            Seal(s:48,number:number,retired:retired)
                .scaleEffect(x:phase==0 ? 1.78:phase==2 ? 1.26:1,
                             y:phase==0 ? 1.78:phase==2 ? 0.72:1,anchor:.bottom)
                .rotationEffect(.degrees(phase==0 ? -26:0))
                .offset(x:phase==0 ? 117:0,y:phase==0 ? -38:0)
        }.frame(width:48,height:48).padding(.bottom,10).padding(.horizontal,4)
    }
}
