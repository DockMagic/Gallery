import SwiftUI

struct Chart: View {
    @ObservedObject var book: LogBook
    @Environment(\.accessibilityReduceMotion) var reduce
    @State private var selection: Date?
    @State private var undo: (Date,Int)?
    @State private var animatedDay: Int?
    private let d = Days()
    private var selected: Date { selection ?? book.today }
    private var mark: Int { book.journal[selected] }
    private var current: Bool { d.key(selected)/100 == d.key(book.today)/100 }

    var body: some View {
        VStack(spacing:0) {
            HStack {
                Image(systemName:"cloud.rain.fill").foregroundStyle(.cyan)
                Text("Headache Days").font(.system(size:20,weight:.bold,design:.rounded))
                Spacer()
                if book.error == nil && !book.loading {
                    Image(systemName:"pills.fill").foregroundStyle(.orange)
                    Text("Painkiller").font(.caption)
                }
            }.padding(.horizontal,20).frame(height:48).background(ink).foregroundStyle(.white)
            if book.loading || book.error != nil {
                Spacer()
                Cloud(level:book.loading ? 0 : 2).frame(width:90,height:64)
                Text(book.error ?? "Opening your journal…").padding().multilineTextAlignment(.center)
                if book.error != nil {
                    Button("Retry") { book.reload() }.padding(.horizontal,16).padding(.vertical,7).background(sea,in:Capsule()).foregroundStyle(.white)
                }
                Spacer()
            } else {
                summary
                calendar
                editor
            }
        }
        .font(.system(size:13,weight:.medium,design:.rounded))
        .foregroundStyle(ink).buttonStyle(.plain)
        .frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.top)
        .background(sky)
        .onChange(of:book.today) { _,_ in selection = nil; undo = nil; animatedDay = nil }
    }

    private var summary: some View {
        let now = book.journal.totals(ending:book.today)
        let prior = book.journal.totals(ending:d.shift(book.today,-30))
        return HStack(spacing:0) {
            VStack(alignment:.leading,spacing:7) {
                Text("Period").foregroundStyle(sea)
                Text("Headache days").bold()
                Text("Painkiller days").bold()
            }.frame(maxWidth:.infinity,alignment:.leading)
            column("Last 30 days",now.days,now.pills).foregroundStyle(sea)
            column("Previous 30 days",prior.days,prior.pills)
        }.padding(.horizontal,20).frame(height:92).background(Color.white.opacity(0.52))
    }
    private func column(_ title:String,_ a:Int,_ b:Int) -> some View {
        VStack(spacing:2) {
            Text(title).font(.system(size:12))
            Text(String(a))
            Text(String(b))
        }.font(.system(size:19,weight:.bold,design:.rounded)).frame(width:122)
    }
    private func arrow(_ n:Int) -> some View {
        Button {
            selection = min(book.today,d.month(selected,n))
            animatedDay = nil
            undo = nil
        } label: {
            Image(systemName:n < 0 ? "chevron.left" : "chevron.right")
                .frame(width:30,height:28).background(.white.opacity(0.55),in:Circle())
        }.accessibilityLabel(n < 0 ? "Previous month" : "Next month")
        .disabled(n > 0 ? current : d.key(selected)/100 <= 100001)
        .opacity(n > 0 && current ? 0.3 : 1)
    }
    private var calendar: some View {
        let dates = d.grid(selected)
        return VStack(spacing:0) {
            HStack {
                arrow(-1)
                Text(d.label(selected,"MMMM yyyy")).font(.system(size:17,weight:.bold,design:.rounded))
                arrow(1)
                Spacer()
                Button("Today") { selection = nil; undo = nil; animatedDay = nil }
                    .padding(.horizontal,12).frame(height:28).background(.white.opacity(0.7),in:Capsule())
                    .foregroundStyle(sea).disabled(selection == nil)
            }.frame(height:46)
            HStack(spacing:0) {
                ForEach(["Sun","Mon","Tue","Wed","Thu","Fri","Sat"],id:\.self) { name in
                    Text(name).font(.caption.bold()).frame(maxWidth:.infinity)
                }
            }.frame(height:22)
            ForEach(0..<6,id:\.self) { row in
                HStack(spacing:0) {
                    ForEach(0..<7,id:\.self) { col in
                        if let date = dates[row*7+col] { cell(date) }
                        else { Color.clear.frame(maxWidth:.infinity) }
                    }
                }.frame(height:36)
            }
        }.padding(.horizontal,16).padding(.bottom,10)
    }
    private func cell(_ date: Date) -> some View {
        let v = book.journal[date], k = d.key(date)
        let active = k == d.key(selected), future = k > d.key(book.today)
        return Button {
            selection = k == d.key(book.today) ? nil : date
            undo = nil
            animatedDay = nil
        } label: {
            HStack(spacing:2) {
                Text(String(k%100)).monospacedDigit().fontWeight(active ? .heavy : .medium)
                if v > 0 {
                    VStack(spacing:0) {
                        Cloud(level:v&3,gather:animatedDay == k).frame(width:24,height:17).id(k*4+(v&3))
                        if v&4 != 0 {
                            Capsule().fill(Color.orange).frame(width:11,height:5)
                                .overlay(Rectangle().fill(ink).frame(width:1,height:5))
                        }
                    }
                }
            }
            .frame(maxWidth:.infinity).frame(height:33)
            .background(.white.opacity(active ? 0.95 : future ? 0.1 : 0.4),in:RoundedRectangle(cornerRadius:8))
            .overlay(RoundedRectangle(cornerRadius:8).stroke(active ? sea : k == d.key(book.today) ? ink : .clear,lineWidth:active ? 2 : 1))
            .padding(.horizontal,1.5).opacity(future ? 0.38 : 1)
        }.disabled(future)
        .accessibilityLabel(d.label(date,"MMMM d") + (v == 0 ? ", unmarked" : ", strength \(v&3)") + (v&4 != 0 ? ", painkiller" : ""))
    }

    private var editor: some View {
        VStack(alignment:.leading,spacing:9) {
            HStack {
                Text((selection == nil ? "Today · " : "") + d.label(selected,"MMM d")).bold()
                Spacer()
                if mark != 0 {
                    Button("Remove mark") {
                        undo = (selected,mark)
                        book.update(selected,0)
                    }.foregroundStyle(sea).frame(height:22)
                } else if let old = undo {
                    Button("Undo removal") { book.update(old.0,old.1); undo = nil }.foregroundStyle(sea)
                } else {
                    Text(book.journal.entries.isEmpty ? "Choose a strength for your first mark" : "Choose a strength to mark").foregroundStyle(sea)
                }
            }.frame(height:22)
            HStack {
                Text("Strength")
                ForEach(1...3,id:\.self) { n in
                    Button {
                        animatedDay = reduce ? nil : d.key(selected)
                        undo = nil
                        book.update(selected,(mark & ~3) | n)
                    } label: {
                        HStack(spacing:4) {
                            Cloud(level:n).frame(width:26,height:19)
                            Text(String(n)).bold()
                        }.frame(maxWidth:.infinity).frame(height:34)
                        .background(mark&3 == n ? mist : Color.white,in:RoundedRectangle(cornerRadius:9))
                        .overlay(RoundedRectangle(cornerRadius:9).stroke(mark&3 == n ? sea : mist,lineWidth:2))
                    }.accessibilityLabel("Strength \(n)").accessibilityAddTraits(mark&3 == n ? .isSelected : [])
                }
                flag("Painkiller",4).fixedSize()
            }
            Text("Possible causes").foregroundStyle(sea)
            HStack(spacing:4) {
                ForEach(Journal.causes.indices,id:\.self) { i in flag(Journal.causes[i],8 << i) }
            }
        }.padding(.horizontal,20).frame(maxWidth:.infinity,maxHeight:.infinity).background(.white.opacity(0.78))
    }
    private func flag(_ name:String,_ bit:Int) -> some View {
        let on = mark & bit != 0
        return Button { book.update(selected,mark ^ bit) } label: {
            HStack(spacing:4) {
                if bit == 4 { Image(systemName:"pills.fill").foregroundStyle(on ? Color.orange : ink) }
                
                Text(name).lineLimit(1)
            }.font(.system(size:12,weight:.semibold)).padding(.horizontal,10).frame(height:32)
            .foregroundStyle(on ? Color.white : ink)
            .background(on ? sea : mist,in:RoundedRectangle(cornerRadius:9))
        }.disabled(mark == 0).opacity(mark == 0 ? 0.72 : 1).accessibilityAddTraits(on ? .isSelected : [])
    }
}
