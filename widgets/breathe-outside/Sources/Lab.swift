import SwiftUI
import DockMagicKit

struct Lab:View {
    let c:PopupContext
    @ObservedObject var m = AirModel.shared
    @State private var selected:Int?
    var body:some View {
        let r = c.isPreview ? Record.demo(c.previewState,c.previewExample == "Haze"):m.data
        let error = c.isPreview ? c.previewState == .failed:m.failed
        let editing = r.city == nil || r.editing
        VStack(alignment:.leading,spacing:10) {
            HStack {
                Text("Breathe Outside").font(.system(size:22,weight:.bold,design:.serif))
                Spacer()
                if r.city != nil {
                    Button(editing ? "Back":"Change city") {
                        m.data.editing.toggle()
                        m.choices = []
                        m.message = ""
                        selected = nil
                        m.save()
                    }.disabled(m.busy)
                }
            }
            if !m.ready && !c.isPreview { ProgressView() }
            else if editing { search }
            else if let city = r.city {
                HStack {
                    Text(city.label).lineLimit(1).truncationMode(.middle)
                    Spacer()
                    Button {Task {await m.fetch()}} label:{Image(systemName:"arrow.clockwise").frame(width:21,height:18)}
                        .accessibilityLabel("Refresh air quality").disabled(m.busy)
                }.foregroundStyle(mint)
                if let report = r.report {
                    TimelineView(.periodic(from:.now,by:60)) { tick in
                        let now = c.isPreview ? report.current.time+600:Int(tick.date.timeIntervalSince1970)
                        detail(city,report,now,error)
                    }
                } else {
                    Spacer()
                    VStack(spacing:14) {
                        Glass(amount:0,color:mint).frame(width:78,height:96)
                        if error {Text("Air data unavailable. Use ↻ to retry.")}
                        else {Text("Collecting the air sample…")}
                    }.frame(maxWidth:.infinity)
                }
            }
            if !m.message.isEmpty {Text(m.message).foregroundStyle(.yellow)}
            Spacer(minLength:0)
            Text("Air models · CAMS ENSEMBLE via Open-Meteo").font(.system(size:11)).foregroundStyle(.white.opacity(0.65))
        }.font(.system(size:13)).foregroundStyle(paper).padding(18)
        .frame(maxWidth:.infinity,maxHeight:.infinity)
        .background(LinearGradient(colors:[ink,Color(red:0.035,green:0.085,blue:0.105)],startPoint:.topLeading,endPoint:.bottomTrailing))
    }
    var search:some View {
        VStack(spacing:12) {
            HStack(spacing:20) {
                ForEach(0..<3){ i in
                    Glass(amount:0,color:mint).frame(width:54,height:70)
                        .overlay(Text(["PM","O₃","NO₂"][i]).font(hand(16)).foregroundStyle(ink).frame(width:46,height:29).background(paper).rotationEffect(.degrees(-4)).offset(y:5))
                }
            }.padding(.top,14)
            shelf
            Text("Where do you run?").font(hand(20))
            HStack {
                TextField("City name",text:Binding(get:{m.data.draft},set:{
                    m.data.draft = String($0.prefix(90))
                    m.choices = []
                    m.message = ""
                    m.save()
                })).textFieldStyle(.roundedBorder).disabled(m.busy)
                Button(m.busy ? "Searching…":"Find city"){Task {await m.search()}}
                    .keyboardShortcut(.defaultAction).disabled(m.busy || m.data.draft.trimmingCharacters(in:.whitespacesAndNewlines).count < 2)
            }
            ForEach(m.choices) { city in
                Button {m.choose(city)} label:{
                    HStack {Text(city.label).lineLimit(1); Spacer(); Image(systemName:"chevron.right")}.contentShape(Rectangle()).frame(height:22)
                }.buttonStyle(.plain).disabled(m.busy)
            }
            if m.choices.isEmpty {Text("Search by name. No location access needed.").font(.caption)}
        }
    }
    var shelf:some View {
        Rectangle().fill(LinearGradient(colors:[paper,.brown,Color.brown.opacity(0.46)],startPoint:.top,endPoint:.bottom)).frame(height:7).shadow(radius:3,y:3)
    }
    func detail(_ city:City,_ report:Report,_ now:Int,_ error:Bool)->some View {
        let current = report.current
        let q = current.us_aqi
        let old = error || now-current.time >= 5400
        let values = report.hourly.next(now)
        let start = ((now+3599)/3600)*3600
        let best = Hours.best(values)
        let peak = values.compactMap{$0}.max() ?? 1
        return VStack(alignment:.leading,spacing:8) {
            HStack {
                Text("\(q)").font(.system(size:36,weight:.bold,design:.rounded)).foregroundStyle(hue(q))
                VStack(alignment:.leading) {
                    Text("US AQI · "+grades[band(q)]).font(.system(size:12,weight:.semibold)).lineLimit(1).minimumScaleFactor(0.8)
                    Text(old ? "Old reading · \(max(0,now-current.time)/60) min ago":advice[band(q)]).foregroundStyle(old ? .yellow:paper)
                }
                Spacer()
                Text(city.stamp(current.time,"EEE HH:mm")).font(.caption)
            }
            VStack(spacing:1) {
                HStack(spacing:0) {
                    ForEach(0..<4) { i in
                        let v = current.levels[i]
                        let amount = min(1,(v ?? 0)/[75,150,180,100][i])
                        let col = [mint,Color.cyan,Color.orange,Color.purple][i]
                        ZStack {
                            Glass(amount:amount,color:col)
                            if amount > 0 {DMAnimation(c,fps:6){ t in Dust(amount:amount,seconds:t)}}
                            VStack(spacing:-2) {
                                Text(["PM2.5","PM10","Ozone","NO₂"][i]).font(hand(14))
                                Text(v.map{String(format:"%.1f",$0)} ?? "—").font(.system(size:15,weight:.bold,design:.rounded)).minimumScaleFactor(0.6).lineLimit(1)
                            }.foregroundStyle(ink).frame(width:60,height:39).background(paper,in:RoundedRectangle(cornerRadius:3)).rotationEffect(.degrees(i%2 == 0 ? -4:3)).offset(y:7)
                        }.frame(width:70,height:90).frame(maxWidth:.infinity)
                    }
                }
                shelf
            }
            Text("Particles (PM)  ·  Ozone  ·  Nitrogen dioxide     /     µg/m³").font(.caption).frame(maxWidth:.infinity)
            Divider()
            HStack {
                Text("24-hour US AQI").font(hand(16))
                Spacer()
                if let i = selected {
                    Text(city.stamp(start+i*3600,"EEE HH:mm")+"   ·   "+(values[i].map{String($0)} ?? "Missing")).foregroundStyle(mint)
                } else {Text(city.timezone ?? "UTC").font(.caption)}
            }
            HStack(alignment:.bottom,spacing:0) {
                ForEach(0..<24) { i in
                    let v = values[i]
                    let marked = best == i || best.map{$0+1 == i} == true
                    VStack(spacing:3) {
                        Spacer(minLength:0)
                        RoundedRectangle(cornerRadius:3).fill(v.map(hue) ?? .gray).frame(width:10,height:v == nil ? 1:4+43*Double(v ?? 0)/Double(max(1,peak)))
                        Capsule().fill(marked ? paper:.clear).frame(height:3)
                    }.frame(maxWidth:.infinity).background(selected == i ? .white.opacity(0.2):.clear)
                    .contentShape(Rectangle()).onHover{ over in if over {selected = i} else if selected == i {selected = nil} }
                }
            }.frame(height:54)
            HStack(spacing:0) {
                ForEach(0..<6){i in Text(city.stamp(start+i*14400)).font(.caption.monospacedDigit()).frame(maxWidth:.infinity,alignment:.leading)}
            }
            HStack {
                VStack(alignment:.leading,spacing:2) {
                    Text("Best two hours").font(hand(15))
                    if let i = best {
                        Text(city.stamp(start+i*3600,"EEE HH:mm")+" – "+city.stamp(start+(i+2)*3600,"EEE HH:mm")).bold()
                    } else {Text("Forecast unavailable")}
                }
                Spacer()
                if let i = best {
                    let high = max(values[i] ?? 0,values[i+1] ?? 0)
                    VStack(alignment:.trailing) {
                        Text("Peak AQI \(high)").bold()
                        Text(high > 100 ? "Still elevated":grades[band(high)])
                    }.foregroundStyle(hue(high))
                }
            }.padding(9).background(.white.opacity(0.08),in:RoundedRectangle(cornerRadius:9))
        }
    }
}
