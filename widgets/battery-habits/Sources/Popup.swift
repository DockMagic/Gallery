import SwiftUI
import DockMagicKit

enum Stamp {
    static func format(_ d: Date, _ pattern: String) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.calendar = Diary.calendar
        f.timeZone = .current
        f.dateFormat = pattern
        return f.string(from: d)
    }
    static func time(_ point: Reading, in interval: DateInterval) -> String {
        point.date == interval.end ? "24:00" : format(point.date, "HH:mm")
    }
}

struct ChargeDiaryPopup: View {
    let c: PopupContext
    @ObservedObject private var model = DiaryModel.shared
    @State private var selected: Date?
    var body: some View {
        let page = Page.make(model, c.isPreview, c.previewState, c.previewExample)
        let week = Diary.week(page.now)
        let days = Diary.days(page.points, week: week)
        let index = week.firstIndex { $0.start == selected } ?? 6
        let day = week[index]
        let samples = days[index]
        let rows = Diary.sessions(samples)
        let extra = max(0, c.size.height - 568) * (rows.count < 3 ? 0.60 : 0.22)
        let tall = c.size.height >= 550
        let pad: CGFloat = tall ? 20 : 16
        let notice = page.last != nil ? page.reminder : nil
        VStack(alignment: .leading, spacing: tall ? 12 : 9) {
            HStack(spacing: 9) {
                Image(systemName: "pencil.line").font(.system(size: 21,weight: .semibold)).foregroundStyle(Paper.rust)
                Text("Charge Diary").font(.system(size: 22, weight: .bold, design: .serif))
                Spacer()
                if let p = page.last {
                    Text((page.state.current ? "Updated " : "Last seen ") + Stamp.format(p.date, page.state.current ? "HH:mm" : "MMM d, HH:mm"))
                        .font(Paper.mono(12)).foregroundStyle(page.state.current ? Paper.note : Paper.rust)
                } else {
                    Text(Stamp.format(page.now, "MMM d, yyyy")).font(Paper.mono(12)).foregroundStyle(Paper.note)
                }
            }
            Paper.rule.frame(height: 1)
            status(page).frame(height: tall ? 58 : 52)
            if let notice {
                HStack(spacing: 7) {
                    Image(systemName: "lightbulb").foregroundStyle(Paper.rust)
                    Text(notice).font(.system(size: 13, weight: .medium))
                }
            }
            HStack(spacing: 4) {
                ForEach(0..<7, id: \.self) { i in
                    dayButton(week[i], days[i], i == index, i == 6)
                }
            }.frame(height: tall ? 64 : 56)
            DayGraph(samples: samples, day: day,
                     live: !c.isPreview && index == 6 && page.state.current,
                     first: page.points.isEmpty)
                .id(day.start)
                .frame(height: c.size.height * 0.35 + extra - (notice == nil ? 0 : 22))
            SessionList(rows: rows, samples: samples, day: day, active: page.state.current && index == 6, first: page.points.isEmpty)
                .id(day.start)
        }
        .padding(pad)
        .frame(width: c.size.width, height: c.size.height, alignment: .topLeading)
        .foregroundStyle(Paper.ink)
        .background(Paper.sheet)
        .environment(\.colorScheme, .light)
    }

    @ViewBuilder func status(_ page: Page) -> some View {
        if let p = page.last {
            HStack(spacing: 18) {
                Text("\(p.level)%").font(.system(size: c.size.height >= 550 ? 50 : 44,weight: .bold, design: .rounded))
                    .tracking(-1.8)
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        Cable(attached: p.plug).frame(width: 18, height: 18)
                        Text(p.plug ? "Plugged in" : "On battery").font(.system(size: 17, weight: .semibold))
                    }
                    Text(page.summary).font(.system(size: 14, weight: .medium)).foregroundStyle(Paper.note)
                }
            }
        } else {
            HStack(spacing: 14) {
                Image(systemName: "battery.0percent").font(.system(size: 31)).foregroundStyle(Paper.rust)
                VStack(alignment: .leading, spacing: 3) {
                    Text(page.state == .ready ? "Waiting for the first reading" : page.state.tile)
                        .font(.system(size: 18,weight: .bold))
                    Text(page.state.explanation).font(.system(size: 13)).foregroundStyle(Paper.note)
                }
            }
        }
    }

    func dayButton(_ day: DateInterval, _ samples: [Reading], _ chosen: Bool, _ today: Bool) -> some View {
        Button {
            selected = today ? nil : day.start
        } label: {
            VStack(spacing: 4) {
                Text(today ? "Today" : Stamp.format(day.start, "EEE d"))
                    .font(.system(size: 12, weight: chosen ? .bold : .semibold, design: .rounded))
                    .foregroundStyle(chosen ? Paper.rust : Paper.ink)
                if samples.count <= 1 {
                    Text(samples.first.map { "\($0.level)%" } ?? "No data").font(.system(size: 11)).foregroundStyle(Paper.note)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    Recording(points: samples, interval: day, scale: .mini)
                }
            }
            .padding(.horizontal, 3).padding(.vertical, 7)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background((chosen ? Paper.red : Paper.ruling).opacity(chosen ? 0.08 : 0.055), in: RoundedRectangle(cornerRadius: 7))
            .overlay(RoundedRectangle(cornerRadius: 7).strokeBorder(chosen ? Paper.red : Paper.rule, lineWidth: chosen ? 1.6 : 0.6))
            .contentShape(Rectangle())
        }.buttonStyle(.plain)
            .accessibilityLabel(Stamp.format(day.start, "EEEE, MMMM d") + ", \(samples.count) readings")
            .accessibilityAddTraits(chosen ? .isSelected : [])
    }
}

struct DayGraph: View {
    let samples: [Reading]
    let day: DateInterval
    let live: Bool
    let first: Bool
    @State private var probe: Reading?
    var body: some View {
        VStack(spacing: 6) {
            HStack(spacing: 7) {
                Text(Stamp.format(day.start, "EEEE, MMM d")).font(.system(size: 16, weight: .bold, design: .serif))
                Spacer()
                if let probe {
                    Text(Stamp.time(probe, in: day) + "   \(probe.level)%").font(Paper.mono(13, .bold)).foregroundStyle(Paper.rust)
                    Cable(attached: probe.plug).frame(width: 16,height: 16)
                } else {
                    Swatch().frame(width: 23, height: 11)
                    Text("Plugged in").font(.system(size: 12,weight: .medium)).foregroundStyle(Paper.note)
                }
            }
            if samples.isEmpty {
                HStack(spacing: 0) {
                    Recording(points: [], interval: day, scale: .strip)
                    VStack(spacing: 7) {
                        Image(systemName: "chart.xyaxis.line").font(.system(size: 26)).foregroundStyle(Paper.rust)
                        Text(first ? "Your week starts here" : "No readings this day").font(.system(size: 17, weight: .bold, design: .serif))
                        Text(first ? "Pick a day above to explore its battery levels." : "Only time with the Dock visible is recorded.")
                            .font(.system(size: 13)).foregroundStyle(Paper.note)
                    }.fixedSize().padding(.horizontal, 18)
                    Recording(points: [], interval: day, scale: .strip)
                }.frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Paper.ruling.opacity(0.035))
                    .overlay(Rectangle().strokeBorder(Paper.rule, lineWidth: 1))
            } else {
                HStack(alignment: .top,spacing: 6) {
                    VStack(alignment: .trailing,spacing: 0) {
                        Text("100%")
                        Spacer()
                        Text("50%")
                        Spacer()
                        Text("0%")
                    }.padding(.bottom, 19)
                    VStack(spacing: 5) {
                        GeometryReader { geo in
                            Recording(points: samples, interval: day, scale: .day, live: live, probe: probe)
                                .contentShape(Rectangle())
                                .onContinuousHover { phase in
                                    switch phase {
                                    case .active(let location):
                                        let t = day.start.timeIntervalSince1970 + (location.x - 6) / max(1, geo.size.width - 12) * day.duration
                                        let nearest = samples.min { abs(Double($0.t) - t) < abs(Double($1.t) - t) }
                                        probe = nearest.flatMap { abs(Double($0.t) - t) <= 1200 ? $0 : nil }
                                    case .ended: probe = nil
                                    }
                                }
                        }
                        HStack(spacing: 0) {
                            Text("00")
                            ForEach(1..<4, id: \.self) { i in
                                Spacer()
                                Text(Stamp.format(day.start.addingTimeInterval(day.duration * Double(i) / 4), day.duration == 86400 ? "HH" : "HH:mm"))
                            }
                            Spacer()
                            Text("24")
                        }.frame(height: 14)
                    }
                }
                .foregroundStyle(Paper.note).font(Paper.mono(11))
            }
        }
    }
}

struct SessionList: View {
    let rows: [Session]
    let samples: [Reading]
    let day: DateInterval
    let active: Bool
    let first: Bool

    var body: some View {
        let total = rows.reduce(0) { $0 + $1.duration }
        VStack(alignment: .leading, spacing: 7) {
            HStack {
                Text(rows.isEmpty ? "Plug-in sessions" : "Plug-in sessions (\(rows.count))").font(.system(size: 17, weight: .bold, design: .serif))
                Spacer()
                if total > 0 {
                    Text((total < 60 ? "<1m" : Diary.duration(total / 60)) + " plugged in").font(Paper.mono(12, .semibold)).foregroundStyle(Paper.note)
                }
            }
            Paper.rule.frame(height: 1)
            if rows.isEmpty {
                HStack(spacing: 12) {
                    Cable(attached: false).frame(width: 23, height: 23)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(first ? "No sessions yet" : "No plug-ins recorded").font(.system(size: 14, weight: .semibold))
                        Text("Highlighted stretches appear here with times and levels.").font(.system(size: 13)).foregroundStyle(Paper.note)
                    }
                }.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            } else {
                GeometryReader { g in
                    let visible = max(1, min(CGFloat(rows.count), floor(g.size.height / 26)))
                    let height = min(48, floor(g.size.height / visible))
                    ScrollView {
                        LazyVStack(spacing: 0) {
                            ForEach(rows, id: \.start.t) { row in
                                line(row).frame(height: height)
                            }
                        }.padding(.trailing, 5)
                    }
                }
            }
        }
    }

    func line(_ row: Session) -> some View {
        let current = active && row.end == samples.last
        let a = Stamp.time(row.start, in: day)
        let b = current ? "Now" : Stamp.time(row.end, in: day)
        let single = row.duration == 0
        return HStack(spacing: 8) {
            Cable(attached: true).frame(width: 15,height: 15)
            Text(single && !current ? a : a + " – " + b)
                .frame(width: 125,alignment: .leading)
                .foregroundStyle(current ? Paper.rust : Paper.ink)
            Spacer(minLength: 0)
            Text(single ? "\(row.start.level)%" : "\(row.start.level)% → \(row.end.level)%")
            Spacer(minLength: 0)
            Text(single ? "1 reading" : (row.duration < 60 ? "<1m" : Diary.duration(row.duration / 60)))
                .frame(width: 80, alignment: .trailing).foregroundStyle(Paper.note)
        }
        .font(Paper.mono(13, .semibold))
        .overlay(alignment: .bottom) { Paper.ruling.opacity(0.23).frame(height: 0.6) }
    }
}
