import SwiftUI

struct ClockPicker: View {
    let seconds: Int?
    let apply: (Int?) -> Void
    let cancel: () -> Void
    @State private var selected = 0
    @State private var parts: [Int]
    init(seconds: Int?, apply: @escaping (Int?) -> Void, cancel: @escaping () -> Void) {
        self.seconds = seconds
        self.apply = apply
        self.cancel = cancel
        let t = seconds ?? 0
        _parts = State(initialValue: [t/3600,t/60%60,t%60])
    }
    var body: some View {
        let total = parts[0]*3600 + parts[1]*60 + parts[2]
        VStack(spacing: 12) {
            HStack {
                ForEach(0..<3,id:\.self) { index in
                    Button { selected = index } label: {
                        VStack(spacing: 2) {
                            Text(["HOURS","MINUTES","SECONDS"][index]).font(.stamp(12))
                            Text(String(format:"%02d",parts[index])).font(.bib(38))
                        }.padding(.vertical,4).frame(maxWidth:.infinity)
                    }.buttonStyle(TicketButton(active:selected == index))
                }
            }
            LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:3),count:10),spacing:4) {
                ForEach(0..<(selected == 0 ? 100 : 60),id:\.self) { n in
                    Button {
                        parts[selected] = n
                        selected = min(2,selected+1)
                    } label: {
                        Text(String(format:"%02d",n)).font(.stamp(14))
                            .frame(maxWidth:.infinity,minHeight:24)
                            .foregroundStyle(n == parts[selected] ? .white : Color.ink)
                            .background(n == parts[selected] ? Color.brick : .ink.opacity(0.08),
                                        in: RoundedRectangle(cornerRadius:3))
                    }.buttonStyle(.plain)
                }
            }
            HStack {
                Button("Cancel", action:cancel).buttonStyle(TicketButton())
                if seconds != nil { Button("Clear") { apply(nil) }.buttonStyle(TicketButton()) }
                Spacer()
                Button("Set time") { apply(total) }.buttonStyle(TicketButton(active:true,red:true)).disabled(total == 0)
                    .opacity(total == 0 ? 0.5 : 1)
            }
        }.padding([.horizontal,.bottom],15)
    }
}

struct CalendarPicker: View {
    let day: RaceDay?
    let apply: (RaceDay?) -> Void
    let cancel: () -> Void
    @State private var month: Date
    private let cal = RaceDay.calendar
    init(day: RaceDay?, apply: @escaping (RaceDay?) -> Void, cancel: @escaping () -> Void) {
        self.day = day
        self.apply = apply
        self.cancel = cancel
        let d = day?.date() ?? Date()
        _month = State(initialValue: RaceDay.calendar.dateInterval(of:.month,for:d)?.start ?? d)
    }
    func arrow(_ n: Int) -> some View {
        Button {
            if let d = cal.date(byAdding:.month,value:n,to:month), (1...9999).contains(cal.component(.year,from:d)),
               cal.component(.era,from:d) == 1 { month = d }
        } label: {
            Image(systemName: (n < 0 ? "chevron.left" : "chevron.right") + (abs(n)==12 ? ".2" : ""))
                .frame(width: 18)
        }.buttonStyle(TicketButton())
            .accessibilityLabel((n < 0 ? "Previous " : "Next ") + (abs(n)==12 ? "year" : "month"))
    }
    var body: some View {
        let first = cal.component(.weekday,from:month)-1
        let count = cal.range(of:.day,in:.month,for:month)?.count ?? 0
        VStack(spacing:14) {
            HStack {
                arrow(-12)
                arrow(-1)
                Text(cal.monthSymbols[cal.component(.month,from:month)-1]+" "+String(cal.component(.year,from:month)))
                    .font(.stamp(18)).frame(maxWidth:.infinity)
                arrow(1)
                arrow(12)
            }
            LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:4),count:7),spacing:5) {
                ForEach(cal.shortWeekdaySymbols, id:\.self) { Text($0) }
                ForEach(0..<42,id:\.self) { i in
                    if i >= first && i < first+count, let d = cal.date(byAdding:.day,value:i-first,to:month) {
                        Button { apply(RaceDay(d)) } label: {
                            Text("\(i-first+1)").frame(maxWidth:.infinity,minHeight:28)
                                .background(cal.isDateInToday(d) && RaceDay(d) != day ? Color.gold : .clear)
                        }.buttonStyle(TicketButton(active:RaceDay(d) == day,red:true))
                    } else { Color.clear.frame(height:28) }
                }
            }
            HStack {
                Button("Cancel", action:cancel)
                if day != nil { Button("Clear date") { apply(nil) } }
                Spacer()
                Button("Today") { apply(RaceDay(Date())) }
            }.buttonStyle(TicketButton())
        }.padding([.horizontal,.bottom],15)
    }
}
