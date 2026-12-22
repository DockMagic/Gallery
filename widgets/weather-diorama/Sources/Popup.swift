import SwiftUI
import DockMagicKit

struct ForecastPopup:View {
    let c:PopupContext
    @ObservedObject private var model = IslandModel.shared
    @Environment(\.accessibilityReduceMotion) var reduce
    @State private var pickTown = false
    @State private var selected:Double?
    @FocusState private var typing:Bool
    var body:some View {
        TimelineView(.periodic(from:.now,by:60)) { tick in
            let f = Face.snapshot(model,c.isPreview,c.previewState,c.previewExample,tick.date)
            VStack(spacing:12) {
                header(f)
                if pickTown || f.saved.town == nil && !f.busy {
                    HStack(spacing:18) {
                        stage(f,.make(nil,turns:f.saved.angle),width:290,height:390)
                        search(f)
                    }
                } else if let sky = f.saved.forecast {
                    let stops = sky.stops()
                    let w = selected.flatMap{ t in stops.first{$0.time == t} } ?? sky.current
                    HStack(spacing:20) {
                        stage(f,sky.climate(w,f.saved.angle),width:354,height:276)
                        readings(w,sky)
                    }
                    Scrubber(sky:sky,stops:stops,shown:w,selected:$selected,stale:f.stale)
                } else {
                    HStack(spacing:22) {
                        stage(f,.zero,width:336,height:390)
                        VStack(alignment:.leading,spacing:10) {
                            Image(systemName:f.busy ? "cloud.sun.fill":"cloud.slash.fill").font(.soft(34)).foregroundStyle(pine)
                            Text(f.busy ? "Loading forecast" : (f.failure ?? "No forecast yet")).font(.soft(21,.bold))
                            Text(f.busy ? "Getting the local weather and the next seven days." : "Check your connection and network permissions, then try again.").foregroundStyle(muted).fixedSize(horizontal:false,vertical:true)
                            if !f.busy {
                                Button("Try again") { Task { await model.refresh() } }.buttonStyle(Pill())
                            }
                        }.frame(maxWidth:.infinity,alignment:.leading)
                    }
                }
            }
            .font(.soft(14)).foregroundStyle(ocean).buttonStyle(.plain).tint(pine)
            .padding(16).frame(width:c.size.width,height:c.size.height)
            .background(paper).environment(\.colorScheme,.light)
        }.task { if !c.isPreview { await model.start() } }
    }
    func header(_ f:Face) -> some View {
        HStack(spacing:9) {
            if let town = f.saved.town, !pickTown {
                Image(systemName:"mappin.and.ellipse").foregroundStyle(pine).font(.soft(19))
                VStack(alignment:.leading,spacing:1) {
                    Text(town.name).font(.soft(19,.bold))
                    if !town.region.isEmpty { Text(town.region).font(.soft(12)).foregroundStyle(muted) }
                }.lineLimit(1).help(town.name + " " + town.region)
                Spacer(minLength:0)
                if f.w != nil {
                    VStack(alignment:.trailing,spacing:1) {
                        if let error = f.failure { Text(error).foregroundStyle(ink(0x9c4629)) }
                        Text(f.busy ? "Refreshing…" : (f.stale ? "Saved • ":"")+f.saved.ageText(f.now))
                    }.font(.soft(12)).foregroundStyle(muted).fixedSize()
                    Button { Task { await model.refresh() } } label: {
                        Image(systemName:"arrow.clockwise").frame(width:24,height:26)
                    }.disabled(f.busy).accessibilityLabel("Refresh forecast")
                }
                Button("Change town") { pickTown = true; typing = true }.buttonStyle(Pill())
            } else {
                Text("Island Forecast").font(.soft(21,.bold))
                Spacer()
                if f.saved.town != nil {
                    Button("Back to forecast") { pickTown = false }.buttonStyle(Pill())
                }
            }
        }.frame(height:38)
    }
    func search(_ f:Face) -> some View {
        VStack(alignment:.leading,spacing:10) {
            Text("Choose a town").font(.soft(21,.bold))
            Text("The island follows its weather and local time.").foregroundStyle(muted).fixedSize(horizontal:false,vertical:true)
            HStack(spacing:6) {
                TextField("Town or city",text:$model.query)
                    .textFieldStyle(.plain).focused($typing).padding(9).background(.white,in:RoundedRectangle(cornerRadius:10))
                    .overlay(RoundedRectangle(cornerRadius:10).stroke(pine.opacity(0.35)))
                    .onSubmit { Task { await model.search() } }
                Button("Find") { Task { await model.search() } }.buttonStyle(Pill())
            }
            if !model.notice.isEmpty {
                Text(model.notice).foregroundStyle(muted).fixedSize(horizontal:false,vertical:true)
            }
            if model.results.isEmpty && !model.searching {
                Label("No device location needed",systemImage:"location.slash").font(.soft(12)).foregroundStyle(muted)
            }
            ScrollView {
                VStack(spacing:4) {
                    ForEach(model.results) { town in
                        Button {
                            selected = nil
                            model.choose(town)
                            pickTown = false
                        } label: {
                            HStack {
                                VStack(alignment:.leading,spacing:2) {
                                    Text(town.name).lineLimit(1)
                                    Text(town.region).font(.soft(12)).foregroundStyle(muted).lineLimit(2)
                                }
                                Spacer()
                                Image(systemName:"chevron.right")
                            }.padding(8).background(pine.opacity(0.07),in:RoundedRectangle(cornerRadius:10))
                        }.help(town.name+" "+town.region)
                    }
                }
            }
        }.padding(.top,12).frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.topLeading)
    }
    func stage(_ f:Face,_ s:Climate,width:Double,height:Double) -> some View {
        ZStack(alignment:.bottom) {
            LinearGradient(colors:s.sky,startPoint:.top,endPoint:.bottom)
            IslandArt(climate:s,popup:c).padding(.horizontal,6).padding(.bottom,10)
            HStack {
                rotate(-1)
                Spacer()
                rotate(1)
            }.padding(12)
        }.frame(width:width,height:height)
            .clipShape(RoundedRectangle(cornerRadius:21,style:.continuous))
            .animation(reduce ? nil:.easeInOut(duration:0.55),value:s)
    }
    func rotate(_ dir:Int) -> some View {
        Button { model.spin(dir) } label: {
            Image(systemName:dir<0 ? "rotate.left":"rotate.right").font(.soft(17,.bold))
                .frame(width:34,height:34).background(paper.opacity(0.95),in:Circle())
        }.accessibilityLabel(dir<0 ? "Rotate left":"Rotate right")
    }
    func readings(_ w:Weather,_ sky:Outlook) -> some View {
        VStack(alignment:.leading,spacing:0) {
            Text(sky.stamp(w.time,"EEE, MMM d   ·   h:mm a")).font(.soft(14,.bold)).foregroundStyle(pine)
            HStack(alignment:.firstTextBaseline,spacing:0) {
                Text(w.temp).font(.soft(56,.bold)).monospacedDigit()
                Text("C").font(.soft(29,.bold))
            }
            Text(w.label).font(.soft(20,.bold))
            Spacer()
            row("thermometer.medium","Feels like",w.apparent_temperature,"°")
            row("wind","Wind",w.wind_speed_10m," km/h")
            row("humidity","Humidity",w.relative_humidity_2m,"%")
            row("drop.fill","Precipitation",w.chance,"%")
        }.padding(.vertical,7).padding(.trailing,5).frame(maxWidth:.infinity).frame(height:276)
    }
    func row(_ symbol:String,_ title:String,_ value:Double?,_ unit:String) -> some View {
        HStack(spacing:7) {
            Image(systemName:symbol).frame(width:19).foregroundStyle(pine)
            Text(title).foregroundStyle(muted)
            Spacer()
            Text(value.map{String(Int($0.rounded()))+unit} ?? "—").font(.soft(15,.bold)).monospacedDigit()
        }.frame(height:32)
    }
}

struct Pill:ButtonStyle {
    func makeBody(configuration:Configuration) -> some View {
        configuration.label.font(.soft(13,.bold)).fixedSize().padding(.horizontal,14).frame(height:32)
            .foregroundStyle(Color.white).background(pine.opacity(configuration.isPressed ? 0.75:1),in:Capsule())
    }
}

struct Scrubber:View {
    let sky:Outlook
    let stops:[Weather]
    let shown:Weather
    @Binding var selected:Double?
    let stale:Bool
    static func index(_ x:Double,_ width:Double,_ count:Int)->Int {
        let f = (x-10)/max(1,width-20)
        return Int((max(0,min(1,f))*Double(max(0,count-1))).rounded())
    }
    var localCalendar:Calendar {
        var calendar = Calendar(identifier:.gregorian)
        calendar.timeZone = sky.zone
        return calendar
    }
    func choose(_ index:Int) {
        selected = index <= 0 ? nil:stops[min(stops.count-1,index)].time
    }
    var body:some View {
        let index = stops.firstIndex{$0.time == shown.time} ?? 0
        let slots = sky.daySlots(stops)
        let calendar = localCalendar
        let activeDay = calendar.startOfDay(for:Date(timeIntervalSince1970:shown.time))
        VStack(spacing:6) {
            HStack(spacing:10) {
                Button(stale ? "Start":"Now") { choose(0) }.foregroundStyle(pine).font(.soft(13,.bold))
                    .frame(minWidth:36,minHeight:24)
                GeometryReader { box in
                    let width = box.size.width
                    let x = (width-20)*Double(index)/Double(max(1,stops.count-1))
                    ZStack(alignment:.leading) {
                        Capsule().fill(ink(0xd5e2da)).frame(height:6)
                        Capsule().fill(pine).frame(width:x+10,height:6)
                        Circle().fill(paper).frame(width:19,height:19).overlay(Circle().strokeBorder(pine,lineWidth:4)).offset(x:x)
                    }.frame(height:26).frame(maxWidth:.infinity).contentShape(Rectangle())
                        .gesture(DragGesture(minimumDistance:0).onChanged { v in
                            choose(Self.index(v.location.x,width,stops.count))
                        })
                        .accessibilityElement().accessibilityLabel("Forecast hour")
                        .accessibilityValue(sky.stamp(shown.time,"EEEE h:mm a"))
                        .accessibilityAdjustableAction { change in choose(index+(change == .increment ? 1:-1)) }
                }.frame(height:26)
                Button("+7 days") { choose(stops.count-1) }.foregroundStyle(pine).font(.soft(13,.bold)).frame(minHeight:24)
            }
            HStack(spacing:6) {
                ForEach(0..<7,id:\.self) { day in
                    let slot = slots[day]
                    let w = stops[slot]
                    let active = calendar.isDate(Date(timeIntervalSince1970:w.time),inSameDayAs:activeDay)
                    Button { choose(slot) } label: {
                        VStack(spacing:3) {
                            Text(sky.stamp(w.time,"EEE d")).font(.soft(12,.bold))
                            Image(systemName:w.icon).font(.soft(17)).frame(height:22)
                                .foregroundStyle(active ? ink(0xffdf91):pine)
                            Text(w.temp).font(.soft(15,.bold)).monospacedDigit()
                        }.frame(maxWidth:.infinity).frame(height:72)
                            .foregroundStyle(active ? paper:ocean)
                            .background(active ? pine:ink(0xe8eee4),in:RoundedRectangle(cornerRadius:13))
                    }.help(sky.stamp(w.time,"EEEE h:mm a") + " · " + w.label)
                }
            }
        }.frame(height:110)
    }
}
