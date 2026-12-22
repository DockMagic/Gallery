import DockMagicKit
import SwiftUI

struct Journal: View {
    let c: PopupContext
    let y: YearInfo
    @ObservedObject var book = Book.shared
    @Environment(\.accessibilityReduceMotion) var reduce
    @State var picked: Int?
    @State var order = [Int]()
    @State var old = [Int]()
    @State var drop: CGFloat = 0
    @State var shake: CGFloat = 1
    @State var moving = false
    var day: Int { picked ?? y.day }
    var sequence: [Int] { order.isEmpty ? Array(1...y.day) : order }
    var page: [Int:Entry]? {
        if c.isPreview {
            if c.previewState == .loading { return nil }
            if c.previewState == .empty { return [:] }
            if y.day == 1 { return [:] }
            return [y.day:Entry(star:true,memory:"Watched the sunset from the ferry."), 54:Entry(star:true)]
        }
        return book.pages[y.year]
    }
    var entry: Entry { page?[day] ?? Entry() }
    func mix() {
        old = sequence
        order = old.chunkShuffle()
        guard !reduce else { return }
        shake = 0
        moving = true
        withAnimation(.linear(duration:0.82)) { shake = 1 } completion: { moving = false }
    }
    func arrow(_ delta: Int) -> some View {
        Button { picked = day+delta } label: {
            Image(systemName:delta < 0 ? "chevron.left" : "chevron.right").frame(width:28,height:32)
        }.disabled(!(1...y.day).contains(day+delta)).accessibilityLabel(delta < 0 ? "Previous day" : "Next day")
    }
    var body: some View {
        VStack(spacing:0) {
            HStack(spacing:12) {
                Text(y.percent).font(.system(size:38,weight:.bold,design:.rounded)).monospacedDigit()
                VStack(alignment:.leading,spacing:2) {
                    Text("Year Marbles · " + String(y.year)).font(.headline)
                    Text("Day \(y.day) of \(y.total) · \(y.left) \(y.left == 1 ? "day" : "days") left").font(.system(size:13)).foregroundStyle(ocean)
                }
                Spacer()
                Button(action:mix) {
                    Label("Shake",systemImage:"arrow.left.and.right").font(.headline)
                        .padding(.horizontal,14).frame(height:36).foregroundStyle(.white).background(ocean,in:Capsule())
                }.disabled(moving)
            }.padding(.horizontal,24).frame(height:80)
            Glass(count:y.day,months:(1...y.day).map(y.month),order:sequence,old:old,
                  stars:Set((page ?? [:]).filter{$0.value.star}.keys),selected:day,drop:(reduce || c.isPreview) ? 1 : drop,shake:shake)
                .frame(width:420,height:420)
                .contentShape(Rectangle())
                .onTapGesture { point in
                    guard !moving else { return }
                    for (i,d) in sequence.enumerated() {
                        let p = Glass.slot(i)
                        if hypot(point.x-p.x,point.y-p.y) <= 9.9 { picked = d; break }
                    }
                }
            VStack(spacing:10) {
                HStack(spacing:6) {
                    arrow(-1)
                    Circle().fill(marbleColor(y.month(day))).frame(width:12,height:12)
                    Text(y.label(day)).font(.system(size:17,weight:.semibold))
                    arrow(1)
                    Spacer()
                    Button("Today") { picked = nil }.disabled(day == y.day)
                    Button { book.edit(y.year,day,Entry(star:!entry.star,memory:entry.memory)) } label: {
                        Label(entry.star ? "Starred" : "Star",systemImage:entry.star ? "star.fill" : "star")
                            .frame(width:92,height:32).background(entry.star ? Color.yellow.opacity(0.35) : ocean.opacity(0.09),in:Capsule())
                    }.disabled(page == nil)
                }.font(.system(size:14,weight:.medium))
                if !c.isPreview && !book.error.isEmpty {
                    Button(book.error + " · Retry") {
                        if page == nil { Task { await book.load(y.year) } }
                        else { book.edit(y.year,day,entry) }
                    }.frame(height:40)
                } else if page == nil {
                    Text("Loading memories…").frame(height:40)
                } else {
                    HStack {
                        Image(systemName:"pencil").foregroundStyle(ocean)
                        TextField("Add a one-line memory",text:Binding(get:{ entry.memory },set:{
                            book.edit(y.year,day,Entry(star:entry.star,memory:Entry.clean($0)))
                        })).textFieldStyle(.plain).lineLimit(1).id(day)
                        Text("\(entry.memory.count)/96").font(.system(size:11)).foregroundStyle(ocean)
                    }.padding(.horizontal,12).frame(height:40).background(ocean.opacity(0.065),in:RoundedRectangle(cornerRadius:10))
                }
            }.padding(.horizontal,24).frame(height:130)
        }.frame(width:480,height:630)
        .background(LinearGradient(stops:[.init(color:.white,location:0),.init(color:Color(red:0.84,green:0.94,blue:0.98),location:0.71),.init(color:.white,location:0.711),.init(color:.white,location:1)],startPoint:.top,endPoint:.bottom))
        .foregroundStyle(ink).buttonStyle(.plain).environment(\.colorScheme,.light)
        .task { if !c.isPreview { await book.load(y.year) } }
        .onAppear {
            guard !reduce && !c.isPreview else { return }
            moving = true
            withAnimation(.linear(duration:0.86)) { drop = 1 } completion: { moving = false }
        }
    }
}
extension Array where Element == Int {
    func chunkShuffle() -> [Int] {
        var result = self
        for i in indices {
            let neighbors = [i+3,i+19,i+16,i+22].filter { j in
                j < count && abs(Glass.slot(i).x - Glass.slot(j).x) < 58
            }
            if let j = neighbors.randomElement(), Bool.random() { result.swapAt(i,j) }
        }
        return result
    }
}
