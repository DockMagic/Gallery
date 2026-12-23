import SwiftUI
struct CalendarBoard:View {
    let entries:[Entry]
    let now:Date
    let open:(Entry)->Void
    @State private var offset=0
    @State private var chosen:Int?
    func turn(_ n:Int){
        offset+=n
        chosen=nil
    }
    var body:some View {
        let month=BarnMonth(entries.first?.due ?? now,offset:offset,entries:entries)
        let today=days(month.first,now)+1
        VStack(spacing:4){
            Rail().frame(height:9)
            HStack{
                Button("‹"){turn(-1)}.accessibilityLabel("Previous month")
                Spacer()
                Text(label(month.first,"MMMM yyyy")).font(.system(size:18,weight:.bold,design:.serif))
                Spacer()
                Button("›"){turn(1)}.accessibilityLabel("Next month")
            }.padding(.horizontal,6)
            LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:2),count:7),spacing:2){
                ForEach(["Sun","Mon","Tue","Wed","Thu","Fri","Sat"],id:\.self){
                    Text($0).font(.caption.bold()).foregroundStyle(gold)
                }
                ForEach(0..<(month.gap+month.count),id:\.self){i in
                    let day=i-month.gap+1
                    if day<1 {Color.clear.frame(height:29)}
                    else {
                        cell(day,marks:month.marks[day] ?? [],today:day==today,shaded:month.shaded.contains(day))
                    }
                }
            }.padding(.horizontal,5)
            if let chosen,let marks=month.marks[chosen] {
                ForEach(marks){e in
                    Button{open(e)}label:{HStack{Chalk(kind:e.kind).frame(width:35,height:22);Text(e.name);Spacer();Text(label(e.due,"MMM d"))}}
                }
            }
            HStack(spacing:5){
                RoundedRectangle(cornerRadius:3).fill(gold.opacity(0.33)).frame(width:15,height:11)
                Text("Birth window")
                Spacer()
                Text("Select an animal to edit")
            }.font(.caption).padding(.horizontal,8).padding(.vertical,2)
            Rail().frame(height:9)
        }.background(.black.opacity(0.17))
    }
    @ViewBuilder func cell(_ day:Int,marks:[Entry],today:Bool,shaded:Bool)->some View{
        let content=HStack(spacing:1){
            Text(String(day)).font(.system(size:12,weight:.semibold,design:.rounded))
            if let e=marks.first{
                Chalk(kind:e.kind).frame(maxWidth:32)
                if marks.count>1 { Text("+\(marks.count-1)").font(.system(size:10,weight:.bold)) }
            }
        }.frame(maxWidth:.infinity).frame(height:29)
            .background(!marks.isEmpty ? brick:shaded ? gold.opacity(0.28):cream.opacity(0.065),in:RoundedRectangle(cornerRadius:3))
            .overlay(RoundedRectangle(cornerRadius:3).strokeBorder(today ? gold:cream.opacity(0.14),lineWidth:today ? 2:0.6))
        if let e=marks.first {
            Button{
                if marks.count==1 {open(e)} else {chosen=chosen==day ? nil:day}
            }label:{content}.buttonStyle(.plain).help(marks.map(\.name).joined(separator:", "))
        } else {content}
    }
}
