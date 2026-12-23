import DockMagicKit
import SwiftUI

let ink = Color(red:0.10,green:0.22,blue:0.23)
let paper = Color(red:0.98,green:0.95,blue:0.86)
let redInk = Color(red:0.68,green:0.20,blue:0.15)
let blueInk = Color(red:0.08,green:0.36,blue:0.42)
let diarySize = CGSize(width:512,height:622)

struct CuffDiary: DockWidget {
    let id = "cuff-diary"
    let name = "Cuff Diary"
    let symbol = "heart.text.square"
    var tileWidth: TileWidth { .extraWide }
    var tileChrome: TileChrome { .fullBleed }
    var handlesGlyphTier: Bool { true }
    var previewExamples:[String] { ["New week"] }
    var previewStates:[PreviewState] { [.empty,.loading,.failed] }
    var popupSizing: PopupSizing { PopupSizing(preferred:diarySize,min:diarySize,max:diarySize) }
    func tile(_ c:TileContext) -> some View { Face(c:c) }
    func popup(_ c:PopupContext) -> some View { Page(c:c) }
}

struct Face:View {
    let c:TileContext
    @ObservedObject var m = Diary.shared
    var body:some View {
        let b = c.isPreview ? m.example(c.previewState) : m.book
        let wait = c.isPreview ? c.previewState == .loading : m.loading
        let error = c.isPreview ? c.previewState == .failed : m.failed || m.unsaved
        let w = c.size.width, h = c.size.height
        let full = c.tier == .full, tiny = c.tier == .glyph
        let side = c.edge != .bottom
        let status = wait ? "Loading" : error ? "Retry" : b.rows.isEmpty ? "Add reading" : "Day 1 only"
        let foot = b.index(m.now)>6 ? "Week ended" : "\(b.missing(m.now)) left today"
        let value = b.average.isEmpty || error || wait ? status : b.average
        let size = full ? (side ? 17:min(32,h*0.36)) : tiny ? 12.0 : min(19,h*0.4)
        HStack(spacing:side ? 2:6) {
            Gauge(values:wait || error ? [] : b.mean())
                .frame(width:side ? (tiny ? 9:full ? 16:12) : full ? min(72,w*0.30):18)
            VStack(spacing:0) {
                if full {
                    HStack(spacing:3) {
                        Text(side ? "Pressure" : "Blood pressure").font(.system(size:side ? 11:min(18,h*0.23),weight:.bold,design:.serif))
                    }
                }
                if side && !full {
                    if value == status && tiny {
                        Image(systemName:wait ? "clock" : error ? "exclamationmark.circle" : "square.and.pencil")
                    } else if value == status {
                        Text(wait ? "Wait" : error ? "Retry" : b.rows.isEmpty ? "Add" : "Day 1").font(.system(size:11,weight:.bold))
                    } else {
                        VStack(spacing:-3) {
                            ForEach(0..<2,id:\.self) { i in
                                Text(String(b.mean()[i])).foregroundStyle(i==0 ? redInk:blueInk)
                            }
                        }.font(.system(size:tiny ? 11 : min(16,h*0.42),weight:.bold,design:.rounded))
                    }
                } else {
                    Text(side && value == "Add reading" ? "Add" : value)
                        .font(.system(size:value == status ? min(size,full && !side ? 14:11):size,weight:.bold,design:.rounded))
                        .monospacedDigit().minimumScaleFactor(0.74)
                }
                if !tiny && (!side || full || h>=48) && !error && !wait {
                    Text(side ? (b.index(m.now)>6 ? "Ended" : "\(b.missing(m.now)) left") : foot)
                        .font(.system(size:full ? 12:10,weight:.semibold)).foregroundStyle(blueInk)
                }
            }.lineLimit(1)
        }
        .foregroundStyle(ink).padding(.horizontal,side ? (tiny ? 1:4):6).padding(.vertical,tiny || (side && !full) ? 1:4)
        .frame(width:w,height:h)
        .background(paper)
        .overlay(RoundedRectangle(cornerRadius:min(10,h/5)).strokeBorder(brass,lineWidth:full ? 2:1))
        .overlay(RoundedRectangle(cornerRadius:min(10,h/5)).strokeBorder(c.isPressed ? ink : c.isPopupOpen ? redInk : c.isHovered ? blueInk : Color.clear,lineWidth:c.isPressed ? 3:1.5))
        .clipShape(RoundedRectangle(cornerRadius:min(10,h/5)))
        .scaleEffect(c.isPressed ? 0.96 : 1)
        .offset(y:c.isHovered && !c.isPressed ? -1:0)
        .tileValue("Blood pressure, \(value), \(foot)")
    }
}

struct Trace:View {
    let book:Book
    let rising:Int
    @Environment(\.accessibilityReduceMotion) var reduce
    let trigger:Int
    var body:some View {
        let points = (0..<7).map { book.mean($0*4..<$0*4+4) }
        let scale = PressureScale(points.flatMap{$0})
        Color.clear.keyframeAnimator(initialValue:CGFloat(1),trigger:reduce ? 0:trigger) { _,progress in
            Canvas { g,s in
                let width = s.width-32, height = s.height-18
                let dx = width/7
                for i in 0...30 {
                    let y = 9 + height*CGFloat(i)/30
                    g.fill(Path(CGRect(x:32,y:y,width:width,height:i%5==0 ? 1:0.5)),with:.color(redInk.opacity(i%5==0 ? 0.36:0.16)))
                    if i%5==0 {
                        g.draw(Text(String(scale.limit*(30-i)/30)).font(.system(size:10,design:.monospaced)).foregroundColor(ink),at:CGPoint(x:28,y:y),anchor:.trailing)
                    }
                }
                for i in 0...35 {
                    g.fill(Path(CGRect(x:32+CGFloat(i)*dx/5,y:9,width:i%5==0 ? 1:0.5,height:height)),with:.color(blueInk.opacity(i%5==0 ? 0.34:0.15)))
                }
                var tops = [[CGPoint](),[CGPoint]()]
                for (day,pair) in points.enumerated() {
                    for j in 0...1 {
                        let x = 32+dx*(CGFloat(day)+0.5)+(j==0 ? -8:8)
                        let amount = day==rising && !reduce ? progress:1
                        let level = pair.count==2 ? scale.level(pair[j])*amount:0
                        tube(&g,CGRect(x:x-5,y:9,width:10,height:height),level,j==0 ? redInk:silver)
                        if pair.count==2 { tops[j].append(CGPoint(x:x,y:9+height*(1-level))) }
                    }
                }
                for j in 0...1 {
                    let color = j==0 ? redInk:blueInk
                    var line = Path()
                    line.addLines(tops[j])
                    g.stroke(line,with:.color(paper),lineWidth:4)
                    g.stroke(line,with:.color(color),lineWidth:2)
                    for pt in tops[j] {
                        let rect = CGRect(x:pt.x-4,y:pt.y-4,width:8,height:8)
                        let mark = j==0 ? Path(ellipseIn:rect):Path(rect)
                        g.stroke(mark,with:.color(paper),lineWidth:2)
                        g.fill(mark,with:.color(color))
                    }
                }
            }
        } keyframes: { _ in
            MoveKeyframe(CGFloat(0))
            CubicKeyframe(CGFloat(1),duration:0.48)
        }
    }
}
