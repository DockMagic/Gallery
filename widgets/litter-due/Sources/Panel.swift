import DockMagicKit
import SwiftUI

struct Tack:ButtonStyle {
    var active=false
    func makeBody(configuration:Configuration)->some View{
        configuration.label.font(.system(size:13,weight:.bold,design:.rounded))
            .padding(.horizontal,9).frame(minHeight:29)
            .foregroundStyle(active ? slate:cream)
            .background(RoundedRectangle(cornerRadius:6).fill(active ? gold:cream.opacity(0.11))
                .overlay(RoundedRectangle(cornerRadius:6).strokeBorder(cream.opacity(0.23))))
            .opacity(configuration.isPressed ? 0.6:1)
    }
}
struct Month:View {
    let date:Date
    let pick:(Date)->Void
    @State var offset=0
    var body:some View{
        let start=farmCal.dateInterval(of:.month,for:date)?.start ?? date
        let first=farmCal.date(byAdding:.month,value:offset,to:start) ?? start
        let gap=farmCal.component(.weekday,from:first)-1
        let count=farmCal.range(of:.day,in:.month,for:first)?.count ?? 30
        VStack{
            HStack{
                Button("«"){offset-=12}
                Button("‹"){offset-=1}
                Spacer()
                Text(label(first,"MMMM yyyy")).bold()
                Spacer()
                Button("›"){offset+=1}
                Button("»"){offset+=12}
            }
            LazyVGrid(columns:Array(repeating:GridItem(.flexible()),count:7)){
                ForEach(["Su","Mo","Tu","We","Th","Fr","Sa"],id:\.self){Text($0).foregroundStyle(gold)}
                ForEach(0..<(gap+count),id:\.self){i in
                    if i<gap {Color.clear.frame(height:29)}
                    else {
                        let d=shift(first,i-gap)
                        Button(String(i-gap+1)){pick(d)}.buttonStyle(Tack(active:days(date,d)==0))
                    }
                }
            }
            Button("Today"){pick(Date())}
        }.padding(12).background(.black.opacity(0.25),in:RoundedRectangle(cornerRadius:10))
    }
}
struct Panel:View {
    let c:PopupContext
    @ObservedObject var book=Book.shared
    @State var history=false
    @State var deleting=false
    @State var picker=""
    var now:Date {book.today}
    var ledger:Ledger {
        c.isPreview ? (c.previewState == .empty ? Ledger():sampleBook(c.previewExample)):book.ledger
    }
    func update(_ e:Entry?){
        guard !c.isPreview else{return}
        book.ledger.draft=e
        book.save()
        picker=""
        deleting=false
    }
    func bind(_ e:Entry,_ key:WritableKeyPath<Entry,String>)->Binding<String>{
        Binding(get:{book.ledger.draft?[keyPath:key] ?? e[keyPath:key]},set:{s in
            book.ledger.draft?[keyPath:key]=s
            book.save()
        })
    }
    func field(_ title:String,_ value:Binding<String>)->some View{
        TextField("",text:value,prompt:Text(title).foregroundColor(cream.opacity(0.72)),axis:.vertical)
            .lineLimit(1...4).textFieldStyle(.plain).padding(9).background(.black.opacity(0.24),in:RoundedRectangle(cornerRadius:6))
            .overlay(RoundedRectangle(cornerRadius:6).strokeBorder(cream.opacity(0.3)))
    }
    var body:some View{
        let l=ledger
        let status=c.isPreview ? (c.previewState == .failed ? "Read error":c.previewState == .loading ? "Opening":""):book.status
        let e=status.isEmpty ? l.draft ?? l.next.first:nil
        VStack(spacing:8){
            HStack{
                Text("Litter Due").font(.system(size:23,weight:.bold,design:.serif))
                Spacer()
                if status.isEmpty && l.draft==nil {
                    Button("New mating"){update(Entry())}.buttonStyle(Tack(active:true))
                }
            }.padding(.horizontal,18).frame(height:47).background(brick)
            Journey(entry:e,now:now,preview:c.isPreview){straw,peg in
            VStack(spacing:3){
            HStack(spacing:16){
                Nest(kind:e?.kind,fill:straw).frame(width:163,height:105)
                VStack(alignment:.leading,spacing:4){
                    if let e {
                        Text(e.name.isEmpty ? e.kind.rawValue.capitalized:e.name+" • "+e.kind.rawValue.capitalized).lineLimit(1).bold()
                        Text(e.birth == nil ? e.count(now):"Born").font(.system(size:27,weight:.heavy,design:.rounded)).foregroundStyle(gold)
                        Text((e.birth == nil ? "Due ":"")+label(e.birth ?? e.due)).bold()
                        if e.birth==nil{Text("Window  "+e.window)}
                    } else {
                        Text(status.isEmpty ? "Barn calendar":status).font(.title2.bold()).foregroundStyle(gold)
                        Text(status=="Opening" ? "Reading your local records.":status.isEmpty ? "No births due. Add a mating to start a countdown.":"Couldn’t read the calendar. Your saved records are untouched.")
                        if status=="Read error"{Button("Try again"){book.load()}}
                    }
                }.frame(maxWidth:.infinity,alignment:.leading)
            }.padding(.horizontal,18)
            if let e {
                HStack(spacing:7){
                    Text("Mated")
                    VStack(spacing:0){
                        GeometryReader { bounds in
                            let x=6.67+(bounds.size.width-24.15)*peg
                            Text("Today").foregroundStyle(gold)
                                .position(x:min(bounds.size.width-21,max(21,x)),y:7)
                        }.frame(height:14)
                        Rope(fill:peg,duration:e.span).frame(height:23)
                    }
                    Text("Due")
                }.font(.caption.bold()).padding(.horizontal,18)
            }
            }
            }
            if !book.warning.isEmpty && !c.isPreview {
                HStack{Text(book.warning);Button("Retry"){book.save(true)}}.foregroundStyle(gold)
            }
            if status.isEmpty,let draft=l.draft {
                ScrollView{editor(draft).padding(.horizontal,18).padding(.bottom,16)}
            } else if status.isEmpty && !l.rows.isEmpty {
                HStack{
                    Button("Expected (\(l.next.count))"){history=false}.buttonStyle(Tack(active:!history))
                    Button("Birth history"){history=true}.buttonStyle(Tack(active:history))
                    Spacer()
                    Text("Select to edit").font(.caption)
                }.padding(.horizontal,18)
                ScrollView {
                    LazyVStack(spacing:8){
                        if history {
                            let past=l.rows.filter{$0.birth != nil}
                            if past.isEmpty {Text("Recorded births will appear here.")}
                            ForEach(Set(past.map(\.mother)).sorted(),id:\.self){key in
                                let group=past.filter{$0.mother==key}.sorted{($0.birth ?? now)>($1.birth ?? now)}
                                Text(group.first?.name ?? "").bold().foregroundStyle(gold).frame(maxWidth:.infinity,alignment:.leading)
                                ForEach(group){row($0)}
                            }
                        } else {
                            CalendarBoard(entries:l.next,now:now){update($0)}
                            ForEach(l.next){row($0)}
                            if l.next.isEmpty{Text("All births recorded.")}
                        }
                    }.padding(.horizontal,18)
                }
            } else {
                if status.isEmpty {
                    CalendarBoard(entries:[],now:now){update($0)}.padding(.horizontal,18)
                } else { Rail().frame(height:12).padding(.horizontal,22) }
                HStack{ForEach([Kind.rabbit,.goat,.dog],id:\.self){Nest(kind:$0,fill:0)}}
                    .frame(height:status.isEmpty ? 58:100).padding(.horizontal,20)
                Text(status.isEmpty ? "Choose a species and mating date.\nRecord each birth here to build a history.":"Your local barn calendar").multilineTextAlignment(.center).foregroundStyle(gold)
                Spacer()
            }
        }.frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.top)
        .background(Board()).foregroundStyle(cream).tint(gold).buttonStyle(Tack())
        .font(.system(size:14,design:.rounded)).environment(\.locale,Locale(identifier:"en_US"))
    }
    func row(_ e:Entry)->some View{
        Button{update(e)}label:{
            VStack(alignment:.leading,spacing:5){
                HStack{
                    Text(e.name+" • "+e.kind.rawValue.capitalized)
                    Spacer()
                    Text(e.birth == nil ? e.count(now):e.young+" young").foregroundStyle(gold)
                }
                Text((e.birth == nil ? "Due ":"Born ")+label(e.birth ?? e.due)).fontWeight(.regular)
                if let a=e.alarm {
                    Text(a<Date() ? "Reminder time passed":ledger.alarms?[e.id.uuidString]==a ? "Reminder set • "+label(a):"Reminder pending • "+label(a))
                }
                if !e.notes.isEmpty {Text(e.notes).fontWeight(.regular)}
            }.padding(.vertical,8)
        }
    }
    func editor(_ e:Entry)->some View{
        VStack(alignment:.leading,spacing:10){
            field("Mother’s name",bind(e,\.name))
            ForEach([Array(Kind.allCases.prefix(4)),Array(Kind.allCases.suffix(3))],id:\.self){group in
                HStack(spacing:6){
                    ForEach(group,id:\.self){kind in
                        Button{
                            var copy=e
                            if kind != e.kind {copy.kind=kind;copy.estimate=nil;update(copy)}
                        }label:{
                            HStack(spacing:3){
                                Chalk(kind:kind,ink:e.kind==kind ? slate:cream).frame(width:30,height:23)
                                Text(kind.rawValue.capitalized).font(.system(size:12,weight:.bold))
                            }.frame(maxWidth:.infinity,minHeight:37)
                            .foregroundStyle(kind==e.kind ? slate:cream)
                            .background(kind==e.kind ? gold:cream.opacity(0.12),in:RoundedRectangle(cornerRadius:6))
                        }.buttonStyle(.plain)
                    }
                }
            }
            dateRow("Mated",e.mating,e)
            dateRow("Due",e.due,e)
            HStack{
                Text("Typical gestation • \(e.kind.term) days")
                if e.estimate != nil{Button("Reset due date"){var copy=e;copy.estimate=nil;update(copy)}}
            }
            if let b=e.birth {
                dateRow("Born",b,e)
                field("Number of young",bind(e,\.young))
                Button("Mark as expected"){var copy=e;copy.birth=nil;update(copy)}
            } else {
                Button(e.remind==true ? "✓ Remind me one week before":"○ Remind me one week before"){
                    var copy=e;copy.remind=e.remind != true;update(copy)
                }.buttonStyle(Tack(active:e.remind==true))
                if let a=e.alarm {Text(a<Date() ? "Reminder date has passed.":"\(label(a)) at 9 AM • Requires notifications. Open within 30 days before the reminder to schedule it.")}
                if ledger.rows.contains(where:{$0.id==e.id}){
                    Button("Record birth"){var copy=e;copy.birth=Date();update(copy);picker="Born"}
                }
            }
            field("Notes",bind(e,\.notes))
            if let reason=e.problem(Date()){Text(reason).foregroundStyle(gold)}
            if deleting {
                Text("Delete this entry and its notes permanently?")
                HStack{
                    Button("Keep"){deleting=false}
                    Button("Delete permanently"){
                        book.ledger.rows.removeAll{$0.id==e.id}
                        update(nil);book.save(true)
                    }
                }
            } else {
                HStack{
                    Button("Cancel"){update(nil)}
                    if ledger.rows.contains(where:{$0.id==e.id}){Button("Delete"){deleting=true}}
                    Spacer()
                    Button("Save entry"){
                        book.ledger.commit(Date());book.save(true)
                        picker="";history=e.birth != nil
                    }.buttonStyle(Tack(active:true)).disabled(e.problem(Date()) != nil).opacity(e.problem(Date())==nil ? 1:0.5)
                }
            }
        }
    }
    func dateRow(_ title:String,_ date:Date,_ e:Entry)->some View{
        VStack{
            HStack{
                Text(title).bold()
                Spacer()
                Button(label(date)+"  ▾"){picker=picker==title ? "":title}
            }
            if picker==title {
                Month(date:date){d in
                    var copy=e
                    if title=="Born"{copy.birth=d}
                    else if title=="Due"{copy.estimate=d}
                    else {copy.mating=d;copy.estimate=nil}
                    update(copy)
                }
            }
        }
    }
}
