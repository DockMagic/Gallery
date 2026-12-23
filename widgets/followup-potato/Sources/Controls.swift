import SwiftUI

enum Finish { case gold, clay, quiet, danger, green }
struct KitchenStyle:ButtonStyle {
    var finish:Finish = .clay
    var big = false
    @Environment(\.isEnabled) var enabled
    func makeBody(configuration:Configuration) -> some View {
        let filled = finish == .gold || finish == .green
        let top:Color = finish == .gold ? Color(0xffdd90) : finish == .green ? .mintLeaf : Color(0x59404a)
        let base:Color = finish == .gold ? Color(0xffaf4c) : finish == .green ? Color(0x56b599) : Color(0x402d37)
        let shape = RoundedRectangle(cornerRadius:big ? 12 : 9,style:.continuous)
        configuration.label
            .font(.system(size:big ? 14 : 12,weight:.bold,design:.rounded))
            .foregroundStyle(filled ? Color.pan : finish == .danger ? .ember : .milk)
            .padding(.horizontal,big ? 15 : 10)
            .frame(minWidth:8,minHeight:big ? 37 : 28)
            .background {
                if finish != .quiet {
                    shape.fill(LinearGradient(colors:[top,base],startPoint:.top,endPoint:.bottom))
                        .shadow(color:Color.black.opacity(0.35),radius:1,y:2)
                    shape.strokeBorder(Color.white.opacity(0.13))
                }
                if configuration.isPressed { shape.fill(Color.black.opacity(0.23)) }
            }
            .contentShape(Rectangle()).opacity(enabled ? 1 : 0.45)
    }
}

extension View {
    func buttonLook(_ type:Finish = .clay,_ big:Bool = false) -> some View {
        buttonStyle(KitchenStyle(finish:type,big:big))
    }
    func tray(_ tint: Color = .dim) -> some View {
        background {
            let shape = RoundedRectangle(cornerRadius:18,style:.continuous)
            shape.fill(LinearGradient(colors:[tint.opacity(0.14),Color(0x33252e)],startPoint:.topLeading,endPoint:.bottomTrailing))
            shape.strokeBorder(tint.opacity(0.22))
        }
    }
    func well() -> some View {
        padding(10).background {
            RoundedRectangle(cornerRadius:11).fill(Color(0x20161e))
                .overlay(RoundedRectangle(cornerRadius:11).strokeBorder(Color(0x74535a)))
        }
    }
    func caption() -> some View {
        font(.system(size:12,weight:.semibold,design:.rounded)).foregroundStyle(Color.dim)
    }
}

struct Field:View {
    var hint:String
    @Binding var value:String
    var body:some View {
        TextField("",text:$value,prompt:Text(hint).foregroundColor(.dim))
            .textFieldStyle(.plain).font(.system(size:15,design:.rounded)).well().accessibilityLabel(hint)
    }
}

struct DateShelf:View {
    let today:Day
    let selected:Day
    let earliest:Day?
    let choose:(Day)->Void
    @State var page:Day
    init(today:Day,selected:Day,earliest:Day? = nil,choose:@escaping (Day)->Void) {
        self.today = today
        self.selected = selected
        self.earliest = earliest
        self.choose = choose
        _page = State(initialValue:Day(selected.year,selected.month,1) ?? selected)
    }
    var body:some View {
        VStack(spacing:10) {
            HStack {
                Button { page = page.plus(-1,unit:.month) } label:{ Image(systemName:"chevron.left") }
                    .disabled(page.plus(-1,unit:.month) == page).accessibilityLabel("Previous month")
                Spacer()
                Text("\(page.monthName) \(String(page.year))").font(.system(size:20,weight:.bold,design:.serif))
                Spacer()
                Button { page = page.plus(1,unit:.month) } label:{ Image(systemName:"chevron.right") }
                    .disabled(page.plus(1,unit:.month) == page).accessibilityLabel("Next month")
            }
            LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:6),count:7),spacing:6) {
                ForEach(Day.weekdays,id:\.self) { word in Text(String(word.prefix(3))).caption() }
                ForEach(0..<42,id:\.self) { i in
                    if let day = Day(page.year,page.month,i+2-page.weekday) {
                        Button { choose(day) } label:{
                            Text(String(day.day)).frame(maxWidth:.infinity,minHeight:30)
                        }.buttonLook(day == selected ? .gold : day == today ? .green : .clay)
                            .disabled(earliest.map { day < $0 } ?? false)
                            .accessibilityLabel(day.label)
                    } else { Color.clear.frame(height:30) }
                }
            }
            HStack {
                ForEach([0,1,7],id:\.self) { n in
                    let date = today.plus(n)
                    Button(["Today","Tomorrow","In a week"][n == 7 ? 2 : n]) { choose(date) }
                        .disabled(earliest.map { date < $0 } ?? false)
                }
            }
        }.buttonLook().padding(16).tray(.toast)
    }
}
