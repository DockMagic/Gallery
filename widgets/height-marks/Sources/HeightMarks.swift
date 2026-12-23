import DockMagicKit
import SwiftUI
import Combine

struct HeightMarks: DockWidget {
    let id = "height-marks", name = "Height Marks", symbol = "ruler"
    var tileChrome:TileChrome { .fullBleed }
    var tileWidth:TileWidth { .extraWide }
    var handlesGlyphTier:Bool {true}
    var popupSizing:PopupSizing {
        let s = CGSize(width:550,height:430)
        return PopupSizing(preferred:s,min:s,max:s)
    }
    var previewStates:[PreviewState] {[.empty,.loading,.failed]}
    var previewExamples:[String] {["Add","Compare"]}
    func tile(_ c:TileContext)->some View { Face(c:c) }
    func popup(_ c:PopupContext)->some View { Page(c:c) }
}
let ink = Color(red:0.19,green:0.22,blue:0.23)
let teal = Color(red:0.08,green:0.38,blue:0.36)
let rust = Color(red:0.64,green:0.25,blue:0.13)
let paper = Color(red:1,green:0.975,blue:0.91)
func hand(_ size:CGFloat)->Font {.custom("Noteworthy-Bold",size:size)}
struct Jamb:View {
    var trim:CGFloat
    var ticks = true
    var body:some View {
        Canvas {ctx,s in
            let w = trim
            let h = s.height
            func band(_ x:CGFloat,_ width:CGFloat,_ colors:[Color]) {
                ctx.fill(Path(CGRect(x:x,y:0,width:width,height:h)),with:.linearGradient(Gradient(colors:colors),startPoint:CGPoint(x:x,y:0),endPoint:CGPoint(x:x+width,y:0)))
            }
            band(0,s.width,[.white,Color(white:0.94),.white,Color(white:0.86)])
            band(0,w,[.white,Color(white:0.89),Color(white:0.62),.white,.white,Color(white:0.78),Color(white:0.54),.white])
            band(s.width-w*0.45,w*0.45,[.white,Color(white:0.67),.white,Color(white:0.8)])
            for i in 0..<Int(s.width) {
                let x = CGFloat(i), y = h * abs(sin(x*19))
                ctx.fill(Path(CGRect(x:x,y:y,width:0.5,height:h*0.44)),with:.color(ink.opacity(0.04)))
            }
            guard ticks else {return}
            for i in 0...Int(h/7) {
                ctx.fill(Path(CGRect(x:w,y:CGFloat(i)*7,width:i%5 == 0 ? w*0.8:w*0.38,height:1)),with:.color(ink.opacity(0.68)))
            }
        }
    }
}
struct Pencil:Shape {
    func path(in r:CGRect)->Path {
        var p = Path()
        p.move(to:CGPoint(x:0,y:1.5))
        p.addQuadCurve(to:CGPoint(x:r.width,y:0.5),control:CGPoint(x:r.midX,y:2))
        p.addLine(to:CGPoint(x:r.width*0.13,y:2.5))
        return p
    }
}
struct LineMark:View {
    var fresh:Bool
    var color:Color
    @State private var drawn = false
    @Environment(\.accessibilityReduceMotion) var reduce
    var body:some View {
        Pencil().trim(from:0,to:!fresh || drawn || reduce ? 1:0).stroke(color,lineWidth:1.1).frame(height:3)
            .onAppear {if fresh && !reduce {withAnimation(.easeOut(duration:0.36)){drawn = true}}}
    }
}
func change(_ child:Child,_ i:Int)->String {
    guard i>0,child.marks.indices.contains(i) else {return "First mark"}
    return number(child.marks[i].cm-child.marks[i-1].cm,sign:true)+" cm"
}
struct Face:View {
    let c:TileContext
    @State private var offset = 0
    @State private var lastScroll = Date.distantPast
    @ObservedObject var model = Ledger.shared
    var body:some View {
        let w = c.size.width, h = c.size.height
        let full = c.tier == .full
        let all = c.isPreview ? Book.example.children:model.book.children
        let index = all.indices.contains(offset) ? offset : 0
        let list = Array(all.dropFirst(index).prefix(2)) + Array(all.prefix(index).prefix(max(0,2-all.count+index)))
        let failed = c.isPreview ? c.previewState == .failed:model.failed
        let loading = c.isPreview ? c.previewState == .loading:!model.ready
        let empty = list.isEmpty || c.previewState == .empty
        let count = full ? 2:1
        let shown = list.prefix(count).sorted { ($0.marks.last?.cm ?? 0) > ($1.marks.last?.cm ?? 0) }
        let scale = FrameScale((full ? list : all).compactMap { $0.marks.last?.cm })
        let wall = min(22, max(3, w * 0.07))
        let trim = min(20, max(4, w * 0.08))
        let strokeWidth = min(36, w * 0.11)
        let start = wall + trim
        let inset = start + strokeWidth + (w < 60 ? 1 : 4)
        ZStack {
            Color(red:0.52,green:0.68,blue:0.63)
            Jamb(trim:trim,ticks:false)
                .shadow(color:.black.opacity(0.52),radius:wall*0.32,x:-wall*0.22)
                .padding(.leading,wall)
            if failed || loading || empty {
                VStack(spacing:1) {
                    Text(failed ? (w<60 ? "Retry":"Check marks"):loading ? (w<60 ? "Wait":"Reading"): (w<60 ? "Add":"Height Marks")).font(hand(full ? 14:11))
                    Pencil().stroke(teal,lineWidth:1).frame(height:3)
                    if full {Text(failed ? "Open to retry":loading ? "Height log":"Add a mark").font(.system(size:11))}
                }.lineLimit(1).minimumScaleFactor(0.85).padding(.leading,start).padding(.trailing,trim*0.5)
            } else {
                ForEach(Array(shown.enumerated()),id:\.element.name) { i, child in
                    if let last = child.marks.last {
                        let y:CGFloat = h * CGFloat(scale.position(last.cm))
                        let row = h / CGFloat(max(1, shown.count))
                        let center = row * (CGFloat(i)+0.5)
                        let late = Day.late(last.date,model.today)
                        let tone = late ? rust : teal
                        LineMark(fresh:!c.isPreview && model.stroke == child.name+last.date,color:ink)
                            .id(model.stroke+child.name)
                            .frame(width:strokeWidth)
                            .position(x:start+strokeWidth/2,y:y)
                        if abs(y-center) > 2 && w >= 60 {
                            Path { p in
                                p.move(to:CGPoint(x:start+strokeWidth-2,y:y))
                                p.addLine(to:CGPoint(x:inset-1,y:center))
                            }.stroke(tone.opacity(0.65),lineWidth:0.8)
                        }
                        label(child,last,tone,late,row)
                            .lineLimit(1).minimumScaleFactor(0.8)
                            .padding(.leading,inset).padding(.trailing,max(2,trim*0.5))
                            .frame(width:w,height:row).position(x:w/2,y:center)
                    }
                }
            }
        }.foregroundStyle(ink).clipShape(RoundedRectangle(cornerRadius:5))
        .overlay(RoundedRectangle(cornerRadius:5).strokeBorder(teal.opacity(Double(c.isPopupOpen ? 1:c.isHovered ? 0.6:0)),lineWidth:2))
        .brightness(c.isPressed ? -0.16:0)
        .onChange(of:model.stroke) { _, key in if !key.isEmpty {offset = 0} }
        .onReceive(DM.tileScrolls) { event in
            guard event.widget == "height-marks", all.count > count, !c.isPreview, Date().timeIntervalSince(lastScroll) > 0.32 else {return}
            let delta = event.delta.height == 0 ? event.delta.width:event.delta.height
            guard delta != 0 else {return}
            offset = (index + (delta < 0 ? 1:-1) + all.count) % all.count
            lastScroll = Date()
        }
    }

    @ViewBuilder func label(_ person:Child,_ mark:Mark,_ tone:Color,_ late:Bool,_ row:CGFloat)->some View {
        let w = c.size.width
        let large = w >= 145
        let delta = person.marks.count > 1 ? number(mark.cm-person.marks[person.marks.count-2].cm,sign:true) : "First"
        let title = Text(person.name).font(hand(large ? min(17,row*0.46):10))
        let value = Text(number(mark.cm)+(w >= 69 ? " cm":""))
            .font(.system(size:large ? min(24,row*0.62):w >= 69 ? 15:w >= 45 ? 13:11,weight:.bold,design:.rounded))
            .minimumScaleFactor(0.7)
        let growth = Text(delta).foregroundStyle(tone).font(.system(size:large ? min(15,row*0.41):10,weight:.semibold))
        if large && w < 205 {
            HStack(spacing:2) {
                VStack(alignment:.leading,spacing:0) {
                    HStack(spacing:1) {
                        if late {Image(systemName:"clock.fill").font(.system(size:10)).foregroundStyle(rust)}
                        Text(person.name).font(hand(11))
                    }.frame(height:13)
                    Text(delta).font(.system(size:10,weight:.bold)).foregroundStyle(tone)
                }.frame(width:w*0.26,alignment:.leading)
                value.frame(maxWidth:.infinity,alignment:.trailing)
            }
        } else if large {
            HStack(spacing:3) {
                if late {Image(systemName:"clock.fill").font(.system(size:10)).foregroundStyle(rust)}
                VStack(alignment:.leading,spacing:0) {
                    title
                    if row >= 48 && w >= 235 {Text(Day.label(mark.date)).font(hand(11))}
                }.frame(maxWidth:.infinity,alignment:.leading)
                value.layoutPriority(2)
                growth.layoutPriority(1)
            }
        } else {
            VStack(spacing:0) {
                HStack(spacing:1) {
                    if late && w >= 69 {Image(systemName:"clock.fill").font(.system(size:10)).foregroundStyle(rust)}
                    title
                    if w >= 65 {Spacer(minLength:0);growth.layoutPriority(1)}
                }.frame(height:row < 26 ? 10:13)
                value.frame(height:row < 26 ? 12:17)
            }.frame(maxWidth:.infinity)
        }
    }
}
