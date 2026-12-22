import SwiftUI

struct MonthView: View {
    let dates: DiaryDates
    let today: Date
    let month: Date
    let patterns: Patterns
    @Binding var page: Date?
    @Binding var detail: Date?

    func turn(_ delta: Int) -> some View {
        let disabled = delta > 0 && month >= dates.month(today)
        return Button {
            let target = dates.adding(.month, delta, to: month)
            page = target >= dates.month(today) ? nil : target
            detail = nil
        } label: {
            Image(systemName: delta > 0 ? "chevron.right" : "chevron.left")
                .font(.system(size: 14, weight: .semibold))
                .frame(width: 30, height: 28).contentShape(Rectangle())
        }.buttonStyle(.plain).foregroundStyle(lake).opacity(disabled ? 0.38 : 1)
            .disabled(disabled).accessibilityLabel(delta > 0 ? "Next month" : "Previous month")
    }

    var body: some View {
        let cells = dates.grid(month)
        VStack(spacing: 0) {
            HStack {
                turn(-1)
                Spacer()
                Text(dates.label(month, "MMMM yyyy")).font(script(23))
                Spacer()
                turn(1)
            }.frame(height: 30)
            HStack(spacing: 0) {
                ForEach(["Mon","Tue","Wed","Thu","Fri","Sat","Sun"], id: \.self) { day in
                    Text(day).font(.system(size: 12, weight: .semibold, design: .rounded))
                        .foregroundStyle(muted).frame(maxWidth: .infinity)
                }
            }.frame(height: 30)
            GeometryReader { geometry in
                let height = geometry.size.height / CGFloat(cells.count/7)
                VStack(spacing: 0) {
                    ForEach(0..<cells.count/7, id: \.self) { row in
                        HStack(spacing: 0) {
                            ForEach(0..<7, id: \.self) { column in
                                if let day = cells[row*7+column] {
                                    cell(day, height)
                                } else {
                                    Color.clear.frame(maxWidth: .infinity)
                                }
                            }
                        }.frame(height: height)
                    }
                }
            }
            if page == nil {
                Text(patterns.days.isEmpty ? "Your first sky will appear here." : "Daily averages  ·  Click a date to see entries").foregroundStyle(muted)
                    .font(.system(size: 12, design: .rounded)).frame(height: 22)
            } else {
                Button("Back to this month") { page = nil; detail = nil }
                    .buttonStyle(.plain).font(.system(size: 13, weight: .medium)).foregroundStyle(lake).frame(height: 22)
            }
        }
    }

    func cell(_ day: Date, _ height: CGFloat) -> some View {
        let key = dates.day(day)
        let isToday = key == dates.day(today)
        let sky = patterns.averages[key].map(Sky.nearest)
        let selected = day == detail
        return Button { if sky != nil { detail = selected ? nil : day } } label: {
            VStack(spacing: 0) {
                Text(String(key%100)).font(.system(size: 12, weight: isToday ? .bold : .medium, design: .rounded))
                    .foregroundStyle(isToday ? .white : key > dates.day(today) ? muted.opacity(0.78) : ink)
                    .frame(width: 26, height: 16)
                    .background(Capsule().fill(isToday ? lake : .clear))
                if let sky {
                    Painting(name: sky.rawValue).frame(height: height-19)
                } else {
                    Circle().fill(key > dates.day(today) ? .clear : rule)
                        .frame(width: 3, height: 3).frame(height: height-19)
                }
            }
            .frame(maxWidth: .infinity).frame(height: height)
            .background(RoundedRectangle(cornerRadius: 9).fill(selected ? lake.opacity(0.12) : .clear))
            .contentShape(Rectangle())
        }.buttonStyle(.plain).allowsHitTesting(sky != nil)
            .accessibilityLabel("\(dates.label(day, "MMMM d")), \(sky?.rawValue ?? "No entries")")
    }
}

struct DayView: View {
    let day: String
    let items: [Reading]
    let close: () -> Void
    let remove: (UUID) -> Void
    @State private var deleting: UUID?
    var body: some View {
        VStack(spacing: 8) {
            HStack {
                Text(day).font(script(22))
                Spacer()
                Button("Done", action: close).buttonStyle(.plain).foregroundStyle(lake)
            }.frame(height: 30)
            ScrollView {
                VStack(spacing: 6) {
                    ForEach(items.reversed()) { item in
                        if deleting == item.id {
                            HStack {
                                Text("Delete entry?")
                                Spacer()
                                Button("Cancel") { deleting = nil }
                                Button("Delete") {
                                    remove(item.id)
                                    deleting = nil
                                    if items.count == 1 { close() }
                                }.foregroundStyle(.red)
                            }.font(.system(size: 12)).frame(height: 52)
                        } else {
                            HStack(spacing: 6) {
                                Painting(name: item.sky.rawValue).frame(width: 42, height: 34)
                                VStack(alignment: .leading, spacing: 3) {
                                    Text("\(item.time)  ·  \(item.sky.rawValue)").font(.system(size: 13, weight: .semibold))
                                    if !item.reason.isEmpty {
                                        Text(item.reason).font(.system(size: 13)).foregroundStyle(muted)
                                            .fixedSize(horizontal: false, vertical: true)
                                    }
                                }
                                Spacer(minLength: 0)
                                Button { deleting = item.id } label: {
                                    Image(systemName: "trash").frame(width: 26, height: 30)
                                }.buttonStyle(.plain).foregroundStyle(muted).accessibilityLabel("Delete entry")
                            }.frame(minHeight: 52)
                        }
                    }
                }.padding(.trailing, 7)
            }
        }.frame(maxWidth: .infinity)
    }
}

struct Overview: View {
    let dates: DiaryDates
    let today: Date
    let month: Date
    let patterns: Patterns
    var body: some View {
        let week = dates.week(ending: today)
        let scores = week.map { patterns.averages[dates.day($0)] }
        VStack(alignment: .leading, spacing: 0) {
            Text("Last 7 days").font(script(23)).frame(height: 30)
            HStack(spacing: 5) {
                VStack(spacing: 0) {
                    Painting(name: "Sunny").frame(width: 27, height: 22)
                    Spacer()
                    Painting(name: "Cloudy").frame(width: 27, height: 22)
                    Spacer()
                    Painting(name: "Stormy").frame(width: 27, height: 22)
                }.padding(.bottom, 20)
                VStack(spacing: 0) {
                    if scores.allSatisfy({ $0 == nil }) {
                        Text("Log a sky to start your line.").font(script(17)).foregroundStyle(muted)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                    } else {
                        WeekLine(scores: scores)
                    }
                    HStack(spacing: 0) {
                        ForEach(week, id: \.self) { day in
                            Text(dates.label(day, "EEE")).font(.system(size: 11, weight: .medium, design: .rounded))
                                .foregroundStyle(muted).frame(maxWidth: .infinity)
                        }
                    }.frame(height: 20)
                }
            }.frame(height: 124)
            Rectangle().fill(rule).frame(height: 1).padding(.vertical, 14)
            Text(dates.label(month, "MMMM") + " reasons").font(script(22))
            HStack(alignment: .top, spacing: 12) {
                reasonColumn(true)
                reasonColumn(false)
            }.padding(.top, 8)
            Spacer(minLength: 0)
            Text("Top words by number of days").font(.system(size: 12, design: .rounded)).foregroundStyle(muted).frame(height: 22)
        }.frame(maxWidth: .infinity, alignment: .leading)
    }

    func reasonColumn(_ good: Bool) -> some View {
        let results = patterns.reasons(month: dates.day(month)/100, good: good)
        return VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 5) {
                Painting(name: good ? "Sunny" : "Rainy").frame(width: 24, height: 18)
                Text(good ? "Good days" : "Bad days").font(.system(size: 13, weight: .semibold, design: .rounded))
            }
            .help(good ? "Days averaging Sunny or Breezy" : "Days averaging Rainy or Stormy")
            if results.isEmpty {
                Text("No words yet").foregroundStyle(muted).font(.system(size: 13))
            } else {
                ForEach(Array(results.prefix(3)), id: \.word) { result in
                    HStack(spacing: 4) {
                        Text(result.word).lineLimit(1).help(result.word)
                        Spacer(minLength: 0)
                        Text(String(result.count)).fontWeight(.semibold).foregroundStyle(lake)
                    }.font(.system(size: 14, design: .rounded))
                }
            }
        }.frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct WeekLine: View {
    let scores: [Double?]
    var body: some View {
        Canvas { context, size in
            let dx = size.width/7
            let dy = (size.height-22)/4
            for row in 0...2 {
                let y = 11+CGFloat(row)*2*dy
                var guide = Path()
                guide.move(to: CGPoint(x: dx/2, y: y))
                guide.addLine(to: CGPoint(x: size.width-dx/2, y: y))
                context.stroke(guide, with: .color(rule), style: StrokeStyle(lineWidth: 1, dash: [2,4]))
            }
            var last: CGPoint?
            for (index, score) in scores.enumerated() {
                guard let score else { continue }
                let p = CGPoint(x: dx*(CGFloat(index)+0.5), y: 11+(2-score)*dy)
                if let last {
                    var stroke = Path()
                    stroke.move(to: last)
                    let mid = (p.x+last.x)/2
                    stroke.addCurve(to: p, control1: CGPoint(x: mid,y: last.y), control2: CGPoint(x: mid,y: p.y))
                    let gap = p.x-last.x > dx*1.5
                    context.stroke(stroke, with: .color(lake.opacity(0.14)), style: StrokeStyle(lineWidth: 5, lineCap: .round, dash: gap ? [3,7] : []))
                    context.stroke(stroke, with: .color(lake), style: StrokeStyle(lineWidth: 2, lineCap: .round, dash: gap ? [3,7] : []))
                }
                last = p
            }
            for (i, score) in scores.enumerated() {
                guard let score else { continue }
                let p = CGPoint(x: dx*(CGFloat(i)+0.5), y: 11+(2-score)*dy)
                let dot = Path(ellipseIn: CGRect(x: p.x-4,y: p.y-4,width: 8,height: 8))
                context.fill(dot, with: .color(i == 6 ? .orange : .white))
                context.stroke(dot, with: .color(lake), lineWidth: 1.7)
            }
        }
    }
}
