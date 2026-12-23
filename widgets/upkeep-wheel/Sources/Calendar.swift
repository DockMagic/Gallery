import SwiftUI

struct Brush:ButtonStyle {
    var strong=false
    func makeBody(configuration:Configuration)->some View {
        configuration.label.font(.system(size:13,weight:.semibold,design:.serif))
            .padding(.horizontal,9).frame(minHeight:27)
            .foregroundStyle(strong ? paper : ink)
            .background(RoundedRectangle(cornerRadius:8).fill(strong ? ink : Color(0xffe4aa)).shadow(color:ink.opacity(0.18),radius:0,y:2))
            .opacity(configuration.isPressed ? 0.65 : 1)
    }
}
struct Almanac:View {
    @Binding var date:Day
    let close:()->Void
    @State var cursor:Day
    let limit:Day
    var body:some View {
        let first=Day(cursor.year,cursor.month,1)
        let start=Day.cal.component(.weekday,from:first.date)-1
        let count=Day.cal.range(of:.day,in:.month,for:first.date)?.count ?? 28
        VStack(spacing:10){
            Text("Choose a date").font(.title2)
            HStack{
                ForEach([-12,-1],id:\.self){n in move(n)}
                Spacer()
                Text(months[cursor.month-1]+" "+String(cursor.year)).bold()
                Spacer()
                ForEach([1,12],id:\.self){n in move(n)}
            }
            LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:2),count:7),spacing:5){
                ForEach(["Su","Mo","Tu","We","Th","Fr","Sa"],id:\.self){Text($0).bold().foregroundStyle(rust)}
                ForEach(0..<42,id:\.self){i in
                    let n=i-start+1
                    let choice=Day(first.year,first.month,n)
                    if (1...count).contains(n){
                        Button {date=choice;close()} label:{
                            Text(String(n)).frame(width:30,height:30).foregroundStyle(choice==date ? paper : ink)
                                .background(choice==date ? ink : gold.opacity(0.24),in:Circle())
                        }.buttonStyle(.plain).disabled(choice>limit).opacity(choice>limit ? 0.35 : 1)
                    } else {Color.clear.frame(height:30)}
                }
            }
            HStack{Button("Cancel",action:close);Spacer();Button("Today"){date=min(limit,Day());close()}.buttonStyle(Brush(strong:true))}
        }
    }
    func move(_ n:Int)->some View {
        let next=Day(cursor.year,cursor.month,1).shift(n)
        return Button(n == -12 ? "«" : n == -1 ? "‹" : n==1 ? "›" : "»"){cursor=next}
            .disabled(next.year<1900 || next>limit)
            .accessibilityLabel((n<0 ? "Previous " : "Next ")+(abs(n)==1 ? "month" : "year"))
    }
}
