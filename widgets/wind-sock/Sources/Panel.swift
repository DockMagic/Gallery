import SwiftUI
import DockMagicKit

struct Bearing:View {
    let now:Report.Now
    var body:some View {
        ZStack {
            Circle().fill(paper.opacity(0.055))
            ForEach(0..<48,id:\.self) { i in
                Rectangle().fill(i%3 == 0 ? paper : mist.opacity(0.5))
                    .frame(width:i%3 == 0 ? 2 : 1,height:i%3 == 0 ? 7 : 3)
                    .offset(y:-55).rotationEffect(.degrees(Double(i)*7.5))
            }
            ForEach(0..<4,id:\.self) { i in
                Text(["N","E","S","W"][i]).bold().foregroundStyle(i == 0 ? signal : paper)
                    .rotationEffect(.degrees(-90*Double(i))).offset(y:-41).rotationEffect(.degrees(90*Double(i)))
            }
            if now.speed > 0 {
                Path { p in
                    p.move(to:CGPoint(x:32,y:0))
                    p.addLine(to:CGPoint(x:43,y:32))
                    p.addLine(to:CGPoint(x:21,y:32))
                    p.closeSubpath()
                    p.addLines([CGPoint(x:21,y:32),CGPoint(x:32,y:64),CGPoint(x:43,y:32),CGPoint(x:21,y:32)])
                }.fill(LinearGradient(stops:[.init(color:signal,location:0.5),.init(color:mist,location:0.5)],startPoint:.top,endPoint:.bottom))
                .frame(width:64,height:64).rotationEffect(.degrees(now.to))
            }
            Circle().fill(ink).stroke(paper,lineWidth:2).frame(width:9,height:9)
        }.frame(width:120,height:120)
    }
}

struct WindSockPopup:View {
    let c:PopupContext
    @ObservedObject var model = Station.shared
    var data:Settings {
        if !c.isPreview { return model.settings }
        if c.previewState == .empty { return Settings() }
        var s = Settings.demo(c.previewExample)
        if c.previewExample == "Too windy" { s.limit = 20 }
        if c.previewState == .loading { s.report = nil }
        return s
    }
    var search:Bool { c.isPreview ? c.previewState == .empty || c.previewExample == "Search" : model.searching }
    var failure:Bool { c.isPreview ? c.previewState == .failed : model.failed }
    var body:some View {
        VStack(spacing:12) {
            HStack {
                Image(systemName:"wind").foregroundStyle(signal)
                Text("Wind Sock").font(.system(size:17,weight:.bold))
                Spacer()
                Picker("Units",selection:Binding(get:{data.unit},set:{model.settings.unit = $0})) {
                    ForEach(UnitSpeed.allCases,id:\.self){ Text($0.rawValue).tag($0) }
                }.labelsHidden().pickerStyle(.segmented).frame(width:172)
            }
            if search {
                finder
            } else {
                Button { model.searching = true } label:{
                    HStack {
                        Image(systemName:"magnifyingglass").foregroundStyle(signal)
                        Text(data.city?.label ?? "Find a city").fontWeight(.semibold).lineLimit(1)
                        Spacer()
                        Image(systemName:"chevron.down").foregroundStyle(mist)
                    }.padding(9).background(paper.opacity(0.08),in:RoundedRectangle(cornerRadius:8))
                }.buttonStyle(.plain)
                if let report = data.report, let city = data.city {
                    TimelineView(.periodic(from:.now,by:60)) { tick in
                        let age = c.isPreview ? (failure ? 48 : 4) : max(0,Int((tick.date.timeIntervalSince1970-report.current.time)/60))
                        dashboard(report,city,age)
                    }
                } else {
                    Spacer()
                    Image(systemName:failure ? "wifi.exclamationmark" : "wind").font(.largeTitle).foregroundStyle(signal)
                    Text(failure ? "Wind unavailable. Check network access." : "Loading wind…")
                    if failure { retry }
                    Spacer()
                }
            }
            Divider().overlay(mist.opacity(0.4))
            HStack {
                Text("Wind limit").bold()
                Spacer()
                ForEach([-1,1],id:\.self) { d in
                    Button { model.settings.step(Double(d)) } label:{
                        Image(systemName:d < 0 ? "minus" : "plus").frame(width:22,height:21)
                    }.accessibilityLabel(d < 0 ? "Lower limit" : "Raise limit")
                    if d < 0 {
                        Text("\(data.unit.precise(data.limit)) \(data.unit.rawValue)").bold().monospacedDigit().frame(width:94)
                    }
                }
            }
        }.font(.system(size:13)).foregroundStyle(paper).tint(signal)
        .padding(16).frame(width:c.size.width,height:c.size.height).background(ink).environment(\.colorScheme,.dark)
    }
    var finder:some View {
        VStack(alignment:.leading,spacing:10) {
            HStack {
                TextField("City name",text:Binding(get:{model.settings.query},set:model.edit))
                    .textFieldStyle(.roundedBorder).onSubmit { Task { await model.find() } }
                Button("Search") { Task { await model.find() } }.buttonStyle(.borderedProminent)
                if data.city != nil { Button("Cancel") { model.edit(""); model.searching = false } }
            }
            let rows = c.isPreview ? [data.city].compactMap{$0} : model.matches
            if rows.isEmpty && model.message.isEmpty {
                Spacer()
                Sleeve(wind:nil,seconds:0).frame(height:108).frame(maxWidth:.infinity)
                Text("Choose a city to see the wind").font(.headline).frame(maxWidth:.infinity)
                Text("Search by name, then select a match.").foregroundStyle(mist).frame(maxWidth:.infinity)
            } else {
                Text(model.message.isEmpty ? "Select a city" : model.message).foregroundStyle(mist)
                ForEach(rows) { city in
                    Button { Task { await model.choose(city) } } label:{
                        HStack {
                            Text(city.label).lineLimit(1).minimumScaleFactor(0.8)
                            Spacer()
                            Image(systemName:"arrow.up.right").foregroundStyle(signal)
                        }.padding(8).background(paper.opacity(0.08),in:RoundedRectangle(cornerRadius:6))
                    }.buttonStyle(.plain)
                }
            }
            Spacer()
        }
    }
    var retry:some View { Button("Retry") { Task { await model.refresh() } }.disabled(model.busy) }
    func dashboard(_ r:Report,_ city:City,_ age:Int) -> some View {
        let n = r.current, u = data.unit
        let old = failure || age >= 30
        let peak = max(data.limit,r.next.compactMap{$0.1}.max() ?? 0)
        let minute = String(city.clock(r.next[0].0).suffix(2))
        let suffix = minute == "00" ? "" : " (:" + minute + ")"
        return VStack(spacing:10) {
            HStack(spacing:20) {
                Bearing(now:n)
                VStack(alignment:.leading,spacing:4) {
                    Text(n.speed == 0 ? "STILL" : "FROM \(n.from)  ·  \(Int(n.wind_direction_10m.rounded()))°").font(.system(size:12,weight:.bold,design:.monospaced)).foregroundStyle(mist)
                    HStack(alignment:.firstTextBaseline) {
                        Text(u.precise(n.speed)).font(.system(size:36,weight:.bold,design:.rounded))
                        Text(u.rawValue).bold()
                    }.lineLimit(1).minimumScaleFactor(0.7)
                    Text("Gusts  \(u.precise(n.gust)) \(u.rawValue)").fontWeight(.medium)
                    Text("\(n.verdict(data.limit)) · \(max(n.speed,n.gust) > data.limit ? "over" : "within") limit").bold().foregroundStyle(signal)
                }
                Spacer(minLength:0)
            }
            HStack {
                Text(old ? "SAVED FORECAST" : "NEXT 12 HOURS").bold()
                Spacer()
                Text("City time\(suffix) · \(u.rawValue)").foregroundStyle(mist)
            }.font(.system(size:12,design:.monospaced))
            HStack(alignment:.bottom,spacing:4) {
                ForEach(0..<12,id:\.self) { i in
                    let (t,v) = r.next[i]
                    VStack(spacing:4) {
                        Text(v.map(u.number) ?? "–").bold().minimumScaleFactor(0.65).lineLimit(1).fixedSize(horizontal:false,vertical:true)
                        Rectangle().fill((v ?? 0) > data.limit ? signal : paper)
                            .frame(width:14,height:v == nil ? 0 : max(1,52*(v ?? 0)/peak))
                            .frame(height:52,alignment:.bottom)
                        Text(String(city.clock(t).prefix(2))).foregroundStyle(mist)
                    }.frame(maxWidth:.infinity)
                }
            }.font(.system(size:11,weight:.medium,design:.monospaced)).fixedSize(horizontal:false,vertical:true)
            .overlay(alignment:.bottom) {
                Path { p in p.move(to:.zero); p.addLine(to:CGPoint(x:348,y:0)) }
                    .stroke(signal,style:StrokeStyle(lineWidth:1,dash:[3,3])).frame(height:1).offset(y: -17-52*data.limit/peak)
            }
            HStack {
                Text(old ? "Old data · \(age) min ago" : "Wind at 10 m · \(age) min ago").foregroundStyle(old ? signal : mist)
                Spacer()
                if old { retry } else { Text("Limit includes gusts").foregroundStyle(mist) }
            }.font(.system(size:12)).frame(height:22)
        }.frame(maxHeight:.infinity)
    }
}
