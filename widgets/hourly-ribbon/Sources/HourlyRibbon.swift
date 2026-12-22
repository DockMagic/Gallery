import DockMagicKit
import SwiftUI

struct HourlyRibbon: DockWidget {
    let id = "hourly-ribbon"
    let name = "Hourly Ribbon"
    let symbol = "thermometer.medium"
    var tileWidth: TileWidth { .wide }
    var tileChrome: TileChrome { .fullBleed }
    var handlesGlyphTier: Bool { true }
    var refreshInterval: TimeInterval? { 1800 }
    var popupSizing: PopupSizing {
        let s = CGSize(width:458,height:412)
        return PopupSizing(preferred:s,min:s,max:s)
    }
    var previewStates: [PreviewState] { [.empty,.loading,.failed] }
    var previewExamples: [String] { ["Fahrenheit","City search"] }
    func tile(_ c: TileContext) -> some View { RibbonTile(c:c) }
    func popup(_ c: PopupContext) -> some View { Panel(c:c) }
}

struct RibbonTile: View {
    let c: TileContext
    @ObservedObject var model = Weather.shared
    var body: some View {
        let h = c.size.height
        let preview = c.isPreview
        let forecast = preview ? ([.empty,.loading,.failed].contains(c.previewState) ? nil : Forecast.example) : model.prefs.forecast
        let f = preview ? c.previewExample == "Fahrenheit" : model.prefs.fahrenheit
        let failed = preview ? c.previewState == .failed : !model.failure.isEmpty
        let shape = RoundedRectangle(cornerRadius:h*0.24,style:.continuous)
        ZStack {
            shape.fill(c.isPressed ? Color(red:1,green:0.79,blue:0.74) : cream)
            if preview ? c.previewState == .empty : model.prefs.city == nil {
                let glyph = c.tier == .glyph
                VStack(spacing:0) {
                    if !glyph {
                        Text("Set city")
                            .font(.system(size:min(h*0.38,c.size.width*0.245),weight:.bold,design:.rounded))
                            .lineLimit(1).minimumScaleFactor(0.85)
                            .frame(height:h*0.53)
                    }
                    Silk(rows:[0,3,5,7,9,11,12].map { Forecast.example.hours[$0] })
                        .frame(height:h*(glyph ? 0.84 : 0.42))
                }.tileValue("Set city")
            } else if let forecast {
                TimelineView(.periodic(from:.now,by:60)) { tick in
                    let stale = !preview && (failed || tick.date.timeIntervalSince(forecast.saved)>2400)
                    let value = degrees(forecast.hours[0].temp,f)
                    VStack(spacing:0) {
                        Text((stale ? "~" : "")+value)
                            .font(.system(size:h*0.55,weight:.bold,design:.rounded))
                            .minimumScaleFactor(0.46).lineLimit(1)
                            .padding(.horizontal,4)
                            .frame(height:h*0.58)
                        Silk(rows:Array(forecast.hours.prefix(6))).frame(height:h*0.36)
                    }.tileValue((stale ? "Last reading " : "")+value+(f ? " Fahrenheit" : " Celsius"))
                }
            } else {
                Image(systemName:failed ? "exclamationmark.triangle.fill" : "ellipsis")
                    .font(.system(size:h*0.53,weight:.medium))
            }
            shape.strokeBorder(c.isPopupOpen ? rose : c.isHovered ? plum : Color.clear,lineWidth:2)
        }.foregroundStyle(ink).clipShape(shape).scaleEffect(c.isPressed ? 0.93 : 1)
        .dmRefresh { if !preview { await model.load() } }
    }
}

struct Panel: View {
    let c: PopupContext
    @ObservedObject var model = Weather.shared
    @State private var editing = false
    @State private var cursor = 0.0
    @State private var phase = 0.0
    @GestureState(resetTransaction: Transaction(animation:.easeOut(duration:0.42))) private var lift = 0.0
    @State private var interrupted = false
    @Environment(\.accessibilityReduceMotion) private var reduced
    var preview: Bool { c.isPreview }
    var f: Bool { preview ? c.previewExample == "Fahrenheit" : model.prefs.fahrenheit }
    var city: City? {
        preview ? (c.previewState == .empty ? nil : City(id:1,name:"Paris",latitude:48.85,longitude:2.35,admin1:nil,country:"France")) : model.prefs.city
    }
    var body: some View {
        let failed = preview ? c.previewState == .failed : !model.failure.isEmpty
        let forecast = preview ? (failed || c.previewState == .loading ? nil : Forecast.example) : model.prefs.forecast
        let search = editing || city == nil || c.previewExample == "City search"
        VStack(spacing:0) {
            HStack {
                if let city, !search {
                    Button { editing = true } label: {
                        HStack(spacing:7) {
                            Image(systemName:"magnifyingglass").foregroundStyle(rose)
                            Text(city.name).font(.system(size:20,weight:.semibold))
                            Text(city.country ?? "").foregroundStyle(plum)
                        }.lineLimit(1).frame(height:32)
                    }.help("Change city")
                } else {
                    Text("Hourly Ribbon").font(.system(size:21,weight:.semibold,design:.serif))
                }
                Spacer()
                HStack(spacing:0) {
                    ForEach([false,true],id:\.self) { unit in
                        Button { model.prefs.fahrenheit = unit } label: {
                            Text(unit ? "°F" : "°C").font(.system(size:14,weight:.semibold))
                                .frame(width:40,height:27).background(f == unit ? Color.white : .clear,in:Capsule())
                        }
                    }
                }.padding(3).background(plum.opacity(0.11),in:Capsule()).fixedSize()
            }
            if search {
                lookup
            } else if let forecast {
                TimelineView(.periodic(from:.now,by:60)) { tick in
                    details(forecast,now:tick.date)
                }
            } else {
                Spacer()
                Image(systemName:failed ? "wifi.slash" : "cloud.sun").font(.system(size:42)).foregroundStyle(rose)
                Text(failed ? (preview ? "Forecast unavailable" : model.failure) : "Fetching the forecast…").padding()
                if failed { retry }
                Spacer()
            }
        }.padding(20).frame(maxWidth:.infinity,maxHeight:.infinity)
        .buttonStyle(.plain).font(.system(size:13,design:.rounded))
        .foregroundStyle(ink).background(cream).environment(\.colorScheme,.light)
        .onAppear {
            cursor = f && preview ? 6 : 0
            editing = !model.prefs.query.isEmpty
        }
    }
    var retry: some View {
        Button { Task { await model.load() } } label: {
            Label("Retry",systemImage:"arrow.clockwise").frame(height:24)
        }.foregroundStyle(rose).disabled(model.busy)
    }
    func submit() {
        guard !model.searching else { return }
        Task { await model.search() }
    }
    var lookup: some View {
        let demo = c.previewExample == "City search" && city != nil
        let cities = demo ? [city!,City(id:2,name:"Paris",latitude:33,longitude:-95,admin1:"Texas",country:"United States")] : model.results
        return VStack(spacing:8) {
            HStack {
                TextField("City name",text:Binding(get:{demo ? "Paris" : model.prefs.query},set:{
                    model.prefs.query = String($0.prefix(100))
                    model.results = []
                    model.message = ""
                })).textFieldStyle(.plain).onSubmit { submit() }.padding(10).background(.white,in:RoundedRectangle(cornerRadius:10))
                Button("Search",action:submit).padding(9).background(Color.orange.opacity(0.18),in:Capsule()).disabled(model.searching)
                if city != nil {
                    Button("Cancel") { editing = false; model.prefs.query = ""; model.results = []; model.message = "" }
                }
            }
            if cities.isEmpty {
                Spacer()
                Image(systemName:"map").font(.system(size:36,weight:.light)).foregroundStyle(rose)
                Text(model.searching ? "Searching…" : model.message.isEmpty ? "Find a city to see its next 24 hours." : model.message)
                Text("Only the city you choose is used for weather.").font(.system(size:12)).foregroundStyle(plum)
                Spacer()
            } else {
                ForEach(cities) { place in
                    Button {
                        cursor = 0
                        editing = false
                        model.choose(place)
                    } label: {
                        HStack {
                            Text(place.name).bold()
                            Text(place.region).foregroundStyle(plum)
                            Spacer()
                            Image(systemName:"chevron.right")
                        }.lineLimit(1).frame(height:34).contentShape(Rectangle())
                    }
                }
                Spacer(minLength:0)
            }
            Text("City data · geonames.org").font(.system(size:11)).foregroundStyle(plum)
        }.padding(.top,16)
    }
    func metric(_ title:String,_ icon:String,_ value:String) -> some View {
        VStack(spacing:4) {
            Label(title,systemImage:icon).foregroundStyle(plum).font(.system(size:12))
            Text(value).font(.system(size:19,weight:.semibold,design:.rounded))
        }.frame(maxWidth:.infinity)
    }
    func details(_ fc:Forecast,now:Date) -> some View {
        let row = fc.hours[Int(cursor.rounded())]
        let old = !model.failure.isEmpty || now.timeIntervalSince(fc.saved)>2400
        return VStack(spacing:0) {
            HStack {
                Text(degrees(row.temp,f)).font(.system(size:54,weight:.medium,design:.serif))
                Spacer()
                VStack(alignment:.trailing,spacing:4) {
                    Text(cursor < 0.5 ? (old ? "Last reading" : "Now") : "Hourly forecast").bold().foregroundStyle(rose)
                    Text(row.label(fc.zone)).foregroundStyle(plum)
                }
            }.frame(height:74)
            GeometryReader { geo in
                Silk(rows:fc.hours,cursor:cursor,phase:phase,
                     lift:lift, skipOpening:preview || reduced || interrupted, reduced:reduced)
                    .contentShape(Rectangle())
                    .gesture(DragGesture(minimumDistance:0)
                    .updating($lift) { _, amount, transaction in
                        if amount == 0 && !reduced {
                            transaction.animation = .easeOut(duration:0.12)
                            amount = 1
                        }
                    }.onChanged { v in
                        interrupted = true
                        cursor = hourPosition(v.location.x,width:geo.size.width)
                    }.onEnded { v in
                        withAnimation(reduced ? nil : .easeOut(duration:0.12)) {
                            cursor = hourPosition(v.location.x,width:geo.size.width).rounded()
                        }
                    })
                    .accessibilityLabel("Forecast hour")
                    .accessibilityValue(row.label(fc.zone)+", "+degrees(row.temp,f))
                    .accessibilityAdjustableAction { d in cursor = min(24,max(0,cursor+(d == .increment ? 1 : -1))) }
            }.frame(height:126)
            .onAppear {
                interrupted = false
                phase = 0
                if !preview && !reduced { withAnimation(.easeInOut(duration:2.1)) { phase = 1 } }
            }
            GeometryReader { geo in
                ForEach(0..<5,id:\.self) { i in
                    Text(i == 0 ? (old ? "Past" : "Now") : fc.hours[i*6].label(fc.zone,format:"HH:mm"))
                        .position(x:18+(geo.size.width-36)*Double(i)/4,y:12)
                }
            }.font(.system(size:11,weight:.medium)).foregroundStyle(plum).frame(height:24)
            HStack(spacing:0) {
                metric("Feels like","thermometer.medium",row.feels.map{degrees($0,f)} ?? "—")
                Divider()
                metric("Wind","wind",row.wind.map{"\(Int($0.rounded())) km/h"} ?? "—")
                Divider()
                metric("Rain chance","drop",row.rain.map{"\($0)%"} ?? "—")
            }.frame(height:46).padding(.vertical,16)
            Divider()
            Group {
                HStack {
                    let mins = max(0,Int(now.timeIntervalSince(fc.saved)/60))
                    Text(old ? "\(model.failure.isEmpty ? "Saved" : model.failure) · \(mins)m ago" : "Drag to explore · 24 hours")
                    if old { retry }
                    Spacer()
                    Text("open-meteo.com · CC BY 4.0")
                }.font(.system(size:11)).foregroundStyle(plum)
            }.frame(height:32)
        }.monospacedDigit()
    }
}
