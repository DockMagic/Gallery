import SwiftUI

struct PriceChart: View {
    let plan: Schedule
    let day: Int
    let preview: Bool
    let loading: Bool
    let issue: String?
    let select: (Date) -> Void
    let finished: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var hovered: Date?
    @State private var grip: Int?
    private var hours: [Date] { plan.days[day] }
    private var prices: [Double] { hours.compactMap { plan.rates[$0] } }

    var body: some View {
        VStack(spacing: 0) {
            Rectangle().frame(height: 1.5)
            HStack(alignment: .firstTextBaseline,spacing: 9) {
                Text(day == 0 ? "Today" : "Tomorrow").font(Ink.font(18))
                Text(plan.market.format(hours[0],"EEE d MMM")).foregroundStyle(Ink.gray)
                Spacer(minLength: 4)
                if let date = hovered, let price = plan.rates[date] {
                    Text(plan.market.hour(date) + "    " + priceText(price) + " ¢/kWh").font(Ink.font(14))
                } else if let low = prices.min(), let high = prices.max() {
                    Circle().fill(Ink.color(plan.level(low))).frame(width: 8,height: 8).alignmentGuide(.firstTextBaseline) { $0.height }
                    Text("Low " + priceText(low))
                    Circle().fill(Ink.color(plan.level(high))).frame(width: 8,height: 8).alignmentGuide(.firstTextBaseline) { $0.height }.padding(.leading,5)
                    Text("High " + priceText(high))
                }
            }.frame(height: 32)
            if prices.isEmpty {
                placeholder
            } else {
                GeometryReader { g in
                    let step = g.size.width / CGFloat(hours.count)
                    let height = g.size.height-24
                    ZStack(alignment: .topLeading) {
                        columns(step, height)
                        selection(step, height)
                    }
                    .frame(width: g.size.width,height: g.size.height,alignment: .topLeading)
                    .contentShape(Rectangle())
                    .onContinuousHover { phase in
                        if case let .active(point) = phase {
                            let date = hours[max(0,min(hours.count-1,Int(point.x/step)))]
                            if date != hovered { hovered = date }
                        } else { hovered = nil }
                    }
                    .gesture(DragGesture(minimumDistance: 0)
                        .onChanged { drag in
                            let origin = Int(floor(drag.startLocation.x/step))
                            if grip == nil {
                                let startIndex = plan.selected.map { Int($0.timeIntervalSince(hours[0])/3600) } ?? -100
                                grip = (startIndex..<(startIndex+plan.length)).contains(origin) ? origin-startIndex : 0
                            }
                            let y = drag.location.y
                            let row = y < -17 ? 0 : y > g.size.height+17 ? 1 : day
                            let columns = plan.days[row].count
                            let index = row == day ? origin + Int((drag.translation.width/step).rounded())
                                : Int(floor(drag.location.x*CGFloat(columns)/g.size.width))
                            let clamped = min(columns-1,max(0,index))
                            if let target = plan.snap(day: row,column: clamped,grip: grip ?? 0),
                               target != plan.selected { select(target) }
                        }
                        .onEnded { _ in grip = nil; finished() })
                }
            }
        }
    }

    private var placeholder: some View {
        let pending = day == 1 && issue == nil && !loading
        let title = loading ? "Loading prices" : pending ? "Waiting for tomorrow’s prices" : issue ?? "No prices yet"
        let subtitle = loading ? "Checking the hourly market feed" : pending ? "New hours will appear after publication" : "Use the refresh button to check again"
        return HStack(spacing: 14) {
            Image(systemName: loading ? "bolt.horizontal" : pending ? "clock" : "bolt.slash")
                .font(.system(size: 26,weight: .medium))
            VStack(alignment: .leading,spacing: 3) {
                Text(title).font(Ink.font(16))
                Text(subtitle).font(Ink.font(13,bold: false)).foregroundStyle(Ink.gray)
            }
        }.frame(maxWidth: .infinity,maxHeight: .infinity)
            .background(Ink.black.opacity(0.045)).padding(.bottom,10)
    }

    private func columns(_ step: CGFloat, _ height: CGFloat) -> some View {
        let bottom = min(0,plan.low)
        let scale = (height-19)/max(0.001,max(0,plan.high)-bottom)
        let zero = height+bottom*scale-3
        return HStack(spacing: 0) {
            ForEach(Array(hours.enumerated()),id: \.element) { i,date in
                let current = plan.current == date
                let hour = plan.market.calendar.component(.hour,from: date)
                let price = plan.rates[date]
                let label = String(format:"%02d",hour)
                VStack(spacing: 0) {
                    ZStack(alignment: .top) {
                        if let price {
                            let barHeight = max(3,abs(price)*scale)
                            RisingBar(index: i, instant: preview || reduce, color: Ink.color(plan.level(price)),
                                      negative: price < 0)
                                .id(plan.fetched)
                                .frame(width: step-4,height: barHeight)
                                .opacity(date < plan.current ? 0.47 : 1)
                                .offset(y: price < 0 ? zero : zero-barHeight)
                        } else {
                            Text("×").foregroundStyle(Ink.gray).offset(y: height*0.5)
                        }
                        if bottom < 0 && price != nil {
                            Rectangle().frame(width: step-3,height: 1.5).offset(y: zero)
                        }
                    }.frame(width: step,height: height,alignment: .top)
                    Group {
                        if current || hovered == date {
                            Text(label).foregroundStyle(Ink.paper).frame(width: step-1,height: 17).background(Ink.black)
                        } else if hour % 3 == 0 || i == hours.count-1 {
                            Text(label).foregroundStyle(Ink.gray)
                        } else {
                            Rectangle().fill(Ink.line).frame(width: 1.5,height: 4)
                        }
                    }.frame(width: step,height: 22)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(label + " hours, " + (price.map { priceText($0) + " cents per kilowatt-hour" } ?? "unavailable"))
            }
        }
    }

    @ViewBuilder
    private func selection(_ step: CGFloat, _ height: CGFloat) -> some View {
        if let start = plan.selected {
            let index = Int(start.timeIntervalSince(hours[0])/3600)
            let left = max(0,index)
            let right = min(hours.count,index+plan.length)
            if right > left {
                let width = CGFloat(right-left)*step
                ZStack(alignment: .top) {
                    Rectangle().strokeBorder(Ink.black,lineWidth: 2)
                    Rectangle().fill(Ink.black).frame(height: 12)
                    HStack(spacing: 2) {
                        ForEach(0..<3,id: \.self) { _ in
                            Rectangle().fill(Ink.paper).frame(width: 1.5,height: 6)
                        }
                    }.padding(.top,3)
                }
                .frame(width: width,height: height)
                .offset(x: CGFloat(left)*step)
                .animation(reduce || preview ? nil : .spring(response: 0.2,dampingFraction: 0.88),value: left)
                .animation(reduce || preview ? nil : .easeOut(duration: 0.14),value: right-left)
            }
        }
    }
}

private struct RisingBar: View {
    let index: Int
    let instant: Bool
    let color: Color
    let negative: Bool
    @State private var up = false
    var body: some View {
        Rectangle().fill(color)
            .scaleEffect(x: 1,y: up || instant ? 1 : 0,anchor: negative ? .top : .bottom)
            .onAppear {
                if !instant {
                    withAnimation(.easeOut(duration: 0.32).delay(Double(index)*0.016)) { up = true }
                }
            }
    }
}
