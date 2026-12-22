import DockMagicKit
import SwiftUI

struct Sheet:View {
    let c:PopupContext
    @ObservedObject var roll=Roll.shared
    @State private var date:Date?
    @State private var fraction:Double?
    @State private var editing=false
    private var zone:String {
        get {roll.data.draftZone ?? TimeZone.current.identifier}
        nonmutating set {roll.data.draftZone=newValue}
    }
    var holes:some View {
        HStack(spacing:0){
            ForEach(0..<20,id:\.self){_ in
                RoundedRectangle(cornerRadius:2).fill(paper.opacity(0.62)).frame(width:12,height:8).frame(maxWidth:.infinity)
            }
        }
    }
    func select(_ place:Place){
        roll.data.place=place; date=nil; fraction=nil; editing=false
    }
    var coordinates:some View {
        let lat=Place.parse(roll.data.latitude,90), lon=Place.parse(roll.data.longitude,180)
        return VStack(alignment:.leading,spacing:14){
            Text("Coordinates").font(.title2.bold())
            Text("Use decimal degrees. West and south are negative.")
            HStack{
                TextField("Latitude",text:$roll.data.latitude)
                TextField("Longitude",text:$roll.data.longitude)
            }
            Text("Latitude ±90°     Longitude ±180°").foregroundStyle(amber)
            HStack{
                Menu("Time zone"){
                    Button("Mac time"){zone=TimeZone.current.identifier}
                    ForEach(Place.cities,id:\.name){city in Button(city.name){zone=city.zone}}
                    Menu("UTC offset"){
                        ForEach(-12...14,id:\.self){ offset in
                            Button("UTC "+String(format:"%+d",offset)){zone=TimeZone(secondsFromGMT:offset*3600)!.identifier}
                        }
                    }
                }.frame(width:125)
                Text(zone.replacingOccurrences(of:"_",with:" ")).lineLimit(1).minimumScaleFactor(0.8)
            }
            HStack{
                Button("Cancel"){editing=false}
                Spacer()
                Button("Use coordinates"){
                    if let lat,let lon {select(Place("Coordinates",lat,lon,zone))}
                }.disabled(lat==nil || lon==nil).keyboardShortcut(.defaultAction)
            }
        }.padding(22).frame(width:416).background(blackFilm,in:RoundedRectangle(cornerRadius:12)).overlay(RoundedRectangle(cornerRadius:12).stroke(amber.opacity(0.5)))
    }
    func windows(_ ranges:[DateInterval],_ p:Place,_ day:SolarDay)->String {
        ranges.map{p.stamp($0.start.addingTimeInterval(30))+"–"+($0.end==day.end ? "24:00":p.stamp($0.end.addingTimeInterval(30)))}.joined(separator:"   ")
    }
    func row(_ title:String,_ value:String,_ color:Color)->some View {
        HStack {
            Text(title).foregroundStyle(color)
            Spacer()
            Text(value.isEmpty ? "None today":value).font(.system(size:15,weight:.semibold,design:.monospaced)).minimumScaleFactor(0.8)
        }.lineLimit(1).frame(height:24)
    }
    func reminder(_ day:SolarDay,_ now:Date,_ p:Place)->some View {
        let active=(roll.data.alarm ?? .distantPast)>now
        let targets=day.starts.filter{$0.timeIntervalSince(now)>900 && $0.timeIntervalSince(now)<=2592900}
        return HStack{
            Image(systemName:active ? "bell.fill":"bell").foregroundStyle(amber)
            if active {
                Text(roll.data.label).lineLimit(1)
                Spacer()
                Button("Cancel reminder"){roll.remind(nil,p)}
            } else {
                Text(targets.isEmpty ? "Choose a start 15 min to 30 days ahead":"Remind me 15 min before")
                Spacer()
                ForEach(targets,id:\.self){t in
                    Button(p.stamp(t.addingTimeInterval(30))){roll.remind(t,p)}
                }
            }
        }.disabled(roll.busy).frame(height:28)
    }
    func content(_ now:Date,_ p:Place)->some View {
        let day=SolarDay(p,date ?? now)
        let length=day.end.timeIntervalSince(day.start)
        let moment=day.start.addingTimeInterval(min(length-60,max(0,((fraction ?? now.timeIntervalSince(day.start)/length)*length/60).rounded(.down)*60)))
        let altitude=p.altitude(moment)
        let phase=altitude < -6 ? "Night":altitude < -4 ? "Blue hour":altitude < 6 ? "Golden hour":"Daylight"
        return VStack(spacing:9){
            HStack{
                Text("Daylight Arc").font(.system(size:25,weight:.bold,design:.serif))
                Spacer()
                Menu(p.name){
                    ForEach(Place.cities.sorted{$0.name<$1.name},id:\.name){city in
                        Button(city.name){select(city)}
                    }
                    Button("Enter coordinates…"){editing=true}
                }.frame(width:164)
                Button {editing=true} label:{Image(systemName:"scope")}.accessibilityLabel("Enter coordinates")
            }
            HStack{
                DatePicker("Date",selection:Binding(get:{date ?? now},set:{
                    date=$0
                    if fraction==nil {fraction=now.timeIntervalSince(p.calendar.startOfDay(for:now))/(p.calendar.dateInterval(of:.day,for:now)?.duration ?? 86400)}
                }),displayedComponents:.date).fixedSize()
                Spacer()
                Text(p.stamp(moment,"EEEE · XXXXX").replacingOccurrences(of:"Z",with:"UTC")).foregroundStyle(paper.opacity(0.8))
                Button("Now"){date=nil;fraction=nil}
            }
            holes.padding(.top,4)
            Landscape(place:p,day:day,time:moment).frame(height:202)
                .contentShape(Rectangle())
                .gesture(DragGesture(minimumDistance:0).onChanged{v in
                    if date==nil {date=now}
                    fraction=min(1,max(0,Double(v.location.x-16)/422))
                })
            holes
            HStack{
                Text(p.stamp(moment)).font(.system(size:23,weight:.bold,design:.monospaced))
                Text(phase).foregroundStyle(amber)
                Spacer()
                Text("Drag across the sky").font(.system(size:12,design:.monospaced))
            }
            HStack{
                Text("Sunrise").foregroundStyle(amber)
                Text(day.rise.map{p.stamp($0.addingTimeInterval(30))} ?? "None")
                Spacer()
                Text("Sunset").foregroundStyle(amber)
                Text(day.set.map{p.stamp($0.addingTimeInterval(30))} ?? "None")
            }.font(.system(size:16,weight:.semibold,design:.monospaced))
            row("Golden hour",windows(day.gold,p,day),amber)
            row("Blue hour",windows(day.blue,p,day),Color(ink:0xa6caff))
            Divider()
            reminder(day,now,p)
            Text(roll.message.isEmpty ? "GOLD  −4° to +6°     /     BLUE  −6° to −4°":roll.message)
                .font(.system(size:11,design:.monospaced)).foregroundStyle(roll.message.isEmpty ? paper.opacity(0.72):amber)
        }.environment(\.timeZone,p.calendar.timeZone).environment(\.locale,Locale(identifier:"en_GB"))
    }
    var body:some View {
        TimelineView(.periodic(from:.now,by:60)){tick in
            ZStack {
                content(c.isPreview ? sampleTime.addingTimeInterval(c.previewExample=="Night" ? 25200:0):tick.date,c.isPreview ? Place.cities[0]:roll.data.place).disabled(editing || (!roll.ready && !c.isPreview))
                if c.previewState == .loading || (!roll.ready && !c.isPreview) {Color.black.opacity(0.85); Label("Loading daylight settings",systemImage:"sun.horizon").padding().background(blackFilm)}
                if editing || c.previewExample=="Coordinates" {Color.black.opacity(0.7);coordinates}
            }.padding(16).frame(width:486,height:586).background(blackFilm)
                .foregroundStyle(paper).font(.system(size:14,weight:.medium)).preferredColorScheme(.dark)
        }
    }
}
