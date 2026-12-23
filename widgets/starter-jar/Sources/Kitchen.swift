import SwiftUI
import DockMagicKit

struct Glaze:ButtonStyle {
    var primary=false
    func makeBody(configuration:Configuration)->some View {
        configuration.label.font(.system(size:13,weight:.semibold,design:.rounded))
            .padding(.horizontal,10).frame(minHeight:30)
            .foregroundStyle(primary ? pine:oat)
            .background(RoundedRectangle(cornerRadius:9).fill((primary ? honey:sage.opacity(0.14)).gradient)
                .shadow(color:.black.opacity(0.23),radius:2,y:2))
            .opacity(configuration.isPressed ? 0.6:1)
    }
}
struct Kitchen:View {
    let c:PopupContext
    @ObservedObject var j=Journal.shared
    @State var now=Date()
    @State var tab="Feed"
    @State var deleting=false
    @State var message=""
    var f:Face {Face(j,c.isPreview,c.previewState,c.previewExample,now)}
    var b:Book {f.b}
    var mix:Mix {j.editing?.mix ?? b.draft ?? Mix()}
    var bake:Date {
        b.nextBake(at:now) ?? Calendar.current.nextDate(after:now.addingTimeInterval(Forecast(b.feeds,mix,before:now).duration ?? 0),matching:DateComponents(hour:8,minute:0),matchingPolicy:.nextTime) ?? now
    }
    var page:String {c.isPreview ? (c.previewExample=="History" ? "History":c.previewExample=="Plan" ? "Plan":"Feed"):tab}
    func field(_ name:String,_ path:WritableKeyPath<Mix,String>)->some View {
        VStack(alignment:.leading,spacing:4){
            Text(name).foregroundStyle(sage)
            TextField("",text:Binding(get:{mix[keyPath:path]},set:{v in
                var m=mix
                m[keyPath:path]=v
                if j.editing != nil {j.editing?.mix=m}
                else {var copy=b;copy.draft=m;j.update(copy)}
            })).textFieldStyle(.plain).font(.system(size:17,weight:.medium,design:.rounded))
            .padding(8).background(.black.opacity(0.23),in:RoundedRectangle(cornerRadius:8))
        }.frame(maxWidth:.infinity)
    }
    var recipe:some View {
        HStack{field("Starter",\.starter);field("Flour",\.flour);field("Water",\.water);field("Room °C",\.temp)}
    }
    func picker(_ name:String,_ date:Binding<Date>)->some View {
        DatePicker(name,selection:date,displayedComponents:[.date,.hourAndMinute])
            .datePickerStyle(.compact).tint(honey).padding(6)
            .background(sage.opacity(0.12),in:RoundedRectangle(cornerRadius:9))
    }
    func commit(_ feed:Feed) {
        var copy=b
        guard copy.put(feed,now:Date()) else {message="Check the mix and times. Use a unique feed time, then peak, then fall. No future entries.";return}
        j.update(copy)
        j.editing=nil
        message=""
        deleting=false
        tab="Feed"
        now=Date()
    }
    var hero:some View {
        HStack(spacing:16){
            LivingJar(face:f,preview:c.isPreview,popup:c).frame(width:117,height:148)
            VStack(alignment:.leading,spacing:7){
                if !f.state.isEmpty {
                    Text(f.state).font(.headline)
                    Text(f.state=="Loading" ? "Opening your feeding log":"Your saved log is protected.").foregroundStyle(sage)
                    if f.state != "Loading" {Button("Try again"){j.load()}}
                } else if let current=b.feeds.first {
                    Text(current.done ? f.result:f.value+" since feed").minimumScaleFactor(0.78).lineLimit(1).font(.system(size:24,weight:.bold,design:.rounded))
                    Text(current.done ? f.value+" since feed":b.due.map{ (f.late ? "Past peak · ":"Peak · ")+stamp($0)} ?? "Peak unknown").foregroundStyle(f.late ? coral:honey).font(.headline)
                    ScrollView(.horizontal,showsIndicators:false){Text(current.mix.label).fixedSize()}.fixedSize(horizontal:false,vertical:true)
                    if !current.done {Text(b.due==nil ? b.estimate.need:"Average of \(b.estimate.samples.count) similar peaks").foregroundStyle(sage)}
                    HStack {
                        if !current.done {Button("Peaked"){var copy=current;copy.peak=Date();commit(copy)}}
                        if current.fall==nil {Button("Fallen"){var copy=current;copy.fall=Date();commit(copy)}}
                    }
                } else {
                    Text(b.feeds.isEmpty ? "First feeding":"Ready to feed").font(.system(size:23,weight:.bold,design:.serif))
                    Text(b.feeds.isEmpty ? "Log the mix, then mark its peak. Two similar peaks unlock a prediction.":"See History to adjust times or mark a peaked batch as fallen.").foregroundStyle(sage).fixedSize(horizontal:false,vertical:true)
                }
            }
            Spacer(minLength:0)
        }.padding(10).background(.white.opacity(0.055),in:RoundedRectangle(cornerRadius:18))
    }
    var history:some View {
        ScrollView {
            if b.feeds.isEmpty {Text("Your first feeding will appear here.").padding()}
            ForEach(b.feeds){r in
                HStack{
                    VStack(alignment:.leading,spacing:4){
                        Text("Fed "+stamp(r.start)).bold()
                        Text(r.mix.label).foregroundStyle(sage)
                        if let p=r.peak {Text("Peaked "+stamp(p)+" · "+age(p.timeIntervalSince(r.start))).foregroundStyle(honey)}
                        if let d=r.fall {Text("Fallen "+stamp(d))}
                        if !r.done {Text(r.id==b.active?.id ? "Tracking":"No peak logged")}
                    }
                    Spacer()
                    if r.id==b.feeds.first?.id && r.peak != nil && r.fall==nil {
                        Button("Fallen"){var copy=r;copy.fall=Date();commit(copy)}
                    }
                    Button("Edit"){j.editing=r;deleting=false}
                }.padding(9).background(.white.opacity(0.06),in:RoundedRectangle(cornerRadius:10))
            }
        }
    }
    func moment(_ name:String,_ path:WritableKeyPath<Feed,Date?>,_ record:Feed)->some View {
        HStack{
            Toggle(name,isOn:Binding(get:{record[keyPath:path] != nil},set:{j.editing?[keyPath:path]=$0 ? Date():nil})).toggleStyle(.switch)
            if let d=record[keyPath:path] {
                picker("",Binding(get:{d},set:{j.editing?[keyPath:path]=$0})).labelsHidden()
            }
        }
    }
    func editor(_ r:Feed)->some View {
        VStack(alignment:.leading,spacing:12){
            HStack{LivingJar(face:f,preview:c.isPreview,popup:c).frame(width:48,height:60); Text("Edit feeding").font(.title2)}
            recipe
            picker("Fed",Binding(get:{r.start},set:{j.editing?.start=$0}))
            moment("Peaked",\.peak,r)
            moment("Fallen",\.fall,r)
            HStack {
                Button("Cancel"){j.editing=nil;deleting=false;message=""}
                Spacer()
                if deleting {
                    Button("Confirm deletion"){var copy=b;copy.feeds.removeAll{$0.id==r.id};j.update(copy);j.editing=nil;deleting=false;message=""}
                } else {
                    Button("Delete"){deleting=true}
                    Button("Save"){commit(r)}.buttonStyle(Glaze(primary:true))
                }
            }
        }
    }
    var body:some View {
        VStack(alignment:.leading,spacing:12){
            HStack{
                Text("Starter Jar").font(.system(size:27,weight:.bold,design:.serif))
                Spacer()
                if f.state.isEmpty {
                    Button(b.alert==true ? "Peak alert on":"Peak alert off",systemImage:b.alert==true ? "bell.fill":"bell.slash"){
                        var copy=b;copy.alert = !(copy.alert ?? false);j.update(copy)
                    }
                }
            }
            if let r=j.editing {editor(r)}
            else {
                hero
                if f.state.isEmpty && b.alert==true {
                    Text(b.alertLine(at:now,scheduled:c.isPreview ? b.due:j.scheduled))
                        .font(.system(size:12,weight:.medium)).foregroundStyle(honey).lineLimit(1).minimumScaleFactor(0.86)
                }
                if f.state.isEmpty {
                    HStack{
                        ForEach(["Feed","Plan","History"],id:\.self){name in
                            Button{tab=name;message=""}label:{Text(name).frame(maxWidth:.infinity)}.buttonStyle(Glaze(primary:page==name))
                        }
                    }
                    if page=="History" {history}
                    else {
                        recipe
                        if mix.normalized==nil {Text("Use 0.001–1,000,000 parts and −20 to 60°C.").foregroundStyle(coral)}
                        else if page=="Plan" {
                            picker("Bake",Binding(get:{bake},set:{var copy=b;copy.bake=$0;j.update(copy)}))
                            let prediction=Forecast(b.feeds,mix,before:now)
                            if let d=prediction.plan(bake) {
                                Text("Feed "+stamp(d)+(d<now ? " · Choose a later bake":"")).minimumScaleFactor(0.8).font(.headline).foregroundStyle(honey)
                            } else {Text(prediction.need).foregroundStyle(honey)}
                        } else {
                            Button{commit(Feed(mix:mix,start:Date()))}label:{Text(b.active==nil ? "Log feeding now":"Start new feeding now").frame(maxWidth:.infinity)}.buttonStyle(Glaze(primary:true))
                            Text("Edit times in History. A new feed ends tracking for the previous mix.").foregroundStyle(sage).fixedSize(horizontal:false,vertical:true)
                        }
                        Text("Matches use ±10% flour and water per part starter and ±2°C. Jar height illustrates elapsed time.").foregroundStyle(sage).font(.system(size:12)).fixedSize(horizontal:false,vertical:true)
                    }
                } else {
                    Text("Your feeding journal").font(.title2)
                    Text("Ratios, temperatures and peak times stay on this Mac.").foregroundStyle(sage)
                }
            }
            if !message.isEmpty {Text(message).foregroundStyle(coral)}
            if !j.warning.isEmpty {Button(j.warning){j.update(b)}}
            Spacer(minLength:0)
        }.font(.system(size:13)).buttonStyle(Glaze()).tint(honey).foregroundStyle(oat)
        .padding(18).frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.topLeading)
        .background(LinearGradient(colors:[Color(red:0.11,green:0.26,blue:0.25),pine,.black.opacity(0.4)],startPoint:.topLeading,endPoint:.bottomTrailing).background(pine))
        .environment(\.locale,Locale(identifier:"en_GB")).preferredColorScheme(.dark)
        .minuteClock({now=Date()},!c.isPreview && (!b.feeds.isEmpty || page=="Plan"),b.due)
    }
}
