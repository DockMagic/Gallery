import SwiftUI

struct Press: ButtonStyle {
    var active = false
    var bordered = true
    func makeBody(configuration c: Configuration) -> some View {
        c.label.font(type(15,true))
            .foregroundStyle(active ? cream : teal)
            .padding(.horizontal,bordered ? 7 : 4)
            .frame(minHeight:29)
            .background {
                let shape = RoundedRectangle(cornerRadius:5)
                shape.fill(active ? teal : c.isPressed ? ochre.opacity(0.32) : cream.opacity(bordered ? 0.46 : 0))
                    .overlay(shape.strokeBorder(active ? ink.opacity(0.48) : ochre.opacity(bordered ? 0.74 : 0),lineWidth:0.85))
            }.contentShape(Rectangle()).opacity(c.isPressed ? 0.65 : 1)
    }
}
struct Arrow: View {
    let next: Bool
    let label: String
    var disabled: Bool = false
    let action: () -> Void
    var body: some View {
        Button(action:action) {
            Image(systemName:next ? "chevron.right" : "chevron.left").font(.system(size:12,weight:.bold)).frame(width:14)
        }.buttonStyle(Press()).disabled(disabled).opacity(disabled ? 0.35 : 1).accessibilityLabel(label)
    }
}

struct MonthPicker: View {
    let selected,today: Int
    let logged: Set<Int>
    let choose: (Int) -> Void
    let close: () -> Void
    @State private var page: Int?
    var body: some View {
        let start = page ?? Days.first(selected)
        let monthEnd = Days.shiftMonth(start,1)
        let offset = (Days.calendar.component(.weekday,from:Days.date(start))+5)%7
        VStack(spacing:10) {
            HStack {
                Arrow(next:false,label:"Previous month",disabled:start <= Days.range.lowerBound) { page = Days.shiftMonth(start,-1) }
                Spacer()
                Text(Days.label(start,"MMMM yyyy")).font(type(20,true))
                Spacer()
                Arrow(next:true,label:"Next month",disabled:monthEnd > today) { page = monthEnd }
            }
            Rule()
            LazyVGrid(columns:Array(repeating:GridItem(.fixed(34),spacing:4),count:7),spacing:6) {
                ForEach(["Mo","Tu","We","Th","Fr","Sa","Su"],id:\.self) { Text($0).font(scriptFont(15)).foregroundStyle(umber) }
                ForEach(0..<42,id:\.self) { i in
                    let day = start+i-offset
                    if day < start || day >= monthEnd {
                        Color.clear.frame(height:29)
                    } else {
                        Button { choose(day) } label: {
                            Text("\(day-start+1)").frame(width:25)
                        }.buttonStyle(Press(active:day == selected,bordered:false))
                            .disabled(day > today).opacity(day > today ? 0.32 : 1)
                            .overlay(alignment:.bottom) {
                                if logged.contains(day) { Circle().fill(day == selected ? cream : rust).frame(width:4,height:4).padding(.bottom,1) }
                            }
                    }
                }
            }
            HStack {
                Button("Cancel",action:close)
                Spacer()
                Button("Today") { choose(today) }
            }.buttonStyle(Press())
        }.padding(22).frame(width:320,height:376).background(Vellum())
    }
}

struct Replay: View {
    let end,day,today: Int
    let logged: Set<Int>
    let move: (Int) -> Void
    let calendar: () -> Void
    var body: some View {
        VStack(spacing:0) {
            HStack {
                Arrow(next:false,label:"Previous day",disabled:day <= Days.range.lowerBound) { move(day-1) }
                Button(action:calendar) {
                    HStack {
                        Image(systemName:"calendar").font(.system(size:12))
                        Text(Days.label(day,"EEE, d MMM yyyy"))
                    }
                }.buttonStyle(Press(bordered:false))
                Arrow(next:true,label:"Next day",disabled:day >= today) { move(day+1) }
                Spacer()
                Text("Drag to replay").font(scriptFont(15)).foregroundStyle(umber)
                Button("Today") { move(today) }.buttonStyle(Press(active:today == day))
            }
            GeometryReader { geo in
                let length = max(1,geo.size.width-18)
                ZStack(alignment:.leading) {
                    Canvas { g,s in
                        let y = s.height/2
                        g.fill(Path(CGRect(x:9,y:y-0.5,width:length,height:1)),with:.color(umber))
                        for i in 0...56 {
                            let x = 9+length*CGFloat(i)/56
                            let tick: CGFloat = i%7 == 0 ? 7 : 3
                            g.fill(Path(CGRect(x:x-0.5,y:y-tick,width:1,height:tick*2)),with:.color(umber))
                            if logged.contains(end-56+i) {
                                g.fill(Path(ellipseIn:CGRect(x:x-3,y:y-3,width:6,height:6)),with:.color(rust))
                            }
                        }
                    }
                    Circle().fill(teal).frame(width:16,height:16)
                        .overlay(Circle().strokeBorder(cream,lineWidth:1).padding(3))
                        .offset(x:1+length*CGFloat(day-end+56)/56)
                }.contentShape(Rectangle()).gesture(DragGesture(minimumDistance:0).onChanged { value in
                    let fraction = min(1,max(0,(value.location.x-9)/length))
                    move(end-56+Int((fraction*56).rounded()))
                })
                .accessibilityElement().accessibilityLabel("Replay day").accessibilityValue(Days.label(day))
                .accessibilityAdjustableAction { move(day+($0 == .increment ? 1 : -1)) }
            }.frame(height:24)
            HStack {
                Text(Days.label(end-56,"d MMM"))
                Spacer()
                Text("Red dots mark logged days")
                Spacer()
                Text(Days.label(end,"d MMM"))
            }.font(type(13)).foregroundStyle(umber)
        }
    }
}
