import SwiftUI

struct EnergySeries {
    let end: Int
    let scores: [Int?]
    init(_ book: Journal, end: Int) {
        self.end = end
        scores = ((end-7)...end).map { book.entries[$0]?.energy }
    }
    func height(_ score: Int) -> Double { Double(5-score)/4 }
}

extension ReviewPopup {
    func arrow(_ next: Bool, enabled: Bool) -> some View {
        Button { chartEnd = (chartEnd ?? current) + (next ? 8 : -8) } label: {
            Image(systemName: next ? "chevron.right" : "chevron.left")
                .frame(width: 26*s,height: 26*s).contentShape(Rectangle())
        }.disabled(!enabled).accessibilityLabel(next ? "Next eight weeks" : "Previous eight weeks")
    }
    var archive: some View {
        let ids = book.issues
        let end = chartEnd ?? current
        let start = min(spread, max(0,(ids.count-1)/2)*2)
        let series = EnergySeries(book, end: end)
        return VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 4*s) {
                Text("Energy").font(headline(21*s))
                Text("1–5").font(.system(size: 12*s)).foregroundStyle(graphite)
                Spacer()
                Text("Through " + Week().stamp(end, short: true) + ", " + String(Week().calendar.component(.year, from: Week().date(end)))).font(.system(size: 12*s)).foregroundStyle(graphite)
                arrow(false,enabled: (ids.last ?? current) < end-7)
                arrow(true,enabled: end < current)
            }.frame(height: 44*s)
            if series.scores.allSatisfy({ $0 == nil }) {
                Text("Rate your energy to see the eight-week trend.")
                    .font(headline(15*s,bold: false)).foregroundStyle(graphite)
                    .frame(maxWidth: .infinity).frame(height: 74*s)
            } else {
                chart(series).frame(height: 86*s)
            }
            Rectangle().fill(ink.opacity(0.25)).frame(height: 1).padding(.top, 12*s)
            HStack {
                Text("Issues").font(headline(24*s))
                Spacer()
                if !ids.isEmpty {
                    Text(start+1 == ids.count ? "\(ids.count) of \(ids.count)" : "\(start+1)–\(start+2) of \(ids.count)").foregroundStyle(graphite)
                    Button { flipIssues(to: start-2) } label: {
                        Image(systemName: "chevron.left").frame(width: 26*s,height: 26*s).contentShape(Rectangle())
                    }.disabled(start == 0).accessibilityLabel("Newer issues")
                    Button { flipIssues(to: start+2) } label: {
                        Image(systemName: "chevron.right").frame(width: 26*s,height: 26*s).contentShape(Rectangle())
                    }.disabled(start+2 >= ids.count).accessibilityLabel("Older issues")
                }
            }.frame(height: 48*s)
            if ids.isEmpty {
                VStack(spacing: 10*s) {
                    Woodcut(seed: 6).frame(width: 150*s,height: 100*s)
                    Text("Your first issue starts with a win.").font(headline(19*s))
                    action("Review this week","arrow.right") { selected = nil; screen = .write }
                }.frame(maxWidth: .infinity,maxHeight: .infinity)
            } else {
                ZStack {
                    HStack(spacing: 14*s) {
                        ForEach(ids.dropFirst(start).prefix(2),id: \.self) { id in
                            if let issue = book.entries[id] {
                                Button { selected = id; screen = .read } label: { cover(issue, id: id) }
                            }
                        }
                        if ids.count == start+1 { Color.clear.frame(maxWidth: .infinity) }
                    }.id(start).transition(transition)
                }.frame(maxHeight: .infinity).clipped()
            }
        }
    }
    func chart(_ series: EnergySeries) -> some View {
        GeometryReader { proxy in
            let width = proxy.size.width/8
            let chartHeight = proxy.size.height - 48*s
            ZStack(alignment: .topLeading) {
                Path { path in
                    for i in 1..<8 {
                        if let a = series.scores[i-1], let b = series.scores[i] {
                            path.move(to: CGPoint(x: (CGFloat(i)-0.5)*width, y: 21*s+series.height(a)*chartHeight))
                            path.addLine(to: CGPoint(x: (CGFloat(i)+0.5)*width, y: 21*s+series.height(b)*chartHeight))
                        }
                    }
                }.stroke(tomato, lineWidth: 2*s)
                ForEach(0..<8) { i in
                    let x = (CGFloat(i)+0.5)*width
                    let date = Week().stamp(series.end-7+i, short: true)
                    if let score = series.scores[i] {
                        let y = 21*s + series.height(score)*chartHeight
                        Circle().fill(tomato).frame(width: 8*s,height: 8*s).position(x: x, y: y)
                        Text("\(score)").font(.system(size: 12*s,weight: .bold)).position(x: x,y: y-14*s)
                    }
                    Text(date).font(.system(size: max(11,11*s))).foregroundStyle(graphite)
                        .position(x: x,y: proxy.size.height-8*s)
                }
            }
        }
    }
    func cover(_ issue: Entry, id: Int) -> some View {
        VStack(alignment: .leading,spacing: 6*s) {
            HStack {
                kicker("No. " + Week().number(id)).foregroundStyle(tomato)
                Spacer()
                Text(Week().stamp(id, short: true) + ", " + String(Week().calendar.component(.year, from: Week().date(id))))
                    .font(.system(size: 11*s,weight: .medium))
            }
            Rectangle().fill(ink).frame(height: 1)
            Text(issue.title).font(headline(18*s)).tracking(-0.55*s)
                .lineLimit(2).multilineTextAlignment(.leading).frame(maxWidth: .infinity, alignment: .leading)
            Woodcut(seed: issue.seed).frame(maxWidth: .infinity, maxHeight: .infinity)
            HStack {
                Text(issue.finished ? "Week Review" : "Draft").font(headline(13*s))
                Spacer()
                Image(systemName: "arrow.up.right")
            }
        }.padding(12*s).frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(.white.opacity(0.5))
            .overlay(Rectangle().strokeBorder(ink.opacity(0.3)))
    }
    var reader: some View {
        VStack(spacing: 0) {
            HStack {
                kicker("Issue " + Week().number(key)).foregroundStyle(tomato)
                Spacer()
                kicker(Week().stamp(key))
            }.frame(height: 44*s)
            ScrollView {
                VStack(alignment: .leading,spacing: 17*s) {
                    HStack(spacing: 16*s) {
                        Text(entry.title).font(headline(27*s)).tracking(-0.8*s).lineLimit(3)
                            .frame(maxWidth: .infinity,alignment: .leading)
                        Woodcut(seed: entry.seed).frame(width: 145*s,height: 100*s)
                    }
                    ForEach(0..<5) { i in
                        let title = ["Wins","Problems","Lessons","Energy","Next week"][i]
                        let values = [entry.wins, entry.problems, entry.lesson,
                                      entry.energy.map { "\($0) out of 5" } ?? "",
                                      entry.goals.enumerated().map { "\($0.offset+1). " + ($0.element.clean.isEmpty ? "Open" : $0.element.clean) }.joined(separator:"\n")]
                        VStack(alignment: .leading,spacing: 6*s) {
                            kicker(title).foregroundStyle(tomato)
                            Text(values[i].clean.isEmpty ? "No entry" : values[i].clean)
                                .font(headline(16*s,bold: false)).lineSpacing(4*s).textSelection(.enabled)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }.padding(.bottom,12*s)
            }
            Rectangle().fill(ink.opacity(0.25)).frame(height: 1)
            HStack(spacing: 14*s) {
                Button { screen = .issues } label: { Label("Issues",systemImage: "books.vertical").frame(height: 30*s) }
                Spacer()
                saveStatus
                action(entry.finished ? "Edit" : "Resume","pencil") {
                    store.edit(key) { item in
                        if item.finished { item.page = 0 }
                        item.finished = false
                    }
                    screen = .write
                }
            }.padding(.top, 14*s)
        }
    }
}
