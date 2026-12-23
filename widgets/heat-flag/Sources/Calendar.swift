import SwiftUI

struct DateChoice {
    var date: Date
    var timed: Bool
}

struct CalendarBoard: View {
    let choice: DateChoice
    var accept: (Date?) -> Void
    var cancel: () -> Void
    @State private var month: Date
    @State private var day: Date
    @State private var hour: Int
    @State private var minute: Int
    private var cal: Calendar { Days.calendar }
    init(choice: DateChoice, accept: @escaping (Date?) -> Void, cancel: @escaping () -> Void) {
        self.choice = choice
        self.accept = accept
        self.cancel = cancel
        let d = choice.date
        let c = Days.calendar
        _month = State(initialValue:c.dateInterval(of:.month,for:d)?.start ?? d)
        _day = State(initialValue:d)
        _hour = State(initialValue:c.component(.hour,from:d))
        _minute = State(initialValue:c.component(.minute,from:d))
    }
    private var stamp: Date? {
        if !choice.timed { return cal.startOfDay(for:day) }
        guard let date = cal.date(bySettingHour:hour,minute:minute,second:0,of:day),
              cal.isDate(date,inSameDayAs:day), cal.component(.hour,from:date) == hour,
              cal.component(.minute,from:date) == minute else { return nil }
        return date
    }
    private func turn(_ n: Int) {
        if let d = cal.date(byAdding:.month,value:n,to:month), Days.valid(d) { month = d }
    }
    var body: some View {
        let start = cal.component(.weekday,from:month)-1
        let valid = stamp.map { $0 <= Date() && Days.valid($0) } ?? false
        VStack(spacing:12) {
            HeaderRail(title:choice.timed ? "Reading time" : "Daily log")
            HStack {
                Key(icon:"chevron.left",label:"Previous month") { turn(-1) }
                Spacer()
                Text(Days.format(month,"MMMM yyyy")).font(.sign(19))
                Spacer()
                Key(icon:"chevron.right",label:"Next month") { turn(1) }
                    .disabled(cal.isDate(month,equalTo:Date(),toGranularity:.month))
            }
            LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:4),count:7),spacing:4) {
                ForEach(["Sun","Mon","Tue","Wed","Thu","Fri","Sat"],id:\.self) {
                    Text($0).font(.sign(12)).foregroundStyle(Color.enamel)
                }
                ForEach(0..<42,id:\.self) { index in
                    if let d = cal.date(byAdding:.day,value:index-start,to:month),
                       cal.isDate(d,equalTo:month,toGranularity:.month) {
                        let selected = cal.isDate(d,inSameDayAs:day)
                        Button { day = d } label: {
                            Text(String(cal.component(.day,from:d))).frame(width:20)
                        }.buttonStyle(Fastener(paint:selected ? .enamel : .paper,tall:26)).disabled(d > Date())
                    } else { Color.clear.frame(height:26) }
                }
            }
            if choice.timed {
                HStack(spacing:8) {
                    Text("Hour")
                    dial($hour,24,"hour")
                    Spacer()
                    Text("Minute")
                    dial($minute,60,"minute")
                }.font(.sign(13))
            }
            Text(valid ? Days.format(day,"EEEE, MMM d, yyyy") : "Choose a valid time in the past.")
                .font(.system(size:13,weight:.semibold)).foregroundStyle(Color.enamel)
            HStack {
                Button("Cancel",action:cancel).buttonStyle(Fastener())
                Spacer()
                Button(choice.timed ? "Use now" : "Today") { accept(nil) }.buttonStyle(Fastener())
                Button(choice.timed ? "Set time" : "View day") { if let stamp { accept(stamp) } }
                    .buttonStyle(Fastener(paint:.enamel)).disabled(!valid)
            }
        }.padding(18).frame(width:364).foregroundStyle(Color.paper).background(Steel())
    }
    private func dial(_ value: Binding<Int>, _ base: Int, _ name: String) -> some View {
        HStack(spacing:5) {
            Key(icon:"minus",label:"Decrease " + name) { value.wrappedValue = (value.wrappedValue+base-1)%base }
            Text(String(format:"%02d",value.wrappedValue)).monospacedDigit().font(.sign(20)).frame(width:27)
            Key(icon:"plus",label:"Increase " + name) { value.wrappedValue = (value.wrappedValue+1)%base }
        }
    }
}
