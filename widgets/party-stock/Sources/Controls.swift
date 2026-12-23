import SwiftUI

struct Enamel: ButtonStyle {
    var fill: Color = lagoon
    var active = false
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(face(13))
            .foregroundStyle(active ? deep : cream)
            .padding(.horizontal,12).frame(height:33)
            .background {
                RoundedRectangle(cornerRadius:10)
                    .fill(LinearGradient(colors:[fill,fill.opacity(0.85)],startPoint:.top,endPoint:.bottom))
                    .overlay(RoundedRectangle(cornerRadius:10).strokeBorder(.white.opacity(0.18)))
                    .shadow(color:.black.opacity(0.23),radius:1,y:2)
            }
            .opacity(configuration.isPressed ? 0.66 : 1)
            .contentShape(Rectangle())
    }
}

extension View {
    func well(_ radius:CGFloat = 14) -> some View {
        background(RoundedRectangle(cornerRadius:radius).fill(deep.opacity(0.65))
            .overlay(RoundedRectangle(cornerRadius:radius).strokeBorder(foam.opacity(0.19))))
    }
}

struct Quantity: View {
    let key: Field
    @Binding var input: String
    var unit = ""
    func step(_ d:Int) -> some View {
        let n = key.parse(input) ?? key.parse(key.initial) ?? 0
        return Button {
            input = key.format(min(key.limits.upperBound,max(key.limits.lowerBound,n+d)))
        } label: {
            Image(systemName:d < 0 ? "minus":"plus").font(.system(size:11,weight:.heavy))
                .frame(width:26,height:29).foregroundStyle(foam)
                .background(lagoon,in:RoundedRectangle(cornerRadius:7))
        }.buttonStyle(.plain).accessibilityLabel((d < 0 ? "Decrease ":"Increase ") + key.title)
            .disabled(!key.limits.contains(n+d) && key.parse(input) != nil)
    }
    var body: some View {
        VStack(spacing:5) {
            Text(key.title + unit).font(face(12)).foregroundStyle(foam)
            HStack(spacing:1) {
                step(-1)
                TextField("",text:$input)
                    .textFieldStyle(.plain).font(face(16)).multilineTextAlignment(.center)
                    .foregroundStyle(key.parse(input) == nil ? coral : cream)
                    .accessibilityLabel(key.title + unit)
                    .help(key.hint)
                step(1)
            }.padding(3).well(9)
        }.frame(maxWidth:.infinity)
    }
}

struct DateBoard: View {
    let selected: PartyDay
    let today: PartyDay
    let choose: (PartyDay) -> Void
    @State private var cursor: PartyDay
    init(_ selected: PartyDay,today: PartyDay, choose:@escaping (PartyDay)->Void) {
        self.selected = selected
        self.today = today
        self.choose = choose
        _cursor = State(initialValue:selected)
    }
    func arrow(_ delta: Int) -> some View {
        Button { cursor = cursor.shifted(delta) } label: {
            Image(systemName:"chevron." + (delta > 0 ? "right":"left") + (abs(delta) == 12 ? ".2" : ""))
        }.buttonStyle(Enamel()).disabled(cursor.shifted(delta) == cursor)
            .accessibilityLabel((delta > 0 ? "Next ":"Previous ") + (abs(delta) == 12 ? "year":"month"))
    }
    var body: some View {
        VStack(spacing:8) {
            HStack(spacing:7) {
                arrow(-12)
                arrow(-1)
                Text("\(cursor.monthName) \(String(cursor.year))").font(face(17)).frame(maxWidth:.infinity)
                arrow(1)
                arrow(12)
            }
            LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:3),count:7),spacing:3) {
                ForEach(["Mon","Tue","Wed","Thu","Fri","Sat","Sun"],id:\.self) { d in
                    Text(d).font(face(12)).foregroundStyle(foam).frame(height:24)
                }
                ForEach(0..<42,id:\.self) { index in
                    let n = index-cursor.offset+1
                    if n >= 1 && n <= cursor.days {
                        let day = PartyDay(year:cursor.year,month:cursor.month,day:n)
                        Button { choose(day) } label: {
                            Text(String(n)).font(face(15)).frame(maxWidth:.infinity).frame(height:35)
                                .foregroundStyle(day == selected ? deep:cream)
                                .background(day == selected ? gold : lagoon,in:RoundedRectangle(cornerRadius:9))
                                .overlay(RoundedRectangle(cornerRadius:9).strokeBorder(day == today ? mint : .clear,lineWidth:2))
                        }.buttonStyle(.plain).accessibilityLabel(day.long)
                    } else { Color.clear.frame(height:35) }
                }
            }
            Button("Today") { choose(today) }.buttonStyle(Enamel())
        }.padding(12).well()
    }
}

struct Illustration: View {
    var item: Supply
    var body: some View {
        Canvas { g, _ in
            g.translateBy(x:20,y:20)
            switch item {
            case .soft,.wine,.beer:
                g.rotate(by:.degrees(13))
                g.translateBy(x:0,y:18)
                g.scaleBy(x:0.66,y:0.54)
                Metal.bottle(&g,kind:item == .beer ? 2 : item == .wine ? 1:0,small:false)
            case .ice:
                g.translateBy(x:-6,y:5)
                g.rotate(by:.degrees(-18))
                Metal.cube(&g)
                g.translateBy(x:14,y:-5)
                g.rotate(by:.degrees(43))
                Metal.cube(&g)
            case .food:
                g.fill(Metal.oval(-18,1,36,15),with:.color(foam))
                g.fill(Metal.oval(-18,-2,36,15),with:.color(cream))
                g.fill(Metal.box(-12,-3,24,11,4),with:.color(ink(0xCE7632)))
                g.fill(Metal.oval(-12,-6,24,11),with:.color(gold))
                g.fill(Metal.oval(-8,-8,17,9),with:.color(mint))
                g.fill(Metal.oval(-6,-12,12,11),with:.color(ink(0xFF5844)))
                g.fill(Metal.oval(-4,-10,4,3),with:.color(cream))
                g.fill(Metal.box(-1,-18,2,8,1),with:.color(gold))
            }
        }.frame(width:40,height:40).accessibilityHidden(true)
    }
}

// A string of cloth pennants across the empty party table.
struct Pennants: View {
    var body: some View {
        Canvas { g,size in
            let w = size.width
            func point(_ t: Double) -> CGPoint { CGPoint(x:t*w,y:6+148*t*(1-t)) }
            var cord = Path()
            cord.move(to:point(0))
            cord.addQuadCurve(to:point(1),control:CGPoint(x:w/2,y:80))
            g.stroke(cord,with:.color(cream),lineWidth:2)
            for i in 0..<10 {
                let t = (Double(i)+0.5)/10
                let a = point(t-0.036), b = point(t+0.036)
                let x = point(t).x+(t-0.5)*20, y = point(t).y+40
                g.fill(Metal.shape([(a.x,a.y),(x,y),(b.x,b.y)]),with:.color([coral,gold,mint,cream][i%4]))
                g.fill(Metal.shape([(b.x,b.y),(x,y),(point(t).x,point(t).y)]),with:.color(deep.opacity(0.14)))
            }
        }.frame(height:90).accessibilityHidden(true)
    }
}
