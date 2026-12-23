import SwiftUI
import DockMagicKit

struct Key:ButtonStyle {
    var dark = false
    func makeBody(configuration:Configuration)->some View {
        configuration.label.font(.system(size:13,weight:.bold)).lineLimit(1)
            .padding(.horizontal,10).frame(height:30)
            .foregroundStyle(dark ? gold : ink)
            .background {
                RoundedRectangle(cornerRadius:5).fill(dark ? ink : paper)
                    .shadow(color:ink,radius:0,y:configuration.isPressed ? 0 : 2)
            }
            .overlay(RoundedRectangle(cornerRadius:5).stroke(ink,lineWidth:1))
            .offset(y:configuration.isPressed ? 2 : 0)
    }
}
struct Panel:View {
    let c:PopupContext
    @ObservedObject var store = Store.shared
    @State private var reading = minute(Date())
    @State private var graphHover = false
    @State private var picking = ""
    @State private var target:Date?
    @State private var horizon:Date?
    @State private var removing = false
    @State private var validation = ""
    var shelf:Shelf {c.isPreview ? example(c.previewState,c.previewExample) : store.shelf}
    var status:String {c.isPreview ? face(c.previewState) : store.status}
    var body:some View {
        let shelf = self.shelf
        VStack(spacing:11){
            HStack(spacing:12){
                Screw()
                Text("Isotope Shelf").font(.system(size:24,weight:.black)).tracking(-0.6)
                Spacer()
                if !store.error.isEmpty && !c.isPreview {Button(store.error){store.save(store.shelf)}}
                else {Text("DECAY   /   %").tracking(1.4).bold()}
                Screw()
            }
            Rectangle().frame(height:2)
            if !picking.isEmpty || c.previewExample == "Calendar" {
                Dial(title:picking == "Read" ? "Reading time" : "Reference time",initial:picking == "Read" ? target ?? Date() : shelf.draft?.reference ?? Date(),future:picking == "Read"){date in
                    if let date {
                        if picking == "Read" {target = date; horizon = date}
                        else {store.change{$0.draft?.reference = date}}
                    }
                    picking = ""
                }
            } else if let draft = shelf.draft {editor(draft)}
            else if let item = shelf.current {
                HStack {
                    ScrollView(.horizontal,showsIndicators:false){
                        HStack {
                            ForEach(shelf.items){sample in
                                Button {store.change{$0.selected = sample.id}; reset()} label:{
                                    Text((sample.id == item.id ? "●  " : "")+sample.name+" · "+sample.label).frame(maxWidth:175).help(sample.name+" · "+sample.label)
                                }.buttonStyle(Key(dark:item.id == sample.id))
                            }
                        }.padding(3)
                    }.frame(height:40)
                    Button("Add sample"){start(Sample())}
                }
                readout(item,c.isPreview ? demoDate : reading)
                    .background {
                        if !c.isPreview {
                            DMAnimation(c, fps: 1) { _ in
                                MinutePulse(reading: $reading, now: minute(Date()))
                            }
                        }
                    }
                HStack {
                    if removing {
                        Text("Remove this sample?").bold()
                        Spacer()
                        Button("Cancel"){removing = false}
                        Button("Remove"){store.change{$0.items.removeAll{$0.id == item.id}; $0.selected = nil};reset()}.buttonStyle(Key(dark:true))
                    } else {
                        Button("Edit"){start(item)}
                        Button("Remove"){removing = true}
                        Spacer()
                        Button("Now"){reset()}
                        Button("Pick date & time"){picking = "Read"}.buttonStyle(Key(dark:true))
                    }
                }
            } else {
                VStack(spacing:16){
                    Spacer(minLength:0)
                    Trace(elapsed:0,span:4,preview:c.isPreview,idle:true).frame(height:168)
                    Text(status.isEmpty ? "Your shelf is empty" : status == "Loading" ? "Reading the shelf" : "Couldn’t read the shelf").font(.system(size:20,weight:.heavy))
                    Text(status.isEmpty ? "Add a sample to plot its remaining activity." : status == "Loading" ? "Checking locally saved samples." : "Saved data has been left untouched.")
                    if status.isEmpty {Button("Add sample"){start(Sample())}}
                    else if status != "Loading" {Button("Try again"){store.load()}}
                    Spacer(minLength:0)
                }.foregroundStyle(paper).padding(20).background(ink,in:RoundedRectangle(cornerRadius:12))
            }
            Spacer(minLength:0)
            HStack {Screw();Spacer();Text("Calculator only. Do not use for dosing or radiation safety decisions.").font(.system(size:12,weight:.semibold));Spacer();Screw()}
        }.padding(18).font(.system(size:13,weight:.medium)).foregroundStyle(ink)
        .buttonStyle(Key()).background(Casework(radius:16)).environment(\.locale,english)
    }
    func reset(){target = nil; horizon = nil; removing = false}
    func start(_ a:Sample){reset();validation = "";store.change{$0.draft = a}}
    func readout(_ a:Sample,_ now:Date)->some View {
        let e = max(0,now.timeIntervalSince(a.reference)/a.half)
        let span = min(lastDate.timeIntervalSince(a.reference)/a.half,max(4,e+2,(horizon ?? now).timeIntervalSince(a.reference)/a.half))
        let d = max(now,target ?? now)
        let x = max(0,d.timeIntervalSince(a.reference)/a.half/span)
        return VStack(spacing:10){
            HStack {
                Text(a.label+"   /   "+a.period.0+" "+a.period.1+" half-life").lineLimit(1)
                Spacer()
                Text(a.activity(a.reference)+" at start").fixedSize()
            }
            VStack(spacing:8){
                HStack {
                    Circle().fill(orange).frame(width:11,height:11)
                    Text("NOW   "+percent(a.fraction(now))+" left").bold()
                    Spacer()
                    if span >= 1 {
                        Text("┊ Half-life").foregroundStyle(markerColor).bold()
                        Spacer()
                    }
                    Text(a.activity(now)).monospacedDigit()
                }
                Trace(elapsed:e,span:span,cursor:x,preview:c.isPreview,halfSeconds:a.half,hovered:graphHover)
                    .id(a.id).frame(height:156)
                    .overlay(GeometryReader {geo in
                        Color.clear.contentShape(Rectangle()).gesture(DragGesture(minimumDistance:0).onChanged {v in
                            let u = max(0,min(1,PlotScale.position(v.location.x,width:geo.size.width)))
                            let instant = a.reference.addingTimeInterval(u*span*a.half)
                            target = min(lastDate,max(now,a.half < 600 ? instant : minute(instant)))
                        })
                    })
                    .onHover { graphHover = $0 }
                HStack {Text(dayText(a.reference)); Spacer(); Text(dayText(min(lastDate,a.reference.addingTimeInterval(span*a.half))))}
                    .font(.system(size:11,weight:.medium,design:.monospaced))
                Divider().overlay(paper.opacity(0.4))
                HStack {
                    VStack(alignment:.leading,spacing:4){
                        Text(d > now ? "CURSOR" : "DRAG TO READ").tracking(1).foregroundStyle(gold)
                        Text(dayText(d)).monospacedDigit()
                    }
                    Spacer()
                    VStack(alignment:.trailing){
                        Text(percent(a.fraction(d))+" left").font(.system(size:22,weight:.heavy)).foregroundStyle(gold)
                        Text(a.activity(d)).monospacedDigit()
                    }
                }
            }.padding(14).foregroundStyle(paper).background(ink,in:RoundedRectangle(cornerRadius:10))
        }
    }
    func binding(_ path:WritableKeyPath<Sample,String>)->Binding<String>{
        Binding(get:{shelf.draft?[keyPath:path] ?? ""},set:{v in validation = "";store.change{$0.draft?[keyPath:path] = v}})
    }
    func field(_ title:String,_ path:WritableKeyPath<Sample,String>)->some View {
        TextField("",text:binding(path),prompt:Text(title).foregroundColor(paper.opacity(0.7)))
            .textFieldStyle(.plain).padding(10).foregroundStyle(paper).tint(gold).background(ink,in:RoundedRectangle(cornerRadius:5))
            .accessibilityLabel(title)
    }
    func choices(_ list:[String],_ path:WritableKeyPath<Sample,String>)->some View {
        HStack(spacing:4){
            ForEach(list,id:\.self){v in
                Button {binding(path).wrappedValue = v} label:{
                    Text(v).font(.system(size:12,weight:.bold)).padding(.horizontal,6).frame(height:28)
                        .foregroundStyle(binding(path).wrappedValue == v ? gold : ink)
                        .background(binding(path).wrappedValue == v ? ink : paper,in:RoundedRectangle(cornerRadius:4))
                }.buttonStyle(.plain)
            }
        }
    }
    func editor(_ a:Sample)->some View {
        VStack(alignment:.leading,spacing:11){
            Text(shelf.items.contains{$0.id == a.id} ? "EDIT SAMPLE" : "NEW SAMPLE").tracking(1.5).bold()
            field("Sample name",\.name)
            choices(presets,\.isotope)
            if a.isotope == "Custom" {
                HStack {field("Isotope",\.custom); field("Half-life",\.life)}
                choices(durations,\.scale)
            } else {Text("Half-life   "+a.period.0+" "+a.period.1).bold()}
            field("Starting activity",\.amount)
            choices(units,\.unit)
            HStack {Text("Reference time").bold();Spacer();Button(dayText(a.reference)){picking = "Reference"}}
            Text(validation.isEmpty ? "Local time, 24-hour clock. One year equals 365.25 days." : validation).bold()
            Spacer(minLength:0)
            HStack {
                Button("Cancel"){store.change{$0.draft = nil}}
                Spacer()
                Button("Save sample"){
                    var s = a
                    s.name = clean(a.name)
                    s.amount = clean(a.amount).replacingOccurrences(of:",",with:".")
                    s.life = clean(a.life).replacingOccurrences(of:",",with:".")
                    if let error = s.issue(Date()){validation = error}
                    else {store.change{$0.commit(s)}}
                }.buttonStyle(Key(dark:true))
            }
        }
    }
}

struct Dial:View {
    let title:String
    let future:Bool
    let done:(Date?)->Void
    @State private var date:Date
    @State private var year:String
    @State private var clock:String
    init(title:String,initial:Date,future:Bool,done:@escaping (Date?)->Void) {
        self.title = title
        self.future = future
        self.done = done
        _date = State(initialValue:initial)
        _year = State(initialValue:String(format:"%04d",calendar.component(.year,from:initial)))
        _clock = State(initialValue:DialInput.clock(initial))
    }
    func step(_ component:Calendar.Component,_ n:Int){
        if let d = calendar.date(byAdding:component,value:n,to:date),calendar.component(.era,from:d) == 1,
           calendar.component(.year,from:d) <= 9999 {
            date = d
            year = String(format:"%04d",calendar.component(.year,from:d))
        }
    }
    var days:some View {
        let first = calendar.dateInterval(of:.month,for:date)?.start ?? date
        let skip = calendar.component(.weekday,from:first)-1
        let count = calendar.range(of:.day,in:.month,for:date)?.count ?? 28
        return VStack(spacing:8){
            HStack {
                Button("‹"){step(.month,-1)}
                Text(date.formatted(.dateTime.locale(english).month(.wide).year())).bold().frame(maxWidth:.infinity)
                Button("›"){step(.month,1)}
            }
            LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:2),count:7),spacing:3){
                ForEach(["Su","Mo","Tu","We","Th","Fr","Sa"],id:\.self){Text($0).foregroundStyle(gold)}
                ForEach(0..<42,id:\.self){i in
                    let n = i-skip+1
                    let marked = n == calendar.component(.day,from:date)
                    if n > 0 && n <= count {
                        Button {step(.day,n-calendar.component(.day,from:date))} label:{
                            Text(String(n)).frame(width:30,height:23).foregroundStyle(marked ? ink : paper).background(marked ? gold : .clear,in:Capsule())
                        }.buttonStyle(.plain)
                    } else {Color.clear.frame(height:23)}
                }
            }
        }
    }
    func entry(_ label:String,_ value:Binding<String>)->some View {
        VStack(spacing:6){
            Text(label).font(.system(size:12,weight:.bold))
            TextField(label,text:value).textFieldStyle(.plain)
                .multilineTextAlignment(.center)
                .font(.system(size:23,weight:.bold,design:.monospaced))
                .foregroundStyle(ink).tint(ink)
                .frame(width:118,height:40)
                .background(paper,in:RoundedRectangle(cornerRadius:5))
                .overlay(RoundedRectangle(cornerRadius:5).strokeBorder(gold,lineWidth:1.5))
        }
    }
    var body:some View {
        let selected = DialInput.time(clock,on:date)
        let validYear = DialInput.year(year) == calendar.component(.year,from:date)
        Text(title).font(.headline)
        VStack(spacing:18){
            HStack(spacing:28){
                days.frame(width:260)
                VStack(spacing:22){
                    entry("Year",$year)
                        .onChange(of:year){_,new in
                            if let y = DialInput.year(new) {step(.year,y-calendar.component(.year,from:date))}
                        }
                    entry("Time (HH:mm)",$clock)
                }
            }
            if !validYear {
                Text("Enter a four-digit year from 0001 to 9999.").foregroundStyle(gold)
            } else if let selected {
                Text(dayText(selected)).font(.system(size:17,weight:.bold,design:.monospaced)).foregroundStyle(gold)
            } else {
                Text("Enter a valid local time from 00:00 to 23:59.").foregroundStyle(gold)
            }
        }.padding(15).frame(maxWidth:.infinity,maxHeight:.infinity).background(ink,in:RoundedRectangle(cornerRadius:10)).foregroundStyle(paper)
        HStack {
            Button("Cancel"){done(nil)}
            Button("Today"){
                date = minute(Date())
                year = String(calendar.component(.year,from:date))
                clock = DialInput.clock(date)
            }
            Spacer()
            if validYear,let selected {
                if selected > lastDate || selected.timeIntervalSince1970 < -62135510400 {
                    Text("Outside the supported date range.")
                } else if future ? selected >= minute(Date()) : selected <= Date() {
                    Button("Set time"){done(selected)}.buttonStyle(Key(dark:true)).keyboardShortcut(.defaultAction)
                } else {Text("Select a "+(future ? "future" : "past")+" time.")}
            }
        }
    }
}
