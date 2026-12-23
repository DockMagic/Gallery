import SwiftUI

struct TrayGrid: View {
    let report: Report
    let selected: Date
    let landing: Landing?
    let choose: (Date) -> Void

    var body: some View {
        VStack(spacing:4) {
            HStack(spacing:5) {
                ForEach(report.days.prefix(7),id:\.self) { date in
                    Text(Days.format(date,"EEE").uppercased()).font(roundFont(10.5,.bold)).tracking(1.6)
                        .foregroundStyle(Color.brass).frame(maxWidth:.infinity)
                }
            }.frame(height:15)
            ForEach(0..<4,id:\.self) { week in
                HStack(spacing:5) {
                    ForEach(report.days.dropFirst(week*7).prefix(7),id:\.self) { date in
                        let flight = landing.flatMap { Days.day($0.entry.date) == date && StoneDrop.strip.isRecent(Date().timeIntervalSince($0.start)) ? $0 : nil }
                        Button { choose(date) } label: {
                            DayStrip(date:date,entries:report.entries[date] ?? [],active:date == selected,flight:flight)
                        }.buttonStyle(StripPress()).zIndex(flight == nil ? 0 : 1)
                        .accessibilityLabel(Days.format(date,"MMMM d, yyyy") + ", " + Report.entryCount(report.entries[date]?.count ?? 0))
                    }
                }
            }
        }
    }
}
struct StripPress: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.brightness(configuration.isPressed ? 0.15 : 0)
    }
}

struct DayStrip: View {
    let date: Date
    let entries: [Record]
    let active: Bool
    let flight: Landing?
    var body: some View {
        let count = entries.count
        let shown = count <= 3 ? count : count < 12 ? 2 : 1
        let shape = RoundedRectangle(cornerRadius:9,style:.continuous)
        let visible = Array(entries.suffix(shown))
        let display = flight.map { landing in
            visible.contains(where: { $0.id == landing.entry.id }) ? visible : Array(visible.dropFirst()) + [landing.entry]
        } ?? visible
        HStack(spacing:2) {
            Text("\(Days.calendar.component(.day,from:date))").monospacedDigit().font(roundFont(12,.bold))
                .frame(width:19).foregroundStyle(active ? Color.brass : Color.cream)
            if shown > 0 {
                ForEach(display) { entry in
                    Group {
                        if let flight, flight.entry.id == entry.id {
                            FallingStone(group:entry.group,tilt:Double(entry.type*5 - 21),distance:70,drop:.strip).id(flight.token)
                        } else {
                            Stone(group:entry.group,tilt:Double(entry.type*5 - 21))
                        }
                    }.frame(width:15,height:13)
                }
            }
            if count > shown {
                Text("+\(count-shown)").font(.system(size:11,weight:.bold).width(.condensed)).foregroundStyle(Color.cream).lineLimit(1).minimumScaleFactor(0.92)
            }
            Spacer(minLength:0)
        }.padding(.horizontal,5)
            .frame(maxWidth:.infinity).frame(height:29)
            .background {
                shape.fill(LinearGradient(colors:[Color(0x081f20),Color(0x153836)],startPoint:.top,endPoint:.bottom))
                    .overlay(shape.strokeBorder(LinearGradient(colors:[.black.opacity(0.8),.white.opacity(0.25)],startPoint:.top,endPoint:.bottom),lineWidth:1.1))
                    .overlay(shape.strokeBorder(active ? Color.brass : .clear,lineWidth:1.8))
            }.contentShape(Rectangle())
    }
}

struct DatePanel: View {
    let today: Date
    let finish: (Date?) -> Void
    @State var day: Date
    @State var month: Date
    @State var hour: Int
    @State var minute: Int
    init(date: Date,today: Date,finish:@escaping (Date?) -> Void) {
        self.today = today
        self.finish = finish
        _day = State(initialValue:Days.day(date))
        _month = State(initialValue:Days.month(date))
        _hour = State(initialValue:Days.minute(date)/60)
        _minute = State(initialValue:Days.minute(date)%60)
    }
    var body: some View {
        let start = Days.adding(1 - Days.calendar.component(.weekday,from:month),to:month)
        VStack(spacing:11) {
            HStack {
                page(-12,"chevron.left.2")
                page(-1,"chevron.left")
                Spacer()
                Text(Days.format(month,"MMMM yyyy")).font(.custom("Georgia-Bold",size:18))
                Spacer()
                page(1,"chevron.right")
                page(12,"chevron.right.2")
            }
            HStack(spacing:5) {
                ForEach(["Su","Mo","Tu","We","Th","Fr","Sa"],id:\.self) { s in
                    Text(s).font(roundFont(12,.bold)).frame(width:42)
                }
            }
            VStack(spacing:5) {
                ForEach(0..<6,id:\.self) { row in
                    HStack(spacing:5) {
                        ForEach(0..<7,id:\.self) { index in
                            let d = Days.adding(row*7+index,to:start)
                            if Days.month(d) == month {
                                Button { day = d } label: {
                                    Text("\(Days.calendar.component(.day,from:d))").frame(width:42,height:30)
                                }.buttonStyle(d == day ? Key.green : Key()).disabled(d > today)
                            } else {
                                Color.clear.frame(width:42,height:30)
                            }
                        }
                    }
                }
            }
            HStack(spacing:8) {
                Text("Time").font(roundFont(14,.bold))
                Spacer()
                step("Hour",$hour,24)
                Text(":")
                step("Minute",$minute,60)
            }
            HStack {
                Button { finish(nil) } label: { Text("Cancel").frame(width:72,height:33) }.buttonStyle(Key())
                Spacer()
                Button { day = today; month = Days.month(today) } label: { Text("Today").frame(width:60,height:33) }.buttonStyle(Key())
                Button { finish(Days.time(day,minute:hour*60+minute)) } label: {
                    Text("Use \(Days.format(day,"MMM d"))").frame(width:115,height:33)
                }.buttonStyle(Key.green)
            }
        }.frame(width:324).padding(20).background(Porcelain())
    }
    func page(_ by: Int,_ icon: String) -> some View {
        let target = Days.month(month,offset:by)
        return Button { month = target } label: {
            Image(systemName:icon).frame(width:29,height:29)
        }.buttonStyle(Key()).disabled(target < Days.earliest || target > today)
            .accessibilityLabel((by < 0 ? "Previous " : "Next ") + (abs(by) == 1 ? "month" : "year"))
    }
    func step(_ title: String,_ value: Binding<Int>,_ limit: Int) -> some View {
        HStack(spacing:5) {
            Button { value.wrappedValue = (value.wrappedValue + limit - 1) % limit } label: {
                Image(systemName:"minus").frame(width:31,height:32)
            }.accessibilityLabel("Decrease " + title)
            Text(String(format:"%02d",value.wrappedValue)).font(roundFont(20,.bold)).monospacedDigit().frame(width:32)
            Button { value.wrappedValue = (value.wrappedValue + 1) % limit } label: {
                Image(systemName:"plus").frame(width:31,height:32)
            }.accessibilityLabel("Increase " + title)
        }.buttonStyle(Key())
    }
}
