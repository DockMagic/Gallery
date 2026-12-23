import SwiftUI

struct ScatterLabels {
    let upper: CGFloat
    let lower: CGFloat
    let top: CGFloat
    let bottom: CGFloat
    var oppositeSides: Bool { lower - upper < 16 }
    var showMaximum: Bool { upper - top >= 16 }
    var showMinimum: Bool { bottom - lower >= 16 }
}

struct Scatter: View {
    let stats: Summary
    var body: some View {
        Canvas { ctx,s in
            let top: CGFloat = 9, bottom = max(top+12,s.height-24)
            let low = min(stats.target.low,stats.items.map(\.ticks).min() ?? stats.target.low)
            let high = max(stats.target.high,stats.items.map(\.ticks).max() ?? stats.target.high)
            func y(_ n: Int) -> CGFloat { bottom - (bottom-top)*CGFloat(n-low)/CGFloat(max(1,high-low)) }
            func label(_ text:String, _ x:CGFloat, _ v:CGFloat, _ anchor:UnitPoint, _ color:Color = .flax) {
                ctx.draw(Text(text).font(.system(size:11,weight:.semibold,design:.rounded)).foregroundColor(color),at:CGPoint(x:x,y:v),anchor:anchor)
            }
            let a = y(stats.target.high), b = y(stats.target.low)
            let labels = ScatterLabels(upper:a,lower:b,top:top,bottom:bottom)
            let left: CGFloat = 49, right = s.width-(labels.oppositeSides ? 49 : 11)
            ctx.fill(Path(CGRect(x:left,y:a,width:right-left,height:b-a)),with:.color(.sea.opacity(0.14)))
            for v in [a,b] {
                var edge = Path()
                edge.move(to:CGPoint(x:left,y:v))
                edge.addLine(to:CGPoint(x:right,y:v))
                ctx.stroke(edge,with:.color(.sea.opacity(0.65)),style:StrokeStyle(lineWidth:1.5,dash:[4,3]))
            }
            label(stats.unit.show(stats.target.high),left-7,a,.trailing,.sea)
            label(stats.unit.show(stats.target.low),labels.oppositeSides ? right+7 : left-7,b,
                  labels.oppositeSides ? .leading : .trailing,.sea)
            if labels.showMaximum { label(stats.unit.show(high),left-7,top,.trailing) }
            if labels.showMinimum { label(stats.unit.show(low),left-7,bottom,.trailing) }
            for hour in stride(from:0,through:24,by:4) {
                let x = left+(right-left)*CGFloat(hour)/24
                ctx.fill(Path(CGRect(x:x,y:top,width:1,height:bottom-top)),with:.color(.flax.opacity(0.24)))
                label(String(format:"%02d",hour),x,s.height-8,.center)
            }
            for entry in stats.items.reversed() {
                let x = left + (right-left)*entry.hour()/24
                let point = Path(ellipseIn:CGRect(x:x-3.8,y:y(entry.ticks)-3.8,width:7.6,height:7.6))
                ctx.fill(point,with:.color(stats.target.band(entry.ticks).dye))
                ctx.stroke(point,with:.color(.mulberry),lineWidth:1.1)
            }
        }.accessibilityLabel("Readings by hour of day. Target \(stats.unit.show(stats.target.low)) to \(stats.unit.show(stats.target.high)) \(stats.unit.rawValue).")
    }
}
struct DateLoom: View {
    @State var date: Date
    var finish: (Date?) -> Void
    @State private var warning = ""
    private var cal: Calendar { Calendar(identifier:.gregorian) }
    private var start: Date { cal.dateInterval(of:.month,for:date)?.start ?? date }
    private var title: String {
        let f = DateFormatter()
        f.locale = Locale(identifier:"en_US_POSIX")
        f.dateFormat = "MMMM yyyy"
        return f.string(from:date)
    }
    private func month(_ step:Int) {
        if let other = cal.date(byAdding:.month,value:step,to:date), cal.component(.year,from:other) >= 1901 {
            date = other
            warning = ""
        }
    }
    private func set(day:Int? = nil, hour:Int? = nil, minute:Int? = nil) {
        var parts = cal.dateComponents([.year,.month,.day,.hour,.minute],from:date)
        parts.day = day ?? parts.day
        parts.hour = hour ?? parts.hour
        parts.minute = minute ?? parts.minute
        guard let next = cal.date(from:parts), cal.component(.hour,from:next) == parts.hour, cal.component(.day,from:next) == parts.day else {
            warning = "That time is unavailable on this date."
            return
        }
        date = next
        warning = ""
    }
    func wheel(_ hours:Bool) -> some View {
        let n = cal.component(hours ? .hour : .minute,from:date)
        let maxValue = hours ? 24 : 60
        let name = hours ? "hour" : "minute"
        return HStack(spacing:6) {
            Button("−") {
                let value = (n+maxValue-1)%maxValue
                if hours { set(hour:value) } else { set(minute:value) }
            }.accessibilityLabel("Previous \(name)")
            Text(String(format:"%02d",n)).font(.title3.bold())
            Button("+") {
                let value = (n+1)%maxValue
                if hours { set(hour:value) } else { set(minute:value) }
            }.accessibilityLabel("Next \(name)")
        }
    }
    var body: some View {
        let offset = cal.component(.weekday,from:start)-1
        let days = cal.range(of:.day,in:.month,for:date)?.count ?? 0
        VStack(spacing:12) {
            HStack {
                Button("«") { month(-12) }.accessibilityLabel("Previous year")
                Button("‹") { month(-1) }.accessibilityLabel("Previous month")
                Spacer()
                Text(title).font(.headline)
                Spacer()
                Button("›") { month(1) }.accessibilityLabel("Next month")
                Button("»") { month(12) }.accessibilityLabel("Next year")
            }
            LazyVGrid(columns:Array(repeating:GridItem(.flexible()),count:7),spacing:6) {
                ForEach(["Sun","Mon","Tue","Wed","Thu","Fri","Sat"],id:\.self) { Text($0).foregroundStyle(Color.flax) }
                ForEach(0..<(days+offset),id:\.self) { index in
                    let day = index-offset+1
                    if day < 1 { Color.clear.frame(height:31) }
                    else {
                        Button { set(day:day) } label: { Text("\(day)").frame(maxWidth:.infinity) }
                            .buttonStyle(TabStyle(selected:cal.component(.day,from:date) == day))
                    }
                }
            }
            HStack {
                Text("Time").foregroundStyle(Color.flax)
                Spacer()
                wheel(true)
                Text(":")
                wheel(false)
            }
            if !warning.isEmpty { Text(warning).foregroundStyle(Color.honey) }
            HStack {
                Button("Cancel") { finish(nil) }
                Spacer()
                Button("Use date and time") {
                    guard let picked = cal.dateInterval(of:.minute,for:date)?.start,picked <= Date() else {
                        warning = "Choose a time up to now."
                        return
                    }
                    finish(picked)
                }.buttonStyle(TabStyle(selected:true))
            }
        }.padding(18).frame(width:398).background { Cloth().clipShape(RoundedRectangle(cornerRadius:14)) }
            .overlay { RoundedRectangle(cornerRadius:14).strokeBorder(Color.honey) }
            .buttonStyle(TabStyle()).monospacedDigit().foregroundStyle(Color.linen)
    }
}
