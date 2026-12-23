import SwiftUI

struct IceButton: ButtonStyle {
    var primary = false
    var danger = false
    var small = false
    @Environment(\.isEnabled) var enabled
    func makeBody(configuration: Configuration) -> some View {
        let colors = primary ? [Color(ice:0x198ac7),.sea,Color(ice:0x00538d)] : [Color.white,Color(ice:0xd9f2ff)]
        configuration.label.font(face(small ? 12:13,.bold)).lineLimit(1)
            .foregroundStyle(danger ? Color.amber : primary ? .white : .ink)
            .padding(.horizontal,small ? 9:13).frame(minHeight:small ? 27:34)
            .background {
                RoundedRectangle(cornerRadius:9)
                    .fill(LinearGradient(colors:colors,startPoint:.top,endPoint:.bottom))
                    .overlay(RoundedRectangle(cornerRadius:9).strokeBorder(primary ? .white.opacity(0.42):.white,lineWidth:1.2))
                    .shadow(color:.ink.opacity(0.32),radius:0.6,y:1.5)
                    .shadow(color:.sea.opacity(0.13),radius:3,y:2)
            }.contentShape(Rectangle()).brightness(configuration.isPressed ? -0.09 : 0)
            .opacity(enabled ? 1:0.5)
    }
}
extension View {
    func well() -> some View {
        padding(.horizontal,11).frame(minHeight:35)
            .background(RoundedRectangle(cornerRadius:9).fill(LinearGradient(colors:[Color(ice:0xe3f4fb),.white],startPoint:.top,endPoint:.bottom))
                .overlay(RoundedRectangle(cornerRadius:9).strokeBorder(Color(ice:0x8fbacd))))
    }
    func frostText() -> some View {
        textFieldStyle(.plain).font(face(14,.medium)).foregroundStyle(Color.ink).tint(.sea)
    }
}

struct BinRow: View {
    var bin: Drawer
    var items: [Frozen]
    var selected: Bool
    var basket: Bool
    var select: () -> Void
    var edit: () -> Void
    var body: some View {
        ZStack(alignment:.bottom) {
            Button(action:select) {
                ZStack(alignment:.bottom) {
                    IceBin(foods:items,opening:selected ? 1:0,focus:selected,basket:basket)
                    HStack(spacing:7) {
                        Eyelet()
                        VStack(alignment:.leading,spacing:0) {
                            Text(bin.name).font(face(14,.bold)).lineLimit(1).minimumScaleFactor(0.78)
                            Text(units(items.count,"item"))
                                .font(face(11,.semibold)).foregroundStyle(Color.slate).lineLimit(1).minimumScaleFactor(0.91)
                        }
                        Spacer(minLength:0)
                    }
                    .padding(.horizontal,7).frame(height:36)
                    .background(Paper()).rotationEffect(.degrees(-1.3))
                    .padding(.leading,36).padding(.trailing,43).padding(.bottom,8)
                }
                .contentShape(Rectangle())
            }.buttonStyle(.plain).help("Show items in \(bin.name)")
            .overlay(ColdBreath(open:selected))
            Button(action:edit) {
                Image(systemName:"pencil").font(face(14,.bold))
                    .frame(width:26,height:26).background(.white.opacity(0.87),in:Circle())
            }.buttonStyle(.plain).padding(.bottom,12).frame(maxWidth:.infinity,alignment:.trailing)
             .padding(.trailing,10).help("Rename or delete \(bin.name)").accessibilityLabel("Edit \(bin.name)")
        }
        .frame(height:selected ? 138:98)
    }
}

struct DatePage: View {
    @Binding var chosen: Day
    let today: Day
    @State private var page: Day
    init(chosen: Binding<Day>,today: Day) {
        _chosen = chosen
        self.today = today
        _page = State(initialValue:chosen.wrappedValue.first)
    }
    func arrow(_ n: Int, _ label: String, _ symbol: String) -> some View {
        let target = page.adding(n,.month)
        return Button { page = target } label: { Image(systemName:symbol).frame(width:12) }
            .buttonStyle(IceButton(small:true)).disabled(target>today || page.year == 1 && page.month+n < 1)
            .accessibilityLabel(label).help(label)
    }
    var body: some View {
        VStack(spacing:8) {
            HStack(spacing:5) {
                arrow(-12,"Previous year","chevron.left.2")
                arrow(-1,"Previous month","chevron.left")
                Text("\(page.monthName) \(String(page.year))").font(face(14,.heavy)).frame(maxWidth:.infinity)
                arrow(1,"Next month","chevron.right")
                arrow(12,"Next year","chevron.right.2")
            }
            let start = (Day.calendar.component(.weekday,from:page.date ?? Date())+5)%7
            let length = Day.calendar.range(of:.day,in:.month,for:page.date ?? Date())?.count ?? 0
            LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:2),count:7),spacing:4) {
                ForEach(["Mo","Tu","We","Th","Fr","Sa","Su"],id:\.self) { name in
                    Text(name).font(face(11,.bold)).foregroundStyle(Color.slate)
                }
                ForEach(0..<42,id:\.self) { i in
                    let day = Day(page.year,page.month,i-start+1)
                    if i>=start && i<start+length {
                        Button { chosen = day } label: {
                            Text(String(day.day)).font(face(13,.bold))
                                .foregroundStyle(day == chosen ? Color.white : .ink)
                                .frame(maxWidth:.infinity,minHeight:30)
                                .background(day == chosen ? Color.sea : .white.opacity(0.65),in:RoundedRectangle(cornerRadius:7))
                        }.buttonStyle(.plain).disabled(day>today).opacity(day>today ? 0.32:1)
                            .accessibilityLabel(day.label)
                    } else { Color.clear.frame(height:30) }
                }
            }
            HStack {
                Button("Today") { chosen = today; page = today.first }.buttonStyle(IceButton(small:true))
                Spacer()
                Text(chosen.label).font(face(13,.bold))
            }
        }.padding(12)
        .background(.white.opacity(0.46),in:RoundedRectangle(cornerRadius:15))
    }
}

