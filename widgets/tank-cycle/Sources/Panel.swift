import SwiftUI
import DockMagicKit

struct KitButton:ButtonStyle {
    func makeBody(configuration:Configuration)->some View {
        configuration.label.font(.system(size:13,weight:.semibold,design:.rounded))
            .padding(.horizontal,12).frame(minHeight:32).foregroundStyle(paper)
            .background((configuration.isPressed ? ink:sea).gradient,in:RoundedRectangle(cornerRadius:8))
    }
}
func changeAge(_ date:Date,_ today:Date)->String {
    let count=days(date,today)
    if count<=0 {return "today"}
    return count==1 ? "1 day ago":"\(count) days ago"
}

struct KitTab:ButtonStyle {
    let selected:Bool
    func makeBody(configuration:Configuration)->some View {
        configuration.label
            .font(.system(size:13,weight:.semibold,design:.rounded))
            .padding(.horizontal,12).frame(minHeight:32)
            .foregroundStyle(selected ? paper:ink)
            .background(selected ? ink : configuration.isPressed ? sea.opacity(0.18):Color.white.opacity(0.6),in:Capsule())
            .overlay(Capsule().strokeBorder(selected ? ink:sea,lineWidth:1.2))
    }
}
struct Panel:View {
    let c:PopupContext
    @ObservedObject var model=Journal.shared
    @State var page="Chart"
    @State var confirm=false
    @State var hover=false
    var book:Book {c.isPreview ? (c.previewState == .empty ? Book():Book.sample):model.book}
    var status:String {c.isPreview ? previewStatus(c.previewState):model.state}
    func change(_ edit:(inout Book)->Void){
        guard !c.isPreview else{return}
        var b=book
        edit(&b)
        model.update(b)
    }
    func start(_ d:Draft?){
        confirm=false
        model.alarmError=""
        change{$0.draft=d}
    }
    var body:some View {
        VStack(alignment:.leading,spacing:14){
            HStack(spacing:16){
                Tank(values:status.isEmpty ? book.tests.last?.values:nil,hover:hover,event:model.testEvent)
                    .frame(width:183,height:119).onHover{hover=$0}
                VStack(alignment:.leading,spacing:5){
                    Text("TANK CYCLE").tracking(2).bold().foregroundStyle(.mint)
                    Text(status.isEmpty ? (book.tests.isEmpty ? "No tests yet":book.cycle.0):status).font(.system(size:29,weight:.bold,design:.rounded))
                    if status.isEmpty {
                        Text(book.change.map{ "Last change · "+fmt($0.values[0])+"% · "+changeAge($0.date,model.today)} ?? "No water changes recorded")
                        Text(book.tests.isEmpty ? "Start with a strip reading." : book.cycle.0=="Cycled" ? "Seven-day run completed" : "\(book.cycle.1) qualifying days at last test")
                    } else {Text(status=="Loading" ? "Opening your local log":"Your log could not be opened.")}
                }.font(.system(size:13)).foregroundStyle(paper)
            }.frame(maxWidth:.infinity,alignment:.leading).padding(14).background(ink.gradient,in:RoundedRectangle(cornerRadius:15))
            if !model.notice.isEmpty { Button(model.notice){model.update(model.book)} }
            if !status.isEmpty {
                Tank(values:nil,hover:false).overlay{
                    if status=="Read error" {Button("Reopen log"){Task{await model.load()}}}
                }
            } else if let d=book.draft {
                ScrollView{editor(d).padding(6)}.disabled(model.busy)
            } else {
                HStack {
                    ForEach(["Chart","Log","Reminders"],id:\.self){p in
                        Button(p){page=p}.buttonStyle(KitTab(selected:page==p)).accessibilityAddTraits(page==p ? .isSelected:[])
                    }
                    Spacer()
                    Button("+ Test"){start(Draft(kind:"Test",fields:Array(repeating:"",count:4)))}
                    Button("+ Change"){start(Draft(kind:"Change",fields:[""]))}
                }
                ScrollView {
                    if page=="Chart" {chart}
                    else if page=="Log" {history}
                    else {reminders}
                }
            }
        }.padding(16).frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.topLeading)
        .background(paper).foregroundStyle(ink).buttonStyle(KitButton()).tint(sea)
        .font(.system(size:14,design:.rounded)).environment(\.colorScheme,.light).environment(\.locale,Locale(identifier:"en_US"))
    }
    var chart:some View {
        let rows=book.tests
        return VStack(alignment:.leading,spacing:9){
            HStack {
                Text("Strip history").font(.title3.bold())
                Spacer()
                Text("ppm except pH")
                Button("Targets"){start(Draft(kind:"Targets",fields:book.ranges.flatMap{$0.isEmpty ? ["",""]:$0.map(fmt)}))}
            }
            ForEach(0..<4,id:\.self){i in
                let values=rows.map{$0.values[i]}
                let range=book.ranges[i]
                HStack(spacing:10){
                    RoundedRectangle(cornerRadius:4).fill((values.last.map{dye(i,$0)} ?? paper).gradient)
                        .overlay(RoundedRectangle(cornerRadius:4).strokeBorder(ink.opacity(0.22),lineWidth:2)).frame(width:36,height:36)
                    VStack(alignment:.leading){
                        Text(names[i]).bold()
                        Text(values.last.map(fmt) ?? "No test")
                    }.frame(width:83,alignment:.leading)
                    if let last=values.last {
                        Plot(values:values,dates:rows.map(\.date),range:range)
                        VStack(alignment:.trailing){
                            if range.isEmpty {Text("No target")}
                            else {
                                Text(last<range[0] ? "Below":last>range[1] ? "Above":"In range").bold()
                                Text(range.map(fmt).joined(separator:" – "))
                            }
                        }.font(.system(size:12)).frame(width:115,alignment:.trailing)
                    } else {
                        HStack(spacing:3){
                            ForEach(0..<7,id:\.self){j in
                                let step: Double = [0.25,0.25,5,0.5][i]
                                let value: Double = Double(j)*step + (i==3 ? 5.5:0)
                                Rectangle().fill(dye(i,value).gradient)
                            }
                        }.frame(height:22)
                        Text(range.isEmpty ? "Colour key":range.map(fmt).joined(separator:" – ")).font(.caption)
                    }
                }.padding(7).background(.white.opacity(0.67),in:RoundedRectangle(cornerRadius:9))
            }
            Text(rows.isEmpty ? "Choose + Test to log all four pads. Colours are illustrative." : "Spacing shows elapsed time. Shading shows your targets.").bold()
            Text("After ammonia and nitrite have both appeared, log seven consecutive days with both at zero and nitrate above zero. Once Cycled, only ammonia or nitrite above zero ends that status.")
        }.font(.system(size:13))
    }
    var history:some View {
        LazyVStack(alignment:.leading){
            if book.entries.isEmpty {Text("Use + Test or + Change to begin your log.").padding();Tank(values:nil,hover:false).frame(height:260)}
            ForEach(book.sorted.reversed()){e in
                HStack {
                    VStack(alignment:.leading){
                        Text(e.date.formatted(date:.abbreviated,time:.shortened)).bold()
                        Text(e.test ? (0..<4).map{names[$0]+" "+fmt(e.values[$0])}.joined(separator:" · "):"Water change · "+fmt(e.values[0])+"%")
                    }
                    Spacer()
                    Button("Edit"){start(Draft(kind:e.test ? "Test":"Change",id:e.id,date:e.date,fields:e.values.map(fmt)))}
                }.padding(10).background(.white.opacity(0.7),in:RoundedRectangle(cornerRadius:8))
            }
        }
    }
    var reminders:some View {
        VStack(alignment:.leading,spacing:14){
            if !model.alarmError.isEmpty {Text(model.alarmError)}
            Text("Reminders").font(.title2.bold())
            ForEach(0..<2,id:\.self){i in
                let m=book.times[i]
                HStack {
                    Text(i==0 ? "Water test":"Water change").bold()
                    Spacer()
                    Text(m<0 ? "Off":book.rules[i].label+" · "+String(format:"%02d:%02d",m/60,m%60))
                    Button(m<0 ? "Set time":"Edit"){
                        let time=Calendar.current.date(bySettingHour:m<0 ? 9:m/60,minute:m<0 ? 0:m%60,second:0,of:Date()) ?? Date()
                        start(Draft(kind:i==0 ? "Test reminder":"Change reminder",date:time,repeatRule:book.rules[i]))
                    }
                }.padding().background(.white.opacity(0.65),in:RoundedRectangle(cornerRadius:10))
            }
            Text("Allow notifications for alerts. Weekly and interval alerts queue up to four dates within 30 days. The queue refills at startup and each day while running.")
            Tank(values:book.tests.last?.values,hover:hover,event:model.testEvent).frame(height:140).onHover{hover=$0}
        }
    }
    func field(_ d:Draft,_ i:Int)->some View {
        TextField("Value",text:Binding(get:{d.fields[i]},set:{s in
            change{b in if b.draft?.kind==d.kind {b.draft?.fields[i]=s}}
        })).textFieldStyle(.plain).padding(9).background(.white,in:RoundedRectangle(cornerRadius:7)).overlay(RoundedRectangle(cornerRadius:7).strokeBorder(sea.opacity(0.45)))
    }
    func ranges(_ d:Draft)->[[Double]]? {
        var result=[[Double]]()
        for i in 0..<4 {
            let a=d.fields[i*2],b=d.fields[i*2+1]
            if a.isEmpty && b.isEmpty {result.append([]);continue}
            guard let l=number(a,i),let h=number(b,i),l<=h else{return nil}
            result.append([l,h])
        }
        return result
    }
    func scheduleEditor(_ d:Draft,_ time:Binding<Date>)->some View {
        let rule=d.repeatRule ?? RepeatRule()
        let mode=rule.weekday>0 ? 1 : rule.daily ? 0:2
        return VStack(alignment:.leading,spacing:12){
            DatePicker("At",selection:time,displayedComponents:.hourAndMinute)
            HStack {
                ForEach(0..<3,id:\.self){k in
                    Button((k==mode ? "✓ ":"")+["Daily","Weekly","Every N days"][k]){
                        guard k != mode else{return}
                        let weekday=k==1 ? Calendar.current.component(.weekday,from:Date()):0
                        change{$0.draft?.repeatRule=RepeatRule(weekday:weekday,interval:k==2 ? 3:1)}
                    }
                }
            }
            if mode==1 {
                Picker("Weekday",selection:Binding(get:{rule.weekday},set:{n in
                    change{$0.draft?.repeatRule=RepeatRule(weekday:n)}
                })){
                    ForEach(1...7,id:\.self){n in Text(RepeatRule.weekdays[n]).tag(n)}
                }.pickerStyle(.menu)
            } else if mode==2 {
                Stepper(rule.label,value:Binding(get:{rule.interval},set:{n in
                    change{$0.draft?.repeatRule=RepeatRule(interval:n,anchor:rule.anchor)}
                }),in:2...28)
                DatePicker("Starting",selection:Binding(get:{rule.anchor},set:{date in
                    change{$0.draft?.repeatRule=RepeatRule(interval:rule.interval,anchor:date)}
                }),in:...Date().addingTimeInterval(28*86400),displayedComponents:.date)
            }
        }
    }
    func editor(_ d:Draft)->some View {
        let target=d.kind=="Targets",alarm=d.fields.isEmpty
        let index=d.kind=="Test reminder" ? 0:1
        let valid=target ? ranges(d) != nil:alarm || (d.parsed != nil && d.date<=Date())
        return VStack(alignment:.leading,spacing:13){
            HStack{
                Text(d.kind).font(.title2.bold())
                Spacer()
                Button("Cancel"){start(nil)}
                if valid && !confirm {Button("Save"){
                    if alarm {
                        let cal=Calendar.current
                        model.alarm(index,cal.component(.hour,from:d.date)*60+cal.component(.minute,from:d.date),d.repeatRule ?? RepeatRule())
                    } else {
                        change {b in
                            if target {b.targets=ranges(d)}
                            else if let v=d.parsed {
                                let row=Entry(id:d.id ?? UUID(),date:d.date,values:v)
                                if let j=b.entries.firstIndex(where:{$0.id==row.id}) {b.entries[j]=row}
                                else {b.entries.append(row)}
                            }
                            b.draft=nil
                        }
                        if d.kind=="Test" && !c.isPreview {model.testEvent=UUID()}
                    }
                }}
            }
            if target {Text("Minimum and maximum in ppm except pH. Clear both fields to remove a target, then save.")}
            else {
                let binding=Binding(get:{d.date},set:{date in change{$0.draft?.date=date}})
                HStack {
                    if alarm {scheduleEditor(d,binding)}
                    else {DatePicker("Recorded",selection:binding,in:...Date())}
                }.padding(10).background(sea.opacity(0.12),in:RoundedRectangle(cornerRadius:9))
            }
            ForEach(0..<(target ? 4:d.fields.count),id:\.self){i in
                let k=d.kind=="Change" ? 4:i
                HStack{
                    Text(names[k]+(k==4 ? " (%)":k==3 ? "":" (ppm)")).bold().frame(width:132,alignment:.leading)
                    field(d,target ? 2*i:i)
                    if target {Text("to");field(d,2*i+1)}
                }
            }
            if !valid {Text(d.kind=="Change" ? "Enter more than 0 and up to 100%.":"Enter complete values with up to four decimal places. Use 0–14 for pH and 0–1,000,000 for ppm. Check the order of limits.")}
            if d.id != nil || (alarm && book.times[index]>=0) {
                if confirm {
                    HStack{
                        Button("Keep"){confirm=false}
                        Button(alarm ? "Confirm turn off":"Confirm deletion"){
                            if alarm {model.alarm(index,-1)}
                            else {change{b in b.entries.removeAll{$0.id==d.id};b.draft=nil}}
                            confirm=false
                        }
                    }
                } else {Button(alarm ? "Turn off":"Delete entry"){confirm=true}}
            }
            if !model.alarmError.isEmpty {Text(model.alarmError)}
        }
    }
}
struct GraphScale {
    let low:Double
    let high:Double
    let first:Date
    let last:Date
    init(_ values:[Double],_ dates:[Date],_ range:[Double]){
        let domain=values+range
        low=domain.min() ?? 0
        high=domain.max() ?? 0
        first=dates.first ?? .distantPast
        last=dates.last ?? first
    }
    func x(_ date:Date)->CGFloat {
        let span=last.timeIntervalSince(first)
        return span>0 ? date.timeIntervalSince(first)/span:0.5
    }
    func y(_ v:Double)->CGFloat {high==low ? 0.5:(high-v)/(high-low)}
    func label(_ date:Date)->String {
        let style=Date.FormatStyle.dateTime.locale(Locale(identifier:"en_US")).month(.abbreviated).day()
        let sameYear=Calendar.current.isDate(first,equalTo:last,toGranularity:.year)
        return date.formatted(sameYear ? style:style.year())
    }
}
struct Plot:View {
    let values:[Double]
    let dates:[Date]
    let range:[Double]
    var body:some View {
        let scale=GraphScale(values,dates,range)
        HStack(alignment:.top,spacing:4){
            VStack(alignment:.trailing){
                Text(fmt(scale.high))
                if scale.low != scale.high {Spacer();Text(fmt(scale.low))}
            }.frame(height:38).fixedSize(horizontal:true,vertical:false)
            VStack(spacing:2){
                Canvas {ctx,size in
                    let w=size.width-8
                    func y(_ v:Double)->CGFloat {4+(size.height-8)*scale.y(v)}
                    if let low=range.first,let high=range.last {
                        let height=max(3,y(low)-y(high))
                        let top=(y(low)+y(high)-height)/2
                        let band=CGRect(x:2,y:top,width:w+4,height:height)
                        ctx.fill(Path(roundedRect:band,cornerRadius:2),with:.color(sea.opacity(0.19)))
                    }
                    var line=Path()
                    for (j,pair) in zip(values,dates).enumerated(){
                        let point=CGPoint(x:4+w*scale.x(pair.1),y:y(pair.0))
                        if j==0 {line.move(to:point)} else {line.addLine(to:point)}
                        let dot=CGRect(x:point.x-2.75,y:point.y-2.75,width:5.5,height:5.5)
                        ctx.fill(Path(ellipseIn:dot),with:.color(sea))
                    }
                    ctx.stroke(line,with:.color(sea),lineWidth:2)
                }.frame(height:38)
                HStack(spacing:2){
                    Text(scale.label(scale.first))
                    if scale.first != scale.last && days(scale.first,scale.last)==0 {
                        Text(scale.first.formatted(.dateTime.locale(Locale(identifier:"en_GB")).hour().minute()))
                    }
                    if scale.first != scale.last {
                        Spacer(minLength:1)
                        Text(days(scale.first,scale.last)==0 ? scale.last.formatted(.dateTime.locale(Locale(identifier:"en_GB")).hour().minute()):scale.label(scale.last))
                    }
                }.lineLimit(1).minimumScaleFactor(0.9)
            }
        }.font(.system(size:10,weight:.medium))
    }
}
