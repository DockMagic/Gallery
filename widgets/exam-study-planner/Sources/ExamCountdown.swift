import DockMagicKit
import SwiftUI
import AppKit

struct ExamCountdown: DockWidget {
    let id = "exam-countdown"
    let name = "Exam Countdown"
    let symbol = "book"
    var tileWidth: TileWidth { .extraWide }
    var handlesGlyphTier: Bool { true }
    var tileChrome: TileChrome { .fullBleed }
    var popupSizing: PopupSizing {
        let size = CGSize(width: 552, height: 524)
        return PopupSizing(preferred: size, min: size, max: size)
    }
    var previewStates: [PreviewState] { [.empty, .loading, .failed] }
    var previewExamples: [String] { ["Study timer","Review","Exam today","Edit exam","Long names"] }
    func tile(_ c: TileContext) -> some View {
        ExamTile(c: c, book: c.isPreview ? .example(c.previewState,c.previewExample) : .shared)
    }
    func popup(_ c: PopupContext) -> some View {
        Pages(book: c.isPreview ? .example(c.previewState,c.previewExample) : .shared)
    }
}

let paper = Color(red: 1, green: 0.986, blue: 0.934)
let ink = Color(red: 0.085, green: 0.17, blue: 0.34)
let pen = Color(red: 0.12, green: 0.29, blue: 0.72)
let muted = Color(red: 0.31, green: 0.37, blue: 0.47)
let coral = Color(red: 0.81, green: 0.24, blue: 0.21)
let gold = Color(red: 1, green: 0.83, blue: 0.23)
let colors = [Color(red:0.14,green:0.54,blue:0.46),coral,pen,Color.purple,Color(red:0.79,green:0.48,blue:0.08)]
extension Exam {
    var tint: Color { colors[color % colors.count] }
}
func handwriting(_ size: CGFloat) -> Font { .custom("Noteworthy-Bold",size:size) }
func type(_ size: CGFloat, _ weight: Font.Weight = .semibold) -> Font {
    .system(size:size, weight:weight, design:.rounded)
}
extension View {
    func cleanPaper(_ pad: CGFloat = 2) -> some View {
        background(paper.padding(-pad))
    }
}
struct Squares: View {
    var step: CGFloat = 14
    var body: some View {
        Canvas { context, size in
            var path = Path()
            for x in stride(from: step/2, to: size.width, by: step) {
                path.move(to:.init(x:x,y:0)); path.addLine(to:.init(x:x,y:size.height))
            }
            for y in stride(from: step/2, to:size.height,by:step) {
                path.move(to:.init(x:0,y:y)); path.addLine(to:.init(x:size.width,y:y))
            }
            context.stroke(path, with:.color(pen.opacity(0.16)), lineWidth:0.65)
        }.background(paper)
    }
}

// A slightly uneven chisel tip with a second, translucent pass along the edge.
struct Marker: View {
    var color = gold
    var visible = true
    @Environment(\.accessibilityReduceMotion) private var reduce
    var body: some View {
        Canvas { context, size in
            let w = size.width, h = size.height
            func p(_ x:CGFloat, _ y:CGFloat) -> CGPoint { .init(x:x*w,y:y*h) }
            var mark = Path()
            mark.move(to:p(0,0.19))
            mark.addQuadCurve(to:p(0.98,0), control:p(0.36,0.02))
            mark.addLine(to:p(1,0.81))
            mark.addQuadCurve(to:p(0.02,1),control:p(0.7,0.7))
            mark.closeSubpath()
            context.fill(mark, with:.color(color.opacity(0.82)))
            var second = Path()
            second.move(to:p(0.04,0.7)); second.addLine(to:p(0.94,0.5))
            context.stroke(second, with:.color(color.opacity(0.48)), lineWidth:h*0.42)
        }
        .mask(alignment:.leading) {
            Rectangle().scaleEffect(x: visible ? 1 : 0, y:1,anchor:.leading)
                .animation(reduce ? nil : .easeInOut(duration: visible ? 0.52 : 0.2), value:visible)
        }
    }
}

struct BookSketch: View {
    var body: some View {
        Canvas { ctx, size in
            let scale = min(size.width/60,size.height/50)
            ctx.translateBy(x:(size.width-60*scale)/2,y:(size.height-50*scale)/2)
            ctx.scaleBy(x:scale,y:scale)
            func line(_ a:[CGPoint], _ c:Color = ink, _ width:CGFloat = 2.4) {
                var path = Path(); path.addLines(a)
                ctx.stroke(path,with:.color(c),style:StrokeStyle(lineWidth:width,lineCap:.round,lineJoin:.round))
            }
            func p(_ x:CGFloat,_ y:CGFloat)->CGPoint { .init(x:x,y:y) }
            line([p(3,16),p(2,40),p(20,43),p(30,47),p(40,43),p(58,40),p(57,16)],pen,3)
            for side in [false,true] {
                var page = Path()
                page.move(to:p(30,16)); page.addQuadCurve(to:p(6,10),control:p(19,9))
                page.addLine(to:p(6,36)); page.addQuadCurve(to:p(30,43),control:p(18,36)); page.closeSubpath()
                if side { page = page.applying(.init(a:-1,b:0,c:0,d:1,tx:60,ty:0)) }
                ctx.fill(page, with:.color(paper)); ctx.stroke(page,with:.color(ink),style:StrokeStyle(lineWidth:2.6,lineJoin:.round))
            }
            line([p(12,18),p(22,20)],gold,5)
            line([p(12,25),p(23,27)],pen,2)
            line([p(12,30),p(19,31)],pen,2)
            line([p(37,25),p(48,22)],pen,2)
            line([p(37,30),p(46,28)],pen,2)
            var ribbon = Path()
            ribbon.addLines([p(40,11),p(47,10),p(47,21),p(44,18),p(40,21)])
            ctx.fill(ribbon,with:.color(coral))
            line([p(25,8),p(22,4)],coral)
            line([p(30,6),p(31,2)],coral)
            line([p(35,8),p(39,4)],coral)
        }.aspectRatio(1.2,contentMode:.fit)
    }
}

struct ExamTile: View {
    let c: TileContext
    @ObservedObject var book: Notebook
    @Environment(\.accessibilityReduceMotion) var reduce
    var plan: Plan { book.plan }
    var today: Day { book.today }
    var w: CGFloat { c.size.width }
    var h: CGFloat { c.size.height }
    var emptyText: String {
        if book.phase == .loading { return "Loading" }
        if book.phase == .failed { return "Retry" }
        if let draft = plan.draft, !draft.subject.clean.isEmpty || draft.topics.contains(where: { !$0.title.clean.isEmpty }) { return "Resume" }
        return "Add exam"
    }
    var body: some View {
        let edge = RoundedRectangle(cornerRadius:min(13,h*0.17),style:.continuous)
        let exam = plan.next(today)
        TimelineView(.periodic(from:.now,by:plan.running == nil ? 60 : 10)) { tick in
            ZStack {
                Squares(step:max(6,h/7))
                if let exam {
                    countdown(exam)
                } else {
                    firstRun
                }
            }
            .font(type(12)).foregroundStyle(ink)
            .frame(width:w,height:h)
            .clipShape(edge)
            .overlay(edge.strokeBorder(c.isPressed ? coral : c.isPopupOpen ? pen : c.isHovered ? gold : ink.opacity(0.24),lineWidth:c.isPressed || c.isHovered || c.isPopupOpen ? 2.5 : 0.8))
            .scaleEffect(c.isPressed ? 0.94 : 1)
            .animation(reduce ? nil : .easeOut(duration:0.17),value:c.isPressed)
            .animation(reduce ? nil : .easeOut(duration:0.2),value:c.isHovered)
            .tileValue(exam.map { "\($0.subject), \($0.countdown(today)), \(plan.headline(today))" } ?? emptyText)
            .onChange(of: tick.date, initial:true) { _,_ in book.pulse(.now) }
        }
    }
    @ViewBuilder var firstRun: some View {
        if w >= 86 && h >= 32 && w > h * 1.7 {
            HStack(spacing:w*0.063) {
                BookSketch().frame(width:min(w*0.31,h*0.91)).cleanPaper(0)
                VStack(spacing:2) {
                    if h >= 60 && w > 156 {
                        Text("Exam Countdown").font(type(max(10,min(13,w*0.063)))).foregroundStyle(muted)
                    }
                    Text(emptyText).font(handwriting(min(h*0.32,w*0.125))).foregroundStyle(pen)
                    Marker().frame(width:w*0.39,height:max(3,h*0.069))
                }.cleanPaper()
            }.padding(4)
        } else if w >= 55 && h >= 38 {
            VStack(spacing:1) {
                BookSketch().frame(height:h*0.45)
                Text(emptyText).font(type(max(10,min(16,w*0.17)),.bold)).foregroundStyle(pen)
            }.cleanPaper(1)
        } else if w >= 74 {
            HStack(spacing:3) {
                BookSketch().frame(width:18)
                Text(emptyText).font(type(10,.bold))
            }.cleanPaper(1)
        } else {
            if w >= 47 && h >= 29 {
                VStack(spacing:1) {
                    Text(emptyText == "Add exam" ? "Exams" : emptyText).font(type(10,.bold)).foregroundStyle(pen)
                    Marker().frame(width:w*0.59,height:3)
                }.cleanPaper(1)
            } else { BookSketch().padding(4).cleanPaper(0) }
        }
    }
    // Keep the full title accessible. Fit words before resorting to a
    // shortened single word, never letting the host scale a long string.
    func caption(_ title: String, width: CGFloat, size: CGFloat, handwritten: Bool) -> Text {
        let regular = NSFont.systemFont(ofSize:size,weight:.semibold)
        let font = handwritten ? (NSFont(name:"Noteworthy-Bold",size:size) ?? regular) : regular
        func fits(_ s: String) -> Bool {
            (s as NSString).size(withAttributes:[.font:font]).width <= width
        }
        let source = String(title.prefix(100))
        var result = source
        if !fits(result) {
            var words = source.split(whereSeparator: { $0.isWhitespace }).map(String.init)
            while words.count > 1 && !fits(words.joined(separator:" ")) { words.removeLast() }
            if ["of","a","the","to","and","in"].contains(words.last?.lowercased() ?? ""), words.count > 1 { words.removeLast() }
            result = words.joined(separator:" ")
            if !fits(result) {
                while !result.isEmpty && !fits(result + "…") { result.removeLast() }
                result += "…"
            }
        }
        return Text(result).font(Font(font))
    }
    @ViewBuilder func countdown(_ exam: Exam) -> some View {
        let n = today.until(exam.day)
        let title = plan.headline(today)
        let unit = n == 1 ? "day" : "days"
        let digits = CGFloat(String(n).count)
        let wide = w >= 94 && h >= 36 && w > h * 1.7
        if wide {
            let numberWidth = max(w * 0.305, min(w * 0.46, digits * h * 0.32))
            let numberSize = max(12,min(h * 0.47, (numberWidth - 3) * 1.46 / digits))
            let width = w * 0.904 - numberWidth - 10
            let subject = plan.topicSubject(today)
            let label = subject == nil || subject == exam.subject ? exam.subject : (n == 0 ? "Exam today" : "Today")
            HStack(spacing:0) {
                VStack(spacing:-1) {
                    Text(String(n)).font(type(numberSize,.bold)).monospacedDigit().foregroundStyle(pen)
                    Text(unit).font(type(max(10,min(15,h*0.21)),.bold))
                }.cleanPaper(1).frame(width:numberWidth)
                Rectangle().fill(coral.opacity(0.6)).frame(width:1)
                VStack(alignment:.leading,spacing:0) {
                    if h >= 51 {
                        HStack(spacing:4) {
                            Circle().fill(label == exam.subject ? exam.tint : pen).frame(width:7,height:7)
                            caption(label,width:width-11,size:max(10,min(14,h*0.19)),handwritten:false)
                                .foregroundStyle(muted)
                        }.cleanPaper(1)
                    }
                    caption(title,width:width,size:max(10,min(h*0.30,w*0.119,numberSize * 0.86)),handwritten:true).foregroundStyle(ink).cleanPaper(1)
                    Marker(color: title == "All done" ? colors[0] : gold)
                        .frame(width:min(w * (c.isHovered ? 0.49 : 0.41), width),height:max(3,h*0.065))
                }.frame(maxWidth:.infinity,alignment:.leading).padding(.horizontal,w*0.048)
            }.padding(.horizontal,3)
        } else {
            let tiny = h < 40 || w < 54
            let unitSize = max(10,min(13,h*0.19))
            let withUnit = (w - 10 - 2.32 * unitSize) >= digits * 7.8
            let size = max(11,min(h * (tiny ? 0.53 : 0.40), (w - (withUnit ? 10 + unitSize*2.32 : 8)) * 1.46 / digits))
            VStack(spacing:0) {
                if !withUnit && h >= 23 { Capsule().fill(coral).frame(width:w*0.53,height:2) }
                HStack(alignment:.firstTextBaseline,spacing:2) {
                    Text(String(n)).font(type(size,.bold)).monospacedDigit().foregroundStyle(pen)
                    if withUnit { Text(unit).font(type(unitSize)) }
                }.cleanPaper(1)
                if !tiny {
                    caption(title,width:w-11,size:h >= 54 ? min(17,h*0.24,max(10,size*0.85)) : 11,handwritten:h>=54).cleanPaper(1)
                    if h >= 53 { Marker().frame(width:w*0.62,height:3) }
                }
            }.padding(.horizontal,4)
        }
    }
}
