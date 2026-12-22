import DockMagicKit
import SwiftUI
import AppKit

func shortened(_ title: String, width: CGFloat, size: CGFloat) -> String {
    let font = NSFont.systemFont(ofSize:size, weight:.black)
    func fits(_ text:String) -> Bool {
        (text as NSString).size(withAttributes:[.font:font]).width <= width
    }
    if fits(title) { return title }
    var result = ""
    for letter in title {
        if !fits(result + String(letter) + "…") { break }
        result.append(letter)
    }
    return result.trimmingCharacters(in:.whitespaces) + "…"
}

private let lime = Color(red:0.78,green:1,blue:0.13)
private let pink = Color(red:1,green:0.23,blue:0.66)
private let paper = Color(red:1,green:0.98,blue:0.91)
private extension View {
    func box(_ color: Color, _ width: CGFloat = 2) -> some View {
        background(color).overlay(Rectangle().strokeBorder(.black,lineWidth:width))
    }
}
struct CuriositySpike: DockWidget {
    let id = "curiosity-spike"
    let name = "Curiosity Spike"
    let symbol = "chart.line.uptrend.xyaxis"
    var tileWidth: TileWidth { .wide }
    var tileChrome: TileChrome { .fullBleed }
    var handlesGlyphTier: Bool { true }
    var refreshInterval: TimeInterval? { 21600 }
    var previewStates: [PreviewState] { [.loading,.failed] }
    var popupSizing: PopupSizing {
        let size = CGSize(width:488,height:590)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    func tile(_ c: TileContext) -> some View { SpikeTile(c:c) }
    func popup(_ c: PopupContext) -> some View { Board(c:c) }
}

private struct Rocket: View {
    var body: some View {
        Canvas { ctx,s in
            let w = s.width, h = s.height
            func point(_ x:CGFloat,_ y:CGFloat)->CGPoint { CGPoint(x:x*w,y:y*h) }
            let width = max(1.5,min(w*0.06,h*0.12))
            let r = min(h*0.88,w*0.50)
            let end = CGPoint(x:w-r*0.54,y:r*0.54)
            var line = Path()
            line.move(to:point(0.02,0.84))
            for p in [point(0.19,0.49),point(0.31,0.74),point(0.40,0.29),point(0.48,0.68),CGPoint(x:end.x-r*0.34,y:end.y+r*0.34)] { line.addLine(to:p) }
            ctx.stroke(line,with:.color(.black),style:StrokeStyle(lineWidth:width,lineCap:.round,lineJoin:.round))
            ctx.translateBy(x:end.x,y:end.y)
            ctx.scaleBy(x:r,y:r)
            var ship = Path()
            ship.move(to:CGPoint(x:0.46,y:-0.46))
            for (x,y) in [(-0.04,-0.38),(-0.49,-0.04),(-0.22,0.0),(-0.23,0.22),(0,0.21),(0.04,0.49),(0.38,0.04)] {
                ship.addLine(to:CGPoint(x:x,y:y))
            }
            ship.closeSubpath()
            ctx.fill(ship,with:.color(pink))
            ctx.stroke(ship,with:.color(.black),style:StrokeStyle(lineWidth:0.085,lineJoin:.round))
            ctx.fill(Path(ellipseIn:CGRect(x:0.035,y:-0.235,width:0.2,height:0.2)),with:.color(.black))
        }
    }
}

private struct SpikeTile: View {
    let c: TileContext
    @ObservedObject var model = SpikeModel.shared
    var body: some View {
        let h = c.size.height
        let glyph = c.tier == .glyph
        let chart = c.isPreview ? (c.previewState == .failed || c.previewState == .loading ? nil : Chart.sample) : model.chart
        let failed = c.isPreview ? c.previewState == .failed : model.error != nil
        let label = chart?.rows.first?.title ?? (failed ? "Retry" : "Loading")
        VStack(spacing:1) {
            Rocket().padding(.horizontal,3)
            if !glyph {
                let fontSize = min(19,max(10,h*0.24))
                Text(shortened(label,width:c.size.width-17,size:fontSize)).font(.system(size:fontSize,weight:.black))
                    .lineLimit(1).minimumScaleFactor(0.8)
                    .frame(maxWidth:.infinity).padding(.horizontal,2)
                    .background(failed ? pink : .clear)
            }
        }
        .foregroundStyle(.black).padding(4)
        .frame(width:c.size.width-4,height:h-4)
        .box(c.isPopupOpen ? paper : c.isHovered ? .white : lime,2)
        .overlay(alignment:.bottom) { if c.isPopupOpen { Rectangle().fill(pink).frame(height:2).padding(.horizontal,3) } }
        .scaleEffect(c.isPressed ? 0.88 : 1)
        .tileValue(label)
        .dmRefresh { if !c.isPreview { await model.refresh() } }
    }
}

struct Trend: View, Animatable {
    let values: [Int?]
    var progress: CGFloat
    var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }
    var fraction: CGFloat { min(1, max(0, progress)) }
    var body: some View {
        Canvas { ctx,size in
            let valid = values.compactMap { $0 }
            let low = valid.min() ?? 0
            let range = max(1,(valid.max() ?? 0)-low)
            var path = Path()
            var previous: CGPoint?
            var length: CGFloat = 0
            var dots: [(point: CGPoint, distance: CGFloat, last: Bool)] = []
            for (i,v) in values.enumerated() {
                guard let v else { previous = nil; continue }
                let x = 3 + CGFloat(i)*(size.width-6)/6
                let y = size.height-3-CGFloat(v-low)/CGFloat(range)*(size.height-6)
                let p = CGPoint(x:x,y:y)
                if let previous {
                    length += hypot(x - previous.x, y - previous.y)
                    path.addLine(to:p)
                } else {
                    path.move(to:p)
                }
                previous = p
                dots.append((p, length, i == 6))
            }
            guard fraction > 0 else { return }
            let visible = path.trimmedPath(from:0, to:fraction)
            ctx.stroke(visible,with:.color(.black),style:StrokeStyle(lineWidth:2,lineJoin:.round))
            for dot in dots where fraction == 1 || dot.distance < length * fraction {
                let r: CGFloat = dot.last ? 3 : 1.5
                let bounds = CGRect(x:dot.point.x-r,y:dot.point.y-r,width:2*r,height:2*r)
                ctx.fill(Path(ellipseIn:bounds),with:.color(dot.last ? pink : .black))
            }
        }
    }
}

private struct Ranking: View {
    let chart: Chart
    let preview: Bool
    let open: (Topic)->Void
    @Environment(\.accessibilityReduceMotion) var reduce
    @State private var entered = false
    var body: some View {
        let show = preview || reduce || entered
        let leaders = chart.leaders
        VStack(spacing:0) {
            ForEach(chart.rows.indices,id:\.self) { i in
                let row = chart.rows[i]
                let hot = leaders.contains(i)
                Button { open(row) } label: {
                    HStack(spacing:9) {
                        Text("\(i+1)").font(.system(size:18,weight:.black))
                            .frame(width:35,height:42).background(hot ? pink : lime)
                            .overlay(alignment:.trailing) { Color.black.frame(width:2) }
                        VStack(alignment:.leading,spacing:4) {
                            Text(shortened(row.title,width:145,size:14)).font(.system(size:14,weight:.bold)).lineLimit(1)
                            GeometryReader { g in
                                Rectangle().fill(hot ? pink : lime)
                                    .frame(width:g.size.width*CGFloat(row.views)/CGFloat(chart.rows[0].views))
                                    .scaleEffect(x:show ? 1 : 0,y:1,anchor:.leading)
                            }.frame(height:6).box(.white,1)
                        }.frame(maxWidth:.infinity,alignment:.leading)
                        Trend(values:row.history, progress:show ? 1 : 0)
                            .frame(width:66,height:23)
                            .animation(reduce || preview ? nil : .easeOut(duration:0.36).delay(Double(i)*0.04),value:entered)
                        Text(row.views.formatted(.number.locale(Locale(identifier:"en_US"))))
                            .font(.system(size:13,weight:.bold)).monospacedDigit()
                            .fixedSize().frame(width:77,alignment:.trailing)
                        Text(row.delta).frame(width:63,height:24)
                            .background(hot ? pink : .clear)
                        Image(systemName:"arrow.up.right").font(.system(size:11,weight:.bold)).padding(.trailing,9)
                    }
                    .font(.system(size:12,weight:.bold,design:.monospaced)).lineLimit(1)
                    .background(paper).overlay(alignment:.bottom) { Color.black.frame(height:2) }
                    .contentShape(Rectangle())
                }.buttonStyle(.plain).help(row.title)
                .offset(x:show ? 0 : -9).opacity(show ? 1 : 0)
                .animation(reduce || preview ? nil : .spring(duration:0.29,bounce:0.15).delay(Double(i)*0.04),value:entered)
            }
        }.onAppear { entered = true }
    }
}

private struct Board: View {
    let c: PopupContext
    @ObservedObject var model = SpikeModel.shared
    var body: some View {
        let busy = c.isPreview ? c.previewState == .loading : model.busy
        let error = c.isPreview ? (c.previewState == .failed ? "Yesterday’s feed is unavailable" : nil) : model.error
        let chart = c.isPreview ? (busy || error != nil ? nil : Chart.sample) : model.chart
        let day = chart?.day ?? ""
        VStack(spacing:0) {
            HStack(spacing:10) {
                Rocket().frame(width:56,height:31)
                Text("CURIOSITY SPIKE").font(.system(size:24,weight:.black)).italic()
                Spacer()
                Menu {
                    ForEach(Edition.allCases,id:\.self) { e in
                        Button(e.title) { Task { await model.refresh(e) } }
                    }
                } label: {
                    Text(c.isPreview ? "English" : model.edition.title)
                        .font(.system(size:13,weight:.heavy))
                }.menuStyle(.borderlessButton).menuIndicator(.hidden).frame(width:100,height:32).box(pink)
                .overlay(alignment:.trailing) { Image(systemName:"chevron.down").padding(.trailing,9).allowsHitTesting(false) }
                .environment(\.colorScheme,.light).disabled(busy)
            }.padding(.horizontal,12).frame(height:57).background(lime)
            HStack(spacing:9) {
                Text(chart == nil ? "TOP TEN" : "TOP 10 · \(day.prefix(4))-\(day.dropFirst(4).prefix(2))-\(day.suffix(2)) UTC")
                Spacer()
                Text("7 DAYS").frame(width:66)
                Text("VIEWS").frame(width:77,alignment:.trailing)
                Text("1 DAY").frame(width:63)
            }.padding(.leading,10).padding(.trailing,29).frame(height:27)
            .foregroundStyle(.white).background(.black)
            if let chart {
                Ranking(chart:chart,preview:c.isPreview) { topic in
                    Task {
                        do {
                            try await DM.openURL("https://\(chart.edition.rawValue).wikipedia.org/wiki/" + topic.path)
                            model.linkFailed = false
                        } catch { model.linkFailed = true }
                    }
                }.id(chart.edition.rawValue + day)
            } else {
                VStack(spacing:18) {
                    Rocket().frame(width:135,height:68)
                    Text(error ?? "Loading yesterday’s top ten…").font(.headline)
                    if !busy {
                        Button { Task { await model.refresh() } } label: {
                            Text("Try again").padding(10).box(pink)
                        }.buttonStyle(.plain)
                    }
                }.frame(maxWidth:.infinity,maxHeight:.infinity)
            }
            Spacer(minLength:0)
            HStack {
                Rectangle().fill(pink).frame(width:13,height:13).box(pink,1)
                Text("Top daily gains")
                Spacer()
                Text(model.linkFailed ? "Couldn’t open article" : busy ? "Updating…" : chart != nil && error != nil ? "Saved • \(error ?? "")" : "Home & utility pages excluded")
            }.lineLimit(1).minimumScaleFactor(0.78).padding(.horizontal,10).frame(height:42).background(paper)
        }.font(.system(size:11,weight:.bold,design:.monospaced))
        .foregroundStyle(.black).box(paper,3).background(Color.black.offset(x:4,y:4))
        .padding(17).frame(width:c.size.width,height:c.size.height).background(pink)
    }
}
