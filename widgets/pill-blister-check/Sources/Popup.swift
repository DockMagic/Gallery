import SwiftUI
import DockMagicKit

struct StripPopup:View {
    let c:PopupContext
    @ObservedObject var store = StripStore.shared
    @State var tab = "Strip"
    @State var selected = 0
    @State var deleting = ""
    var body:some View {
        TimelineView(.periodic(from:.now,by:60)){ t in
            let now = t.date
            let loading = c.isPreview ? c.previewState == .loading : !store.ready
            let l = c.isPreview ? (c.previewState == .empty || loading ? StripLog():.sample(now)):store.log
            let page = c.previewExample ?? tab
            VStack(spacing:12){
                HStack {
                    Image(systemName:"pills.fill").font(.title2)
                    Text("Pill Strip").font(.system(size:21,weight:.bold))
                    Spacer()
                    ForEach(["Strip","Month","Setup"],id:\.self){ s in
                        Button(s){tab = s; deleting = ""}
                            .padding(.horizontal,11).padding(.vertical,7)
                            .background(page == s ? Color.white:Color.clear,in:Capsule())
                            .foregroundStyle(page == s ? ink:.white)
                    }
                }.foregroundStyle(.white).padding(14).background(ink)
                Group {
                    if loading || (l.doses.isEmpty && page != "Setup") {
                        VStack(spacing:16){
                            HStack(spacing:10){ForEach(0..<3){i in Bubble(gold:i==1,size:56)}}
                            Text(loading ? (store.error.isEmpty ? "Loading your strip":store.error):"Start your daily strip").font(.title2.bold())
                            if !loading {
                                Text("Add up to four daily doses, each with its own time.")
                                Button("Add a supplement"){tab = "Setup"}.buttonStyle(TealButton())
                            } else if !store.error.isEmpty {
                                Button("Try again"){Task{await store.load()}}.buttonStyle(TealButton())
                            }
                        }.frame(maxHeight:.infinity)
                    } else if page == "Setup" { setup(l,now) }
                    else if page == "Month" { month(l,now) }
                    else { strip(l,now) }
                }.padding(.horizontal,16)
                if !store.error.isEmpty && store.ready {
                    Button(store.error + " · Retry save"){store.save()}.foregroundStyle(rust)
                }
            }.padding(.bottom,15).frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.top)
            .font(.system(size:13,weight:.semibold)).foregroundStyle(ink).buttonStyle(.plain)
            .background(Foil()).environment(\.locale,Locale(identifier:"en_US"))
        }
    }
    func strip(_ l:StripLog,_ now:Date)->some View {
        let d = day(now), rows = l.rows(d)
        let done = rows.filter{$0.taken.contains(d)}.count
        return VStack(spacing:8){
            HStack {
                Text("Today   \(done) of \(rows.count) taken").font(.system(size:18,weight:.bold))
                Spacer()
                Button("Add dose"){tab = "Setup"}.disabled(rows.count>=4)
            }.frame(height:28)
            HStack(spacing:0){
                Text("DAILY DOSES").tracking(1).frame(maxWidth:.infinity,alignment:.leading)
                ForEach(-3...3,id:\.self){ j in
                    let date = shifted(now,j)
                    VStack(spacing:1){
                        Text(j == 0 ? "Today":["Sun","Mon","Tue","Wed","Thu","Fri","Sat"][Calendar.current.component(.weekday,from:date)-1])
                        Text("\(day(date)%100)").font(.system(size:14,weight:.bold))
                    }.frame(width:43,height:36).background(j == 0 ? ink:.clear,in:RoundedRectangle(cornerRadius:8)).foregroundStyle(j == 0 ? .white:ink)
                }
            }.font(.system(size:11,weight:.bold))
            ForEach(Array(rows.enumerated()),id:\.element.id){ i,item in
                HStack(spacing:0){
                    VStack(alignment:.leading,spacing:2){
                        Text(item.name).font(.system(size:15,weight:.bold)).lineLimit(1).help(item.name)
                        Text(clock(item.time)).monospacedDigit()
                    }.frame(maxWidth:.infinity,alignment:.leading)
                    ForEach(-3...3,id:\.self){j in
                        let k = day(shifted(now,j))
                        let taken = item.taken.contains(k)
                        if k < item.start {Text("–").frame(width:43)}
                        else {
                            Button {store.tap(item.id,k)} label:{
                                Bubble(done:taken,gold:i%2==1,size:j==0 ? 37:32)
                                    .opacity(j>0 ? 0.46:1)
                                    .frame(width:43,height:44)
                            }.disabled(j>0).accessibilityLabel("\(item.name), \(k), \(taken ? "taken":"unlogged")")
                        }
                    }
                }.frame(maxHeight:53)
            }
            Spacer(minLength:0)
            Text(rows.isEmpty ? "Add a dose to start tracking.":"Press a bubble to log a dose. Press a check to undo.")
                .font(.system(size:12,weight:.medium))
        }
    }
    func month(_ l:StripLog,_ now:Date)->some View {
        VStack(spacing:9){
            HStack {Text("Last 30 days").font(.title3.bold());Spacer();Text("✓ Taken     × Missed     – No dose")}
            LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:5),count:6),spacing:5){
                ForEach(-29...0,id:\.self){ j in
                    let date = shifted(now,j), d = day(date)
                    let r = l.rows(d)
                    let missed = r.filter{!$0.taken.contains(d)}.count
                    Button{selected = j}label:{
                        HStack(spacing:4){
                            Text("\(d%100)").monospacedDigit()
                            Text(r.isEmpty ? "–":missed==0 ? "✓":j==0 ? "·":"×\(missed)")
                        }.frame(maxWidth:.infinity).frame(height:33)
                        .background(j==selected ? ink:.white.opacity(0.74),in:RoundedRectangle(cornerRadius:7))
                        .foregroundStyle(j==selected ? .white:missed>0 && j<0 ? rust:ink)
                    }
                }
            }
            let date = shifted(now,selected), d = day(date)
            Text(date,format:.dateTime.weekday(.wide).month().day()).font(.headline)
            let r = l.rows(d)
            if r.isEmpty {Text("No doses scheduled")}
            LazyVGrid(columns:[GridItem(.flexible()),GridItem(.flexible())]){
                ForEach(r){item in
                    let taken = item.taken.contains(d)
                    Button {store.tap(item.id,d)}label:{
                        HStack(spacing:4){
                            Text(clock(item.time));Text(item.name).lineLimit(1);Spacer()
                            Text(taken ? "Taken":selected==0 ? "Pending":"Missed").foregroundStyle(!taken && selected<0 ? rust:ink)
                        }.font(.system(size:12,weight:.semibold)).frame(height:22)
                    }.help("Toggle \(item.name)")
                }
            }
            Spacer(minLength:0)
        }
    }
    func setup(_ l:StripLog,_ now:Date)->some View {
        let rows = l.rows(day(now))
        return VStack(spacing:10){
            HStack{Text("Daily doses   \(rows.count)/4").font(.title3.bold());Spacer();Text("Daily reminders")}
            ForEach(rows){item in
                HStack {
                    Text(item.name).lineLimit(1).help(item.name)
                    Spacer()
                    Text(clock(item.time)).monospacedDigit()
                    if deleting == item.id {
                        Button("Cancel"){deleting = ""}
                        Button("Remove"){ Task{await store.change(item,remove:true); deleting = ""} }.foregroundStyle(rust)
                    } else {
                        Toggle(item.alert ? "On":"Off",isOn:Binding(get:{item.alert},set:{_ in Task{await store.change(item)}})).toggleStyle(.switch)
                        Button{deleting = item.id}label:{Image(systemName:"trash").frame(width:24,height:24)}.accessibilityLabel("Remove dose")
                    }
                }.disabled(store.busy).padding(.horizontal,10).frame(height:39).background(.white.opacity(0.7),in:RoundedRectangle(cornerRadius:9))
            }
            if rows.count<4 {
                HStack{
                    TextField("Supplement name",text:Binding(get:{store.log.draft},set:{store.log.draft = String($0.prefix(28));store.save()}))
                    TextField("08:00",text:Binding(get:{store.log.time},set:{store.log.time = String($0.prefix(5));store.save()})).frame(width:66)
                    Button("Add"){store.log.add(day(.now));store.save()}.buttonStyle(TealButton()).disabled(!l.valid).opacity(l.valid ? 1:0.6)
                }.textFieldStyle(.roundedBorder).environment(\.colorScheme,.light)
                Text("Use 24-hour time, such as 08:30 or 19:00.")
            }
            Spacer(minLength:0)
            Text("Reminders repeat daily, even after logging. Removing a dose ends tracking today and keeps earlier days.")
                .font(.system(size:12,weight:.medium)).multilineTextAlignment(.center).fixedSize(horizontal:false,vertical:true)
        }
    }
}
struct TealButton:ButtonStyle {
    func makeBody(configuration:Configuration)->some View {
        configuration.label.padding(.horizontal,14).padding(.vertical,8).foregroundStyle(.white).background(configuration.isPressed ? sea:ink,in:Capsule())
    }
}
