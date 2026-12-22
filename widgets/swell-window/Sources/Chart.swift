import SwiftUI

struct BearingDial: View {
    let angle: Double?
    var body: some View {
        ZStack {
            Canvas { ctx, size in
                let r = size.width/2
                ctx.translateBy(x:r,y:r)
                ctx.stroke(Path(ellipseIn:CGRect(x:-r+1,y:-r+1,width:2*r-2,height:2*r-2)),with:.color(Ink.blue),lineWidth:1)
                for i in 0..<32 {
                    let long = i%8 == 0
                    let rect = CGRect(x:long ? -0.85 : -0.4,y:1-r,width: long ? 1.7 : 0.8,height: long ? 5 : 2.5)
                    ctx.fill(Path(rect),with:.color(Ink.blue))
                    ctx.rotate(by:.degrees(11.25))
                }
                if let angle {
                    ctx.rotate(by:.degrees(angle))
                    var p = Path()
                    p.addLines([CGPoint(x:0,y:5-r),CGPoint(x:4.4,y:0),CGPoint(x:-4.4,y:0)])
                    ctx.fill(p,with:.color(Ink.red))
                    p = Path()
                    p.addLines([CGPoint(x:-4.4,y:0),CGPoint(x:0,y:r-5),CGPoint(x:4.4,y:0)])
                    ctx.fill(p,with:.color(Ink.deep))
                    ctx.fill(Path(ellipseIn:CGRect(x:-2,y:-2,width:4,height:4)),with:.color(Ink.foam))
                }
            }
        }.frame(width:42,height:42)
        .accessibilityHidden(true)
    }
}

struct StarRow: View {
    let score: Int?
    var body: some View {
        HStack(spacing:2) {
            if let score {
                ForEach(1...5,id:\.self) { i in
                    Image(systemName: i <= score ? "star.fill" : "star")
                        .foregroundStyle(i <= score ? Ink.rust : Ink.blue.opacity(0.5))
                }
            } else { Text("—") }
        }
        .font(.system(size:11,weight:.medium))
        .accessibilityElement(children:.ignore)
        .accessibilityLabel(score.map { "\($0) of 5 stars" } ?? "Insufficient data")
    }
}

struct Outlook: View {
    let forecast: Forecast
    let beach: Beach
    let unit: Length
    let prefs: Preferences
    @State private var cursor: Int?
    var body: some View {
        let days = forecast.days(at:beach)
        let rows = days.flatMap { $0 }
        let peak = max(1,ceil((rows.compactMap(\.height).max() ?? 0)*unit.factor))
        let longest = max(5, ceil((rows.compactMap(\.period).max() ?? 0)/5)*5)
        let index = cursor ?? rows.firstIndex(where: { $0.date == forecast.current?.date }) ?? 0
        let hour = rows.indices.contains(index) ? rows[index] : nil
        let cal = beach.calendar
        VStack(spacing:0) {
            HStack(spacing:6) {
                Text(hour.map { beach.format($0.date, "EEE HH:mm") } ?? "Local time")
                    .font(.system(size:14,weight:.bold,design:.serif)).monospacedDigit()
                Spacer()
                Capsule().fill(Ink.blue).frame(width:15,height:3)
                Text("Waves \(unit.value(hour?.height)) \(unit.rawValue)")
                Spacer().frame(width:8)
                HStack(spacing:2) { ForEach(0..<3,id:\.self) { _ in Capsule().fill(Ink.rust).frame(width:4,height:2) } }
                Text("Period \(number(hour?.period)) s").foregroundStyle(Ink.rust)
            }.font(.system(size:12,weight:.semibold)).monospacedDigit().frame(height:36)
            HStack(spacing:0) {
                Spacer().frame(width:30)
                ForEach(0..<3,id:\.self) { d in
                    Text(days[d].first.map { beach.format($0.date,"EEE, MMM d") } ?? "—")
                        .font(.system(size:12,weight:.semibold))
                        .frame(maxWidth:.infinity)
                }
                Spacer().frame(width:30)
            }.frame(height:28)
            HStack(spacing:0) {
                axis(number(peak)+unit.rawValue)
                GeometryReader { geo in
                    Canvas { ctx,size in
                        let width = size.width/3
                        let h = size.height
                        for d in 0..<3 {
                            let x = width*Double(d)
                            ctx.fill(Path(CGRect(x:x,y:0,width:width*0.25,height:h)),with:.color(Ink.blue.opacity(0.055)))
                            ctx.fill(Path(CGRect(x:x+0.75*width,y:0,width:width*0.25,height:h)),with:.color(Ink.blue.opacity(0.055)))
                            ctx.fill(Path(CGRect(x:x,y:0,width:0.65,height:h)),with:.color(Ink.blue.opacity(0.47)))
                        }
                        for i in 0...4 {
                            ctx.fill(Path(CGRect(x:0,y:h*Double(i)/4,width:size.width,height:0.55)),with:.color(Ink.blue.opacity(0.26)))
                        }
                        func px(_ day: Int, _ i: Int) -> Double {
                            width * (Double(day)+(Double(i)+0.5)/Double(max(1,days[day].count)))
                        }
                        for series in 0...1 {
                            let water = series == 0
                            let ink = water ? Ink.blue : Ink.rust
                            var path = Path()
                            var area = Path()
                            var firstX = 0.0
                            var last: CGPoint?
                            var previous: Date?
                            var offset = 0
                            for day in 0..<3 {
                                for (i,row) in days[day].enumerated() {
                                    defer { offset += 1 }
                                    guard let v = water ? row.height : row.period else {
                                        if let old = last {
                                            area.addLine(to:CGPoint(x:old.x,y:h))
                                            area.addLine(to:CGPoint(x:firstX,y:h))
                                            area.closeSubpath()
                                        }
                                        last = nil
                                        continue
                                    }
                                    let y = h * (1 - (water ? v*unit.factor/peak : v/longest))
                                    let p = CGPoint(x:px(day,i),y:y)
                                    if last != nil, let previous, row.date.timeIntervalSince(previous) <= 3600 {
                                        path.addLine(to:p)
                                        area.addLine(to:p)
                                    } else {
                                        if let old = last {
                                            area.addLine(to:CGPoint(x:old.x,y:h))
                                            area.addLine(to:CGPoint(x:firstX,y:h))
                                            area.closeSubpath()
                                        }
                                        firstX = p.x
                                        area.move(to:p)
                                        path.move(to:p)
                                    }
                                    if offset == index {
                                        if water {
                                            ctx.fill(Path(CGRect(x:p.x-0.5,y:0,width:1,height:h)),with:.color(Ink.deep.opacity(0.65)))
                                        }
                                        let dot = Path(ellipseIn:CGRect(x:p.x-3.7,y:p.y-3.7,width:7.4,height:7.4))
                                        ctx.stroke(dot,with:.color(Ink.foam),lineWidth:3)
                                        ctx.fill(dot,with:.color(ink))
                                    }
                                    last = p
                                    previous = row.date
                                }
                            }
                            if water {
                                if let old = last {
                                    area.addLine(to:CGPoint(x:old.x,y:h))
                                    area.addLine(to:CGPoint(x:firstX,y:h))
                                    area.closeSubpath()
                                }
                                ctx.fill(area,with:.linearGradient(Gradient(colors:[Ink.light.opacity(0.64),Ink.light.opacity(0.12)]),startPoint:.zero,endPoint:CGPoint(x:0,y:h)))
                            }
                            ctx.stroke(path,with:.color(ink),style:StrokeStyle(lineWidth:water ? 2.1 : 1.65,lineCap:.round,lineJoin:.round,dash:water ? [] : [4,3]))
                        }
                    }.contentShape(Rectangle())
                    .onContinuousHover { phase in
                        switch phase {
                        case .active(let p):
                            let x = min(2.9999,max(0,p.x/geo.size.width*3))
                            let day = Int(x)
                            cursor = days.prefix(day).reduce(0) { $0 + $1.count } + Int((x-Double(day))*Double(days[day].count))
                        case .ended: cursor = nil
                        }
                    }
                }
                axis(number(longest)+"s").foregroundStyle(Ink.rust)
            }.frame(height:102)
            HStack(spacing:0) {
                Spacer().frame(width:30)
                ForEach(0..<3,id:\.self) { _ in
                    HStack(spacing:0) {
                        ForEach(["06","12","18"],id:\.self) { time in
                            Spacer(minLength:0)
                            Text(time).frame(width:18)
                        }
                        Spacer(minLength:0)
                    }.padding(.horizontal,9)
                }
                Spacer().frame(width:30)
            }.font(.system(size:10,weight:.medium)).foregroundStyle(Ink.blue).frame(height:23)
            Rectangle().fill(Ink.blue.opacity(0.27)).frame(height:0.7)
            ForEach([true,false],id:\.self) { am in
                HStack(spacing:0) {
                    Text(am ? "AM" : "PM").font(.system(size:11,weight:.bold)).frame(width:30,alignment:.leading)
                    ForEach(0..<3,id:\.self) { d in
                        StarRow(score:prefs.stars(days[d],morning:am,calendar:cal)).frame(maxWidth:.infinity)
                    }
                    Spacer().frame(width:30)
                }.frame(height:25)
            }
            .padding(.top,2)
        }
    }

    func axis(_ label: String) -> some View {
        VStack(spacing:0) {
            Text(label).minimumScaleFactor(0.75).lineLimit(1)
            Spacer()
            Text("0")
        }.font(.system(size:10,weight:.semibold)).frame(width:30)
    }
}
