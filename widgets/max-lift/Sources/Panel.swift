import SwiftUI
import DockMagicKit
struct Ticket:ButtonStyle {
    var primary=false
    func makeBody(configuration c:Configuration)->some View {
        c.label.font(showFont(13)).padding(.horizontal,9).frame(minHeight:27)
            .foregroundStyle(primary ? paper:ink)
            .background(RoundedRectangle(cornerRadius:4).fill(primary ? red:paper).shadow(color:ink,radius:0,y:c.isPressed ? 0:2))
            .overlay(RoundedRectangle(cornerRadius:4).strokeBorder(ink))
            .offset(y:c.isPressed ? 2:0)
    }
}
func stamp(_ date:Date,_ format:String="MMM d, yyyy")->String{
    let f=DateFormatter()
    f.locale=Locale(identifier:"en_US")
    f.dateFormat=format
    return f.string(from:date)
}
struct Panel:View {
    let c:PopupContext
    @ObservedObject var log:Log
    init(c:PopupContext){
        self.c=c
        self._log=ObservedObject(wrappedValue:c.isPreview ? .demo:.shared)
    }
    @State var deleting:UUID?
    @State var calendar=false
    @State var month=Date()
    var b:Book {c.previewState == .empty ? Book():log.book}
    var problem:Bool {log.failed || c.previewState == .failed || log.loading || c.previewState == .loading}
    func field(_ label:String,_ key:WritableKeyPath<Book,String>,_ width:CGFloat)->some View{
        TextField("",text:Binding(get:{log.book[keyPath:key]},set:{v in log.update{$0[keyPath:key]=v}}),prompt:Text(label).foregroundColor(ink.opacity(0.7)))
            .textFieldStyle(.plain).font(showFont(15)).padding(7).frame(width:width).background(paper).border(ink,width:1.5).accessibilityLabel(label)
    }
    var body:some View {
        VStack(spacing:12){
            HStack {
                Text("★  ✦  ★")
                Text("MAX LIFT").font(showFont(32)).tracking(2).foregroundStyle(red).shadow(color:paper,radius:0,y:2)
                Text("★  ✦  ★")
            }.font(showFont(16))
            if problem {
                Spacer()
                Tower(value:nil,strike:0,record:false).frame(width:120,height:230)
                if log.loading || c.previewState == .loading {Text("Opening your lift log")}
                else {
                    Text("Can’t read the log. Your saved sets are untouched.")
                    Button("Try again"){log.reload()}
                }
                Spacer()
            } else {
                HStack {
                    ForEach(Lift.allCases,id:\.self){l in
                        Button {if l != b.lift {log.update{$0.lift=l;$0.clear()};log.record=false;deleting=nil}} label:{Text(l.rawValue).frame(maxWidth:.infinity)}
                            .buttonStyle(Ticket(primary:b.lift==l)).disabled(b.editing != nil && l != b.lift)
                    }
                }
                HStack(spacing:12){
                    VStack(spacing:3){
                        Text((log.record || c.previewExample=="Record") ? "★ RECORD ★":"BEST ESTIMATE").font(showFont(12)).foregroundStyle(red)
                        Text(b.best.map(kg) ?? "No best yet").font(showFont(b.best==nil ? 18:25))
                        Tower(value:b.best,strike:log.strike,record:log.record || c.previewExample=="Record",target:log.target,previewBurst:c.previewExample=="Record").frame(width:80,height:166)
                        Text(b.change(log.today).map{"+\($0) kg in 8 weeks"} ?? "No 8-week trend").font(.system(size:12,weight:.bold))
                    }.frame(width:134)
                    VStack(spacing:8){
                        Text("Set estimates · kg").font(showFont(14))
                        Plot(sets:Array(b.good.reversed())).frame(height:97)
                        Text("Suggested loads").font(showFont(14))
                        LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:3),count:4),spacing:4){
                            ForEach(12...19,id:\.self){i in
                                VStack(spacing:1){
                                    Text("\(i*5)%").foregroundStyle(gold)
                                    Text(b.best==nil ? "—":kg(b.load(i*5))).foregroundStyle(paper)
                                }.font(showFont(12)).frame(maxWidth:.infinity).padding(.vertical,3).background(ink)
                            }
                        }
                    }
                }.frame(height:244)
                Rectangle().frame(height:2)
                HStack(spacing:7){
                    field("kg",\.weight,105)
                    Text("×")
                    field("Reps",\.reps,64)
                    Button(stamp(b.day ?? Date())){month=b.day ?? Date();calendar=true}
                    Spacer(minLength:0)
                    Button(b.editing==nil ? "Log set":"Save"){log.submit();deleting=nil}.buttonStyle(Ticket(primary:true)).disabled(b.candidate==nil)
                }
                HStack{
                    if log.warning {Text("Save failed. Check space.");Button("Retry"){log.update{_ in }}}
                    else if let problem=b.inputError {Text(problem)}
                    else if let s=b.candidate {
                        Text("Estimate  "+kg(s.estimate)+(s.reliable ? "":" • Unreliable above 12 reps"))
                    } else {Text("Enter weight in kg and whole reps.")}
                    Spacer()
                    if b.editing != nil {Button("Cancel"){log.update{$0.clear()}}}
                }.foregroundStyle(log.warning || b.inputError != nil ? red:ink.opacity(0.78)).frame(height:25)
                HStack{
                    Text("SET HISTORY").font(showFont(13))
                    Spacer()
                    Text("Over 12 reps? History only.").italic()
                }
                ScrollView {
                    LazyVStack(spacing:4){
                        if b.history.isEmpty {Text("Log your first \(b.lift.rawValue.lowercased()) set above.").padding(.top,24)}
                        ForEach(b.history){s in
                            HStack {
                                Text(stamp(s.date)).frame(width:92,alignment:.leading)
                                if deleting==s.id {
                                    Text("Delete this set?")
                                    Spacer()
                                    Button("Keep"){deleting=nil}
                                    Button("Delete"){log.update{v in v.sets.removeAll{$0.id==s.id};if v.editing==s.id{v.clear()}};log.record=false;deleting=nil}.buttonStyle(Ticket(primary:true))
                                } else {
                                    Text("\(s.weight.formatted(.number.locale(Locale(identifier:"en_US")).grouping(.never))) kg × \(s.reps)")
                                    Spacer()
                                    Text(s.reliable ? kg(s.estimate):"Unreliable").foregroundStyle(red)
                                    Button("Edit"){log.update{$0.weight=String(s.weight);$0.reps=String(s.reps);$0.day=s.date;$0.editing=s.id}}
                                    Button("Delete"){deleting=s.id}
                                }
                            }.padding(5).background(paper.opacity(0.55))
                        }
                    }
                }.frame(maxWidth:.infinity,maxHeight:.infinity)
            }
        }.font(.system(size:12,weight:.semibold,design:.serif)).padding(20)
        .frame(width:c.size.width,height:c.size.height)
        .background(Poster()).overlay(Rectangle().strokeBorder(red,lineWidth:3).padding(7)).overlay(Rectangle().strokeBorder(ink).padding(12))
        .overlay{if calendar {picker}}
        .foregroundStyle(ink).buttonStyle(Ticket()).environment(\.colorScheme,.light)
    }
    var picker:some View {
        let first=days.dateInterval(of:.month,for:month)?.start ?? month
        let offset=days.component(.weekday,from:first)-1
        return ZStack{
            ink.opacity(0.68).onTapGesture{calendar=false}
            VStack{
                HStack{
                    Button("Previous"){month=days.date(byAdding:.month,value:-1,to:first) ?? month}
                    Spacer()
                    Text(stamp(month,"MMMM yyyy")).font(showFont(16))
                    Spacer()
                    Button("Next"){month=days.date(byAdding:.month,value:1,to:first) ?? month}.disabled(days.isDate(month,equalTo:Date(),toGranularity:.month))
                }
                LazyVGrid(columns:Array(repeating:GridItem(.flexible()),count:7)){
                    ForEach(["Su","Mo","Tu","We","Th","Fr","Sa"],id:\.self){Text($0)}
                    ForEach(0..<42,id:\.self){i in
                        let d=shift(first,i-offset)
                        if days.isDate(d,equalTo:first,toGranularity:.month){
                            Button(stamp(d,"d")){log.update{$0.day=d};calendar=false}
                                .buttonStyle(Ticket(primary:days.isDate(d,inSameDayAs:b.day ?? Date()))).disabled(d>Date()).opacity(d>Date() ? 0.35:1)
                        } else {Color.clear.frame(height:27)}
                    }
                }
                HStack{Button("Today"){log.update{$0.day=nil};calendar=false};Button("Cancel"){calendar=false}}
            }.padding().frame(width:370).background(Poster()).border(red,width:3)
        }
    }
}
struct Plot:View{
    let sets:[Attempt]
    var body:some View {
        VStack(spacing:3){
            if let first=sets.first,let last=sets.last{
                let high=sets.map(\.estimate).max() ?? 1
                let low=sets.map(\.estimate).min() ?? 0
                HStack{
                    VStack{Text(kg(high));Spacer();if high != low {Text(kg(low))}}
                    Canvas {g,s in
                        var line=Path()
                        for (i,a) in sets.enumerated(){
                            let x=sets.count==1 ? 0.5:Double(i)/Double(sets.count-1)
                            let y=high==low ? 0.5:(high-a.estimate)/(high-low)
                            let p=CGPoint(x:5+x*(s.width-10),y:5+y*(s.height-10))
                            if i==0 {line.move(to:p)} else {line.addLine(to:p)}
                            g.fill(Path(ellipseIn:CGRect(x:p.x-3,y:p.y-3,width:6,height:6)),with:.color(red))
                        }
                        g.stroke(line,with:.color(red),lineWidth:2)
                    }
                }
                HStack{Text(stamp(first.date));Spacer();if sets.count>1 {Text(stamp(last.date))}}
            } else {Text("Log a set of 1 to 12 reps\nto start your chart.").multilineTextAlignment(.center)}
        }.padding(7).frame(maxWidth:.infinity,maxHeight:.infinity).background(paper.opacity(0.75)).border(red)
    }
}
