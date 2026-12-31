import SwiftUI
import DockMagicKit

struct Key:ButtonStyle{
    var active=false
    func makeBody(configuration c:Configuration)->some View{
        c.label.font(.system(size:12,weight:.bold)).foregroundStyle(active ? ink:cream)
            .padding(.horizontal,10).frame(height:28)
            .background(RoundedRectangle(cornerRadius:6).fill(sheen(active ? [cream,brass]:[enamel,ink])).shadow(color:.black.opacity(0.65),radius:1,y:2))
            .overlay(RoundedRectangle(cornerRadius:6).strokeBorder(cream.opacity(c.isPressed ? 1:0.32)))
            .brightness(c.isPressed ? 0.2:0)
    }
}
struct Wood:View{
    func draw(_ ctx:GraphicsContext,_ s:CGSize){
        for i in 0..<Int(s.width){
            var p=Path()
            for j in 0...40{
                let wave:Double=sin(Double(i)/16+Double(j)/6)
                let x:Double=Double(i)+wave*2
                let q=CGPoint(x:x,y:s.height*CGFloat(j)/40)
                if j==0{p.move(to:q)}else{p.addLine(to:q)}
            }
            let seam=i%92==0
            let shade:Double=seam ? 0.7:0.1+0.095*sin(Double(i)*23)
            ctx.stroke(p,with:.color(.black.opacity(shade)),lineWidth:seam ? 3:1)
        }
    }
    var body:some View{
        Canvas{ctx,s in draw(ctx,s)}.background(sheen([Color(red:0.45,green:0.24,blue:0.13),Color(red:0.19,green:0.095,blue:0.06)]))
    }
}
struct Cupboard:View{
    let c:PopupContext
    @ObservedObject var store=Store.shared
    @State var message=""
    @State var deleting=false
    @State var offset=0
    @State var calendar=false
    var b:Ledger{
        get{c.isPreview ? Ledger.sample(c.previewState):store.book}
        nonmutating set{if !c.isPreview{store.book=newValue}}
    }
    var m:Meter{b.meter}
    var now:Date{store.today}
    var unit:String{units[b.fuel]}
    var failed:Bool{c.isPreview ? c.previewState == .failed:store.failed}
    var loading:Bool{c.isPreview ? c.previewState == .loading:(!store.ready && !failed)}
    func field(_ title:String,_ key:WritableKeyPath<Ledger,String?>,_ fallback:String="")->some View{
        TextField(title,text:Binding(get:{b[keyPath:key] ?? fallback},set:{v in
            if v.utf8.count>128 {message="Please keep this field under 128 bytes.";return}
            message="";b[keyPath:key]=v
        })).textFieldStyle(.plain).padding(.horizontal,9).frame(height:29)
        .background(ink,in:RoundedRectangle(cornerRadius:5)).overlay(RoundedRectangle(cornerRadius:5).strokeBorder(brass.opacity(0.6)))
    }
    func reset(){deleting=false;message="";offset=0;b.clear();b.property=nil;b.rename=nil}
    func propertySave(){
        let name=(b.property ?? "").trimmingCharacters(in:.whitespacesAndNewlines)
        guard !name.isEmpty,!b.homes.contains(where:{$0.name.lowercased()==name.lowercased() && !(b.rename==true && $0.id==b.home?.id)}) else{message="Give this property a unique name.";return}
        var next=b
        if b.rename==true,let i=b.homes.firstIndex(where:{$0.id==b.home?.id}){next.homes[i].name=name}
        else{let h=Home(name:name);next.homes.append(h);next.selected=h.id;next.fuel=0}
        b=next;store.syncAlerts();reset()
    }
    var properties:some View{
        HStack{
            if b.property != nil || b.home==nil{
                if deleting{
                    Text("Delete this property and all its readings?")
                    Button("Delete"){
                        let id=b.home?.id
                        var next=b;next.homes.removeAll{$0.id==id};next.selected=next.homes.first?.id;b=next;store.syncAlerts();reset()
                    }.foregroundStyle(.red)
                }else{
                    field("Property name",\.property)
                    Button(b.rename==true ? "Save name":"Add property"){propertySave()}.buttonStyle(Key(active:true))
                    if b.rename==true{Button("Delete"){deleting=true}}
                }
                if b.home != nil{Button("Cancel"){reset()}}
            }else{
                ScrollView(.horizontal,showsIndicators:false){
                    HStack{ForEach(b.homes){h in
                        Button(h.name){reset();b.selected=h.id}.buttonStyle(Key(active:h.id==b.home?.id))
                    }}.padding(.vertical,3)
                }.frame(height:34)
                Button("Edit property"){reset();b.rename=true;b.property=b.home?.name}
                Button("Add property"){reset();b.property=""}
            }
        }
    }
    var reminder:String{
        guard let due=m.due(now) else{return "Add a starting reading"}
        let diff=day(now)-due
        if diff<0{return "Next reading · "+stamp(due)}
        return diff==0 ? "⚠ Reading due today":"⚠ Reading \(diff) "+(diff==1 ? "day":"days")+" late"
    }
    var instrument:some View{
        let v=m.readings.last?.value
        let spin=c.isPreview ? 0:store.spin
        return VStack(spacing:5){
            HStack{
                Screw()
                Text(fuels[b.fuel].uppercased()+"   •   "+unit).tracking(1.5).bold()
                Spacer()
                if b.home != nil {
                    Toggle("Remind at 9 am",isOn:Binding(get:{m.alerts != false},set:{enabled in
                        var meter=m
                        meter.alerts=enabled
                        b.set(meter)
                        store.syncAlerts()
                    })).toggleStyle(.switch).controlSize(.small).tint(brass)
                }
                Screw()
            }
            HStack(spacing:12){
                VStack(spacing:2){
                    Register(reading:v,count:6).frame(height:36)
                    Disc(event:spin).frame(width:172,height:15)
                }.frame(width:211)
                VStack(spacing:3){
                    HStack(spacing:8){
                        ForEach([100,10,1],id:\.self){p in Gauge(value:v.map{$0/p}).frame(width:32,height:32)}
                    }
                    HStack(spacing:8){
                        Text(m.rate.map{num($0)+" "+unit+"/d"} ?? "Daily use pending")
                        Text(m.forecast(now).map{cash($0)+" / month"} ?? "Estimate pending")
                    }.font(.system(size:13,weight:.bold,design:.rounded)).lineLimit(1).minimumScaleFactor(0.8)
                }.frame(maxWidth:.infinity)
            }
        }.padding(10).background(Shell(radius:14)).environment(\.spinEvent,spin)
    }
    func tariff(_ x:Double?)->String{x?.formatted(.number.grouping(.never).precision(.fractionLength(2...6))) ?? ""}
    func submit(_ remove:Bool=false){
        var meter=m
        var entry:Entry?
        if !remove {
            guard let p=amount(b.price ?? tariff(m.price)),let s=amount(b.charge ?? tariff(m.standing)) else{message="Enter both £ rates from 0 to 1,000,000 with up to six decimals.";return}
            meter.price=p;meter.standing=s
            if !(b.draft ?? "").isEmpty || b.editing != nil {
                let raw=(b.draft ?? "").trimmingCharacters(in:.whitespacesAndNewlines)
                guard raw.allSatisfy({$0.isASCII && $0.isNumber}),let v=Int(raw),v<1000000000000 else{message="Use up to 12 whole digits, without separators.";return}
                let n=b.when ?? day(now)
                let limit=(0..<(b.digits ?? 5)).reduce(1){x,_ in x*10}
                if b.rollover==true && !m.readings.contains(where:{$0.when<n && $0.id != b.editing}){message="A rollover needs an earlier reading.";return}
                entry=Entry(when:n,value:v,roll:b.rollover==true ? limit:nil)
            }else if m.readings.isEmpty{message="Enter the starting reading.";return}
        }
        if let problem=meter.change(b.editing,entry,today:day(Date())){message=problem;return}
        var next=b;next.set(meter);next.clear();b=next;message="";deleting=false
        if entry != nil {store.spin &+= 1}
        if entry != nil || remove {store.syncAlerts()}
    }
    var editor:some View{
        VStack(alignment:.leading,spacing:7){
            HStack{
                VStack(alignment:.leading){Text("Whole "+unit);field("Reading",\.draft)}
                VStack(alignment:.leading){Text("£ per "+unit);field("Unit price",\.price,tariff(m.price))}
                VStack(alignment:.leading){Text("£ per day");field("Standing charge",\.charge,tariff(m.standing))}
                VStack(alignment:.leading){
                    Text("Reading date")
                    Button(stamp(b.when ?? day(now))){calendar=true}.flyout($calendar){
                        VStack{
                            DatePicker("Date",selection:Binding(get:{dateOf(b.when ?? day(now))},set:{b.when=day($0)}),in:dateOf(-25567)...Date(),displayedComponents:.date).datePickerStyle(.graphical).tint(brass).environment(\.locale,Locale(identifier:"en_GB"))
                            Button("Done"){calendar=false}
                        }.padding().background(Shell())
                    }
                }
            }
            HStack{
                if deleting{
                    Text("Delete this reading?")
                    Button("Delete"){submit(true)}
                }else{
                    Button(b.rollover==true ? "✓ Rolled over":"Rolled over?"){b.rollover = !(b.rollover ?? false)}.buttonStyle(Key(active:b.rollover==true))
                    if b.rollover==true{
                        Button("−"){b.digits=max(1,(b.digits ?? 5)-1)}
                        Text("\(b.digits ?? 5) digits")
                        Button("+"){b.digits=min(12,(b.digits ?? 5)+1)}
                    }
                    Spacer()
                    if b.editing != nil{Button("Delete"){deleting=true}}
                    Button(b.editing != nil ? "Update":(b.draft ?? "").isEmpty && !m.readings.isEmpty ? "Save rates":"Add reading"){submit()}.buttonStyle(Key(active:true))
                }
                if b.editing != nil || b.draft != nil || b.price != nil || b.charge != nil || b.rollover==true || b.when != nil{Button("Cancel"){reset()}}
            }
        }.padding(10).background(Shell())
    }
    var chart:some View{
        let bars=(offset-5...offset).map{MonthBar(index:$0,now:now,meter:m)}
        let peak=max(0.000001,bars.flatMap{[$0.current,$0.previous]}.compactMap{$0}.max() ?? 1)
        return VStack(spacing:4){
            HStack{
                Button("‹"){offset-=1}.disabled(offset <= -1500).accessibilityLabel("Earlier month")
                Spacer()
                VStack(spacing:2){
                    Text(stamp(day(month(now,offset)),"MMMM yyyy")+(offset==0 ? " · to last reading":"")).bold()
                    HStack(spacing:14){
                        legend("Selected",bars.last?.current,brass)
                        legend("Last year",bars.last?.previous,pale)
                    }
                }
                Spacer()
                Button("›"){offset+=1}.disabled(offset==0).accessibilityLabel("Later month")
            }
            HStack(alignment:.bottom){
                ForEach(bars,id:\.index){bar in
                    VStack(spacing:2){
                        HStack(alignment:.bottom,spacing:3){
                            column(bar.current,peak,brass)
                            column(bar.previous,peak,pale)
                        }
                        Text(stamp(day(month(now,bar.index)),"MMM"))
                    }.frame(maxWidth:.infinity)
                }
            }.frame(height:54,alignment:.bottom)
        }.padding(8).background(Shell())
    }
    let pale=Color(red:0.75,green:0.87,blue:0.84)
    func legend(_ label:String,_ amount:Double?,_ color:Color)->some View{
        HStack(spacing:4){
            RoundedRectangle(cornerRadius:2).fill(color).frame(width:10,height:10)
            Text(label+" · "+(amount.map{num($0)+" "+unit} ?? "no coverage")).lineLimit(1).minimumScaleFactor(0.85)
        }
    }
    func column(_ amount:Double?,_ peak:Double,_ color:Color)->some View{
        Group{
            if let amount{
                RoundedRectangle(cornerRadius:2).fill(sheen([color,color.opacity(0.68)]))
                    .frame(height:max(2,36*amount/peak))
            }else{Text("–").foregroundStyle(color)}
        }.frame(width:16).help(amount.map{num($0)+" "+unit} ?? "No coverage")
    }
    var body:some View{
        VStack(spacing:8){
            HStack{Text("Meter Book").font(.system(size:24,weight:.bold,design:.serif));Spacer()
                if store.unsaved && !c.isPreview{Button("Unsaved · Retry"){store.save()}}
                else if b.home != nil{Text(reminder).bold()}
            }
            if b.home==nil || b.property != nil{
                Spacer()
                instrument
                Text(failed ? "Couldn’t open your book":loading ? "Opening your book":b.rename==true ? "Edit property":"Name your property").font(.title2.bold())
                if failed {Text("Your saved readings are untouched.");Button("Try again"){store.load()}}
                else if !loading{properties;Text("Keep electricity, gas and water readings together.\nTwo dates give you daily use and a monthly estimate.").multilineTextAlignment(.center)}
                Spacer()
            }else{
                if store.alertError && !c.isPreview {
                    Button("Check notification access · Retry reminders"){store.syncAlerts()}
                }
                properties
                HStack{ForEach(0..<3,id:\.self){i in
                    Button{reset();b.fuel=i}label:{Text(fuels[i]).frame(maxWidth:.infinity)}.buttonStyle(Key(active:b.fuel==i))
                }}
                instrument
                editor
                if message.isEmpty{chart}
                ScrollView{
                    LazyVStack(spacing:3){
                        if m.readings.isEmpty{Text("Start with the whole digits on your meter.")}
                        ForEach(m.readings.reversed()){e in
                            HStack{
                                Text(stamp(e.when));Spacer()
                                Text(String(e.value)+" "+unit+(e.roll==nil ? "":" · rollover")).monospacedDigit()
                                Button("Edit"){reset();b.editing=e.id;b.draft=String(e.value);b.when=e.when;b.rollover=e.roll != nil;b.digits=e.roll.map{String($0).count-1}}
                            }
                        }
                    }.padding(8)
                }.background(Shell())
            }
            if !message.isEmpty{Text(message).bold().padding(6).background(rust,in:RoundedRectangle(cornerRadius:5))}
        }.font(.system(size:12,weight:.medium)).foregroundStyle(cream).buttonStyle(Key()).padding(16).frame(width:c.size.width,height:c.size.height).background(Wood())
    }
}

struct MonthBar {
    let index:Int
    let current:Double?
    let previous:Double?
    init(index:Int,now:Date,meter:Meter){
        self.index=index
        current=meter.monthlyUsage(index,now:now)
        previous=meter.monthlyUsage(index,now:now,previousYear:true)
    }
}
