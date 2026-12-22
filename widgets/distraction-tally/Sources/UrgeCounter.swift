import DockMagicKit
import SwiftUI

struct UrgeCounter: DockWidget {
    let id = "urge-counter"
    let name = "Urge Counter"
    let symbol = "plus.circle"
    var handlesGlyphTier: Bool { true }
    var tileChrome: TileChrome { .fullBleed }
    var tileWidth: TileWidth { .wide }
    var previewStates: [PreviewState] { [.empty] }
    var popupSizing: PopupSizing {
        let size = CGSize(width: 368, height: 418)
        return PopupSizing(preferred:size, min:size, max:size)
    }
    func tile(_ c: TileContext) -> some View { Face(c:c) }
    func popup(_ c: PopupContext) -> some View { Panel(c:c) }
}

private let amber = Color(red:1,green:0.51,blue:0.19)
private let steel = LinearGradient(colors:[.white,Color(white:0.69),Color(white:0.91),Color(white:0.56),Color(white:0.36),Color(white:0.75)],startPoint:.top,endPoint:.bottom)

private struct Housing: View {
    var body: some View {
        GeometryReader { g in
            let h = g.size.height
            let shape = RoundedRectangle(cornerRadius:h*0.23)
            shape.fill(steel)
                .overlay(shape.strokeBorder(.black.opacity(0.65),lineWidth:1))
                .overlay(shape.inset(by:1).stroke(.white.opacity(0.5),lineWidth:1))
            if h > 42 {
                ForEach([0.14,0.86],id:\.self) { y in
                    ForEach([0.1,0.9],id:\.self) { x in
                        Circle().fill(steel).overlay(Circle().stroke(.black.opacity(0.6)))
                            .overlay(Rectangle().fill(.black.opacity(0.65)).frame(width:h*0.057,height:1).rotationEffect(.degrees(36)))
                            .frame(width:h*0.076,height:h*0.076)
                            .position(x:g.size.width*x,y:h*y)
                    }
                }
            }
        }
    }
}

private struct Wheels: View {
    let number: Int?
    let digits: Int
    @Environment(\.accessibilityReduceMotion) var reduced
    var body: some View {
        GeometryReader { g in
            let string = number.map { String(format:"%0*d",digits,$0) } ?? "–"
            let h = g.size.height
            let width = (g.size.width - 3) / CGFloat(string.count) - 1
            let fontSize = min(h * 0.81, width * 1.48)
            HStack(spacing:1) {
                ForEach(Array(string.enumerated()),id:\.offset) { i,ch in
                    Text(String(ch)).font(.system(size:fontSize,weight:.bold,design:.rounded)).monospacedDigit()
                        .foregroundStyle(.white).lineLimit(1).fixedSize()
                        .contentTransition(.numericText())
                        .frame(maxWidth:.infinity,maxHeight:.infinity)
                        .background(LinearGradient(colors:[.black,Color(white:0.26),Color(white:0.12),.black],startPoint:.top,endPoint:.bottom))
                }
            }.padding(2).frame(width:g.size.width,height:h)
            .background(.black,in:RoundedRectangle(cornerRadius:h*0.12))
            .shadow(color:.white.opacity(0.8),radius:0.4,y:1)
            .animation(reduced ? nil : .easeOut(duration:0.16),value:number)
        }
    }
}

private struct Plunger: View {
    let down: Bool
    @Environment(\.accessibilityReduceMotion) var reduced
    var body: some View {
        GeometryReader { g in
            let d = min(g.size.width,g.size.height)
            ZStack {
                Circle().fill(.black.gradient).shadow(color:.white,radius:0.5,y:1)
                Circle().fill(Color(red:0.53,green:0.16,blue:0.03)).padding(d*0.06)
                ZStack {
                    Circle().fill(LinearGradient(colors:[Color(red:1,green:0.7,blue:0.32),amber,.orange.opacity(0.5)],startPoint:.top,endPoint:.bottom))
                        .overlay(Circle().strokeBorder(.white.opacity(0.45),lineWidth:1))
                    Image(systemName:"plus").font(.system(size:d*0.44,weight:.heavy)).foregroundStyle(.black.opacity(0.85))
                }.padding(d*0.09).offset(y:down ? d*0.035 : -d*0.07)
                .brightness(down ? -0.12 : 0)
                .animation(reduced ? nil : .easeOut(duration:0.09),value:down)
            }.frame(width:g.size.width,height:g.size.height)
        }
    }
}

private struct Face: View {
    let c: TileContext
    @ObservedObject var meter = Meter.shared
    var body: some View {
        let count = (c.isPreview ? Ledger.sample(empty:c.previewState == .empty) : meter.book)?.entries.count
        let glyph = c.tier == .glyph
        let w = c.size.width-4
        let h = min(c.size.height-4,w*0.76)
        let d = max(20,min(h*0.69,w*0.38))
        HStack(spacing:2) {
            Wheels(number:count,digits:w > 85 ? 3 : 2).frame(height:h < 30 ? h*0.76 : h*0.62)
            if !glyph {
                Plunger(down:c.isPressed).frame(width:d,height:d)
                    .frame(height:max(20,h*0.85)).tileAction("add",label:"Add one distraction")
            }
        }.padding(.horizontal,w*0.063).frame(width:w,height:h)
        .background(Housing())
        .brightness(c.isHovered ? 0.08 : 0)
        .overlay(RoundedRectangle(cornerRadius:h*0.23).strokeBorder(amber,lineWidth:c.isPopupOpen ? 2 : 0))
        .frame(width:c.size.width,height:c.size.height)
        .tileValue(count.map { "\($0) today" } ?? "Unavailable")
    }
}

private struct Push: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        Plunger(down:configuration.isPressed).frame(width:46,height:46)
    }
}

private struct Panel: View {
    let c: PopupContext
    @ObservedObject var meter = Meter.shared
    var body: some View {
        let data = c.isPreview ? Ledger.sample(empty:c.previewState == .empty) : meter.book
        VStack(spacing:12) {
            HStack {
                Text("Urge Counter").font(.system(size:18,weight:.bold))
                Spacer()
                Button { meter.change(.undo) } label: { Label("Undo",systemImage:"arrow.uturn.backward") }
                    .keyboardShortcut("z").disabled(data?.entries.isEmpty != false)
            }.frame(height:24)
            HStack(spacing:16) {
                Text("TODAY").tracking(1.3).font(.system(size:12,weight:.heavy)).foregroundStyle(.black.opacity(0.74))
                Wheels(number:data?.entries.count,digits:4).frame(width:124,height:44)
                Button("Add one distraction") { meter.change(.add) }.buttonStyle(Push()).disabled(data == nil)
            }.frame(maxWidth:.infinity).frame(height:76).background(Housing())
            if let book = data {
                if let error = meter.error, !c.isPreview {
                    Button(error + " · Retry") { meter.retry() }
                } else {
                    Text(book.entries.isEmpty ? "Press + to log a distraction" : "What distracted you last?")
                        .frame(maxWidth:.infinity,alignment:.leading)
                }
                LazyVGrid(columns:[GridItem(.flexible()),GridItem(.flexible())],spacing:8) {
                    ForEach(Reason.allCases,id:\.self) { r in
                        let selected = book.latest == r
                        Button { meter.change(.tag(r)) } label: {
                            HStack(spacing:6) {
                                Image(systemName:selected ? "checkmark.circle.fill" : r.icon).frame(width:18)
                                    .foregroundStyle(selected ? .black : amber)
                                Text(r.rawValue)
                                Spacer(minLength:0)
                            }.padding(.horizontal,10).frame(height:34)
                            .foregroundStyle(selected ? .black : .white)
                            .background(selected ? amber : Color(white:0.21),in:RoundedRectangle(cornerRadius:9))
                        }.buttonStyle(.plain).disabled(book.entries.isEmpty)
                    }
                }
                Divider()
                Week(book:book)
            } else {
                Spacer()
                if let error = meter.error { Button(error + " · Retry") { meter.retry() } }
                else { Text("Loading tallies…") }
                Spacer()
            }
        }.font(.system(size:13,weight:.semibold)).foregroundStyle(.white)
        .padding(18).frame(width:c.size.width,height:c.size.height,alignment:.top)
        .background(Color(red:0.105,green:0.115,blue:0.13))
    }
}

private struct Week: View {
    let book: Ledger
    var body: some View {
        let counts = book.counts
        let leaders = book.leaders
        VStack(spacing:10) {
            HStack {
                Text("Last 7 days")
                Spacer()
                Text("\(counts.reduce(0,+)) total").foregroundStyle(amber)
            }
            HStack(alignment:.bottom,spacing:4) {
                ForEach(0..<7,id:\.self) { i in
                    let n = counts[i]
                    VStack(spacing:4) {
                        Text(String(n)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.6)
                        RoundedRectangle(cornerRadius:4).fill(n == 0 ? Color.gray.opacity(0.35) : i == 6 ? amber : Color(white:0.72))
                            .frame(width:22,height:max(2,44*CGFloat(n)/CGFloat(max(1,counts.max() ?? 0))))
                        Text(i == 6 ? "Today" : String(book.days[i].suffix(2))).foregroundStyle(i == 6 ? amber : .white.opacity(0.75))
                    }.frame(maxWidth:.infinity)
                }
            }.font(.system(size:12,weight:.medium)).frame(height:82,alignment:.bottom)
            HStack {
                Text("Most common").foregroundStyle(.white.opacity(0.7))
                Spacer()
                if leaders.count > 1 {
                    Text("Tie")
                    ForEach(leaders,id:\.self) { reason in
                        Image(systemName:reason.icon).foregroundStyle(amber).accessibilityLabel(reason.rawValue)
                    }
                } else {
                    Text(leaders.first?.rawValue ?? "No reasons yet")
                }
            }
        }
    }
}
