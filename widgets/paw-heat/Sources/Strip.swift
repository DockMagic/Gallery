import SwiftUI

struct Strip: View {
    let list: [Hour]
    let forecast: Forecast
    let limits: Limits
    @Binding var selection: Date?
    let chosen: Hour
    @Environment(\.accessibilityReduceMotion) var reduce
    static func index(_ x: CGFloat, width: CGFloat, count: Int) -> Int? {
        guard width > 0, width.isFinite, x.isFinite, count > 0, count <= 150 else { return nil }
        return min(count-1,Int(min(1,max(0,x/width))*CGFloat(count)))
    }
    var body: some View {
        GeometryReader { geo in
            let width = geo.size.width
            let step = width / CGFloat(max(1,list.count))
            HStack(spacing:0) {
                ForEach(list) { point in
                    let hot = limits.careful(point)
                    let active = chosen == point
                    VStack(spacing:4) {
                        ZStack(alignment:.bottom) {
                            RoundedRectangle(cornerRadius:5).fill(Color.lagoon)
                            RoundedRectangle(cornerRadius:4)
                                .fill(hot ? Color.coral : (point.daylight ? Color.honey : Color(0x61989e)))
                                .frame(height:6+min(44,point.sun/22))
                            if hot {
                                Text("!").font(.system(size:12,weight:.heavy,design:.rounded))
                                    .foregroundStyle(Color.harbor).padding(.bottom,3)
                            }
                        }
                        .frame(width:max(2,step-4),height:52)
                        Text(String(forecast.clock(point.date).prefix(2)))
                            .font(.system(size:10,weight:.bold,design:.rounded)).monospacedDigit()
                            .foregroundStyle(active ? Color.honey : Color.mist)
                    }.frame(width:step)
                }
            }
            .overlay(alignment:.topLeading) {
                if let i = list.firstIndex(of:chosen) {
                    RoundedRectangle(cornerRadius:6)
                        .strokeBorder(Color.paper,lineWidth:2)
                        .frame(width:step,height:56)
                        .offset(x:step*CGFloat(i),y:-2)
                        .animation(reduce ? nil : .easeOut(duration:0.16),value:i)
                }
            }
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance:0).onChanged { g in
                if let i = Self.index(g.location.x,width:width,count:list.count), list[i].date != selection {
                    selection = list[i].date
                }
            })
            .accessibilityElement(children:.ignore)
            .accessibilityLabel("Forecast hour")
            .accessibilityValue("\(forecast.clock(chosen.date)), \(chosen.temperature), \(chosen.light), \(limits.careful(chosen) ? "Careful" : "Hand test")")
            .accessibilityAdjustableAction { direction in
                guard let i = list.firstIndex(of:chosen) else { return }
                let j = i + (direction == .increment ? 1 : -1)
                if list.indices.contains(j) { selection = list[j].date }
            }
        }.frame(height:69)
    }
}
