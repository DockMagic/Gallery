import DockMagicKit
import SwiftUI

extension Book {
    // Net movement on the common time axis. An invoice contributes zero before issue.
    var history:[Double] {
        let rows = group
        let dates = Set(rows.flatMap{$0.rates.map(\.day)}).sorted()
        guard !dates.isEmpty else { return [] }
        let count = min(dates.count,72)
        return (0..<count).map { i in
            let day = dates[i*(dates.count-1)/max(1,count-1)]
            return rows.reduce(0.0) { sum,row in
                guard let base = row.original, let point = row.rates.last(where:{$0.day <= day}) else { return sum }
                return sum + NSDecimalNumber(decimal:Money.round(point.value*row.amount)-base).doubleValue
            }
        }
    }
}

struct DraftTile: View {
    let c:TileContext
    @ObservedObject var model:Ledger
    @Environment(\.accessibilityReduceMotion) var reduce
    @State private var slide:CGFloat = 1
    @State private var trace:CGFloat = 1
    @State private var turn = 0
    init(c:TileContext) {
        self.c = c
        model = c.isPreview ? Ledger(preview:true,state:c.previewState,example:c.previewExample) : Ledger.shared
    }
    var book:Book { model.book }
    var w:CGFloat { c.size.width }
    var h:CGFloat { c.size.height }
    var side:Bool { c.edge != .bottom }
    var tiny:Bool { w < 55 }
    var big:Bool { h >= 80 }
    var lockOnSpine:Bool { !side && !book.active.isEmpty }
    var width:CGFloat { lockOnSpine ? max(15,h*0.38) : tiny ? 3.8 : side ? 6 : max(6,h*0.18) }
    var stud:CGFloat { lockOnSpine ? h*0.13 : width*0.74 }
    var age:Int { max(0,Day.days(book.oldest ?? model.today,model.today)) }
    var stale:Bool { book.isStale(today:model.today,failed:!model.failure.isEmpty) }
    var rateDate:String { "ECB " + Day.label(book.oldest ?? model.today,"d MMM") }
    var ageLabel:String { age == 0 ? "Today":"\(age)d" }
    func padlock(_ height:CGFloat) -> some View {
        let rows = book.group
        let arrival = model.arrival
        let closing = rows.contains { arrival?.ids.contains($0.id) == true }
        return IssuePadlock(locked:!rows.isEmpty && rows.allSatisfy{$0.first != nil},
                            arrival:closing && c.dockVisible ? arrival?.time : nil,height:height)
    }
    var status:String {
        if model.readError { return "Read error" }
        if model.reading { return "Loading" }
        if book.active.isEmpty { return book.rows.isEmpty ? "No invoices" : "All paid" }
        if !model.failure.isEmpty { return "No rate" }
        return model.busy ? "Getting rates" : "Rate pending"
    }
    var context:String {
        if !model.saveError.isEmpty { return "Unsaved" }
        if stale {
            let prefix = !model.failure.isEmpty ? "Saved net" : "Open net"
            return prefix + " · " + (age > 0 ? "\(age)d" : "today")
        }
        let other = book.homes.count - 1
        return "\(book.group.count) open · " + (other > 0 ? "+\(other) more" : book.home)
    }
    var body:some View {
        ZStack(alignment:.leading) {
            RoundedRectangle(cornerRadius:5).fill(Color.binding)
            RoundedRectangle(cornerRadius:4).fill(Color.gilt.opacity(0.85)).padding(.bottom,1)
            ZStack {
                SecurityPaper(large:false)
                if let n = book.net {
                    face(n)
                } else {
                    empty
                }
            }
            .padding(.bottom,h > 35 ? 2.5:1)
            .offset(y:(1-slide)*h*0.34)
            .clipShape(RoundedRectangle(cornerRadius:4))
            .padding(.leading,width-1)
            VStack(spacing:0) {
                Stud().frame(width:stud,height:stud)
                Spacer(minLength:0)
                if lockOnSpine {
                    padlock(max(14,h*0.39))
                    Spacer(minLength:0)
                }
                Stud().frame(width:stud,height:stud)
            }
            .padding(.vertical,h*(lockOnSpine ? 0.09:0.14)).frame(width:width)
            .background(LinearGradient(colors:[.binding,.pine,.ink,.binding],startPoint:.leading,endPoint:.trailing))
        }
        .frame(width:w,height:h)
        .clipShape(RoundedRectangle(cornerRadius:5))
        .overlay(RoundedRectangle(cornerRadius:5).strokeBorder(c.isPopupOpen ? Color.gilt : c.isHovered ? .white : .ink.opacity(0.42),lineWidth:c.isPopupOpen ? 2.5:c.isHovered ? 1.7:0.6))
        .brightness(c.isPressed ? -0.12 : c.isHovered ? 0.06 : 0)
        .scaleEffect(c.isPressed ? 0.95 : 1)
        .tileValue(book.net.map{Book.count(book.group.count) + ", net " + Money.show($0,book.home,signed:true) + ", " + (stale ? "saved rate " + Day.age(book.oldest ?? model.today,model.today) : rateDate)} ?? status)
        .task { await model.load() }
        .task(id:turn) {
            guard turn > 0, !reduce else { return }
            slide = 0
            trace = 0
            try? await Task.sleep(for:.milliseconds(20))
            guard !Task.isCancelled else { return }
            withAnimation(.easeOut(duration:0.4)) { slide = 1 }
            withAnimation(.easeInOut(duration:0.6).delay(0.4)) { trace = 1 }
        }
        .onChange(of:book.group) { _,_ in play() }
        .onChange(of:c.isHovered) { _,v in if v { play() } }
    }
    func play() {
        guard !reduce, !c.isPreview, c.dockVisible else { return }
        turn &+= 1
    }
    func amount(_ n:Decimal,_ size:CGFloat,_ available:CGFloat) -> some View {
        let exact = Money.sign(n) + Money.symbol(book.home) + Money.digits(abs(n))
        let short = Money.short(n,book.home)
        let font = Font.system(size:size,weight:.bold,design:.rounded)
        let condensed = Font.system(size:max(10,size*0.74),weight:.bold).width(.condensed)
        return ViewThatFits(in:.horizontal) {
            Text(exact).font(font)
            Text(short).font(font)
            Text(short).font(.system(size:max(10,size*0.8),weight:.bold,design:.rounded))
            Text(short).font(condensed)
            Text(Money.short(n,book.home,tiny:true))
                .font(.system(size:size,weight:.bold).width(w < 40 ? .compressed : .condensed))
                .minimumScaleFactor(0.4)
        }
        .monospacedDigit().foregroundStyle(Color.balance(n)).lineLimit(1)
        .frame(width:available)
    }
    @ViewBuilder func face(_ n:Decimal) -> some View {
        if side {
            VStack(spacing:0) {
                HStack(spacing:tiny ? 1:3) {
                    padlock(tiny ? min(14,h*0.48) : min(21,h*0.30))
                    Text(tiny ? (stale ? ageLabel:w < 40 ? "Net":"Open") : (stale ? "Net · " + ageLabel:"\(book.group.count) open"))
                        .font(.system(size:h > 45 ? 11:10,weight:.medium)).foregroundStyle(Color.ink)
                        .minimumScaleFactor(0.75)
                }.frame(width:w-width-2)
                amount(n,max(11,min(h*0.41,20)),w-width-(tiny ? 2:5))
                if h >= 42 {
                    Plot(values:book.history,color:.balance(n),progress:trace)
                        .frame(width:w-width-16,height:h*0.26)
                }
            }.padding(.bottom,h > 40 ? 1:0)
        } else {
            let a = (w-width)*(h >= 48 ? 0.60:0.71)
            HStack(spacing:0) {
                VStack(spacing:0) {
                    Text(big && !stale ? Book.count(book.group.count) + " · " + book.home : h < 48 ? (stale ? "Net · " + ageLabel:"Open net") : context)
                        .font(.system(size:max(10,h*0.135),weight:.semibold)).foregroundStyle(Color.ink)
                        .minimumScaleFactor(0.76).frame(width:a-3)
                    amount(n,max(13,h*0.33),a-4)
                }.frame(width:a)
                Perforation(vertical:true).stroke(Color.faded.opacity(0.65),style:StrokeStyle(lineWidth:1,dash:[2,2]))
                    .frame(width:1,height:h*0.73)
                VStack(spacing:1) {
                    if big { Text(n < 0 ? "NET LOSS":n > 0 ? "NET GAIN":"EVEN").font(.serial(12)).foregroundStyle(Color.balance(n)) }
                    Plot(values:book.history,color:.balance(n),progress:trace).frame(height:h*0.40)
                    if big { Text(rateDate).font(.system(size:12,weight:.medium)).foregroundStyle(Color.faded) }
                }.padding(.horizontal,max(3,w*0.026))
                .background { if h >= 46 { Rosette().opacity(0.13).frame(width:h*0.85,height:h*0.85) } }
            }.padding(.bottom,1)
        }
    }
    var empty:some View {
        let title = tiny ? (model.readError ? "Error" : model.reading || model.busy ? "Wait" : book.rows.isEmpty ? "Empty" : book.active.isEmpty ? "Paid":"No rate") : status
        return HStack(spacing:2) {
            if !side {
                ZStack {
                    Rosette()
                    Circle().fill(Color.vellum).padding(h*0.15)
                    Image(systemName:"arrow.left.arrow.right").font(.system(size:max(10,h*0.22),weight:.bold))
                }.frame(width:h*0.71,height:h*0.71)
            }
            VStack(spacing:0) {
                HStack(spacing:2) {
                    if side && !book.active.isEmpty { padlock(tiny ? 11:18) }
                    Text(tiny ? "Net":"Rate Lock").font(.roman(max(10,min(h*0.23,21))))
                }
                Text(title).font(.system(size:max(10,min(h*0.19,16)),weight:.medium))
                if h >= 52 { Signature().stroke(Color.pine,lineWidth:1.35).frame(width:min(61,w*0.44),height:h*0.19) }
            }.minimumScaleFactor(0.68)
        }.padding(.horizontal,tiny ? 1:4).foregroundStyle(Color.ink)
    }
}
