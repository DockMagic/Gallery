import DockMagicKit
import SwiftUI

struct FlashCount: DockWidget {
    let id = "flash-count"
    let name = "Flash Count"
    let symbol = "cloud.bolt.fill"
    var tileWidth: TileWidth { .wide }
    var tileChrome: TileChrome { .fullBleed }
    var handlesGlyphTier: Bool { true }
    var previewStates: [PreviewState] { [.empty,.loading,.failed] }
    var previewExamples: [String] { ["Waiting for thunder","Miles away"] }
    var popupSizing: PopupSizing {
        let size = CGSize(width:400,height:448)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    func tile(_ c: TileContext) -> some View { StationTile(c:c) }
    func popup(_ c: PopupContext) -> some View { StationPopup(c:c) }
}

let ink = Color(red:0.16,green:0.10,blue:0.23)
let plum = Color(red:0.32,green:0.19,blue:0.45)
let paper = Color(red:1,green:0.951,blue:0.835)
let gold = Color(red:1,green:0.81,blue:0.39)

struct Landscape: View {
    var panoramic = false
    var body: some View {
        Canvas { ctx,size in
            let w = size.width, h = size.height
            func point(_ x:Double,_ y:Double)->CGPoint { CGPoint(x:x*w,y:y*h) }
            func polygon(_ points:[CGPoint],_ color:Color) {
                var path = Path()
                path.addLines(points)
                path.closeSubpath()
                ctx.fill(path,with:.color(color))
            }
            ctx.fill(Path(CGRect(origin:.zero,size:size)),with:.linearGradient(Gradient(colors:[plum,Color(red:0.67,green:0.52,blue:0.75),paper]),startPoint:.zero,endPoint:point(0,0.87)))
            for i in 0..<22 {
                let x = Double(i)/20
                let y = 0.13 + sin(x*11)*0.06 + cos(x*29)*0.035
                ctx.fill(Path(ellipseIn:CGRect(x:x*w-h*0.28,y:y*h-h*0.38,width:h*0.56,height:h*0.52)),with:.color(ink.opacity(0.22)))
            }
            for i in 0..<35 {
                let x = Double(i)/34
                var p = Path()
                let y = 0.25 + 0.27*abs(sin(x*89))
                p.move(to:point(x,y))
                p.addLine(to:point(x-0.06*h/w,y+0.12))
                ctx.stroke(p,with:.color(paper.opacity(0.35)),lineWidth:0.6)
            }
            for layer in 0..<3 {
                var points = [point(0,1)]
                for i in 0...100 {
                    let x = Double(i)/100
                    let a = Double(layer)
                    let y = 0.59+a*0.147+0.09*sin(9*x+a*4)+0.046*cos(17*x+a)+0.017*sin(135*x)
                    points.append(point(x,y))
                }
                polygon(points+[point(1,1)],[plum.opacity(0.55),plum,ink][layer])
            }
            for i in 0..<23 {
                let x = Double(i)/22
                let height = (0.12+0.32*pow(abs(2*x-1),2))*(0.7+0.35*sin(x*67))
                for j in 0...2 {
                    let y = 1-height+Double(j)*height*0.23
                    let d = height*h/w*(0.09+0.035*Double(j))
                    polygon([point(x,y),point(x-d,y+height*0.58),point(x+d,y+height*0.58)],ink)
                }
            }
            func bolt(_ x:Double,_ y:Double)->CGPoint { point(0.52+x*h/w*(panoramic ? 1.55 : 1),panoramic ? y*1.22-0.05 : y) }
            polygon([bolt(0.04,0.09),bolt(-0.16,0.44),bolt(-0.045,0.42),bolt(-0.15,0.76),bolt(0.13,0.325),bolt(0.01,0.35),bolt(0.14,0.09)],gold)
        }.clipped()
    }
}

struct StationTile: View {
    let c: TileContext
    @ObservedObject var recorder = Recorder.shared
    @Environment(\.accessibilityReduceMotion) var reduced

    func wave(_ phase: Double) -> some View {
        Canvas { ctx,size in
            let d = min(size.width,size.height)
            let r = d * (0.10 + 0.59 * phase)
            let circle = Path(ellipseIn:CGRect(x:size.width*0.52-r,y:size.height*0.44-r,width:2*r,height:2*r))
            let alpha = 1-phase*phase
            ctx.stroke(circle,with:.color(ink.opacity(0.55*alpha)),lineWidth:3.5)
            ctx.stroke(circle,with:.color(paper.opacity(alpha)),lineWidth:1.8)
        }.clipped()
    }

    func scene(_ start: Date?, panoramic: Bool = false) -> some View {
        Landscape(panoramic:panoramic).overlay {
            if let start {
                if reduced || c.isPreview { wave(0.46) }
                else {
                    DMAnimation(c,fps:20) { _ in
                        wave(max(0,Date().timeIntervalSince(start)).truncatingRemainder(dividingBy:4)/4)
                    }
                }
            }
        }
    }

    var body: some View {
        let log = c.isPreview ? StormLog.sample(c.previewState,c.previewExample) : recorder.log
        let side = c.edge != .bottom
        let full = c.tier == .full
        let tiny = c.tier == .glyph
        let w = c.size.width, h = c.size.height
        let waiting = log.start != nil
        let blank = log.strikes.isEmpty
        let reading = !blank && !waiting && log.issue == nil
        let message: String = {
            if waiting { return full ? "Listen for\nthunder" : "Wait" }
            switch log.issue {
            case "Log error": return full ? "Can’t\nread log" : "Retry"
            case "Loading": return full ? "Loading\nlog" : tiny && side ? "Wait" : "Loading"
            case "Save error": return full ? "Save\nfailed" : "Retry"
            case "Check clock": return full ? "Check\nclock" : "Clock"
            case "Retry flash": return full ? "Try\nagain" : "Retry"
            default: return tiny ? "Start" : "Tap on\nflash"
            }
        }()
        let face = RoundedRectangle(cornerRadius:min(12,h*0.18))
        let info = VStack(spacing:0) {
            if reading {
                if full && !side { Text("STORM").tracking(1.4).font(.system(size:10,weight:.bold,design:.serif)).foregroundStyle(plum) }
                HStack(alignment:.firstTextBaseline,spacing:2) {
                    Text(log.value).font(.system(size:full ? min(32,h*(side ? 0.26 : 0.32)) : tiny ? 13 : 16,weight:.bold,design:.serif))
                    if !(tiny && side) { Text(log.unit).font(.system(size:full ? 13 : 10,weight:.bold,design:.serif)) }
                }.minimumScaleFactor(0.55)
                if tiny && side { Text(log.unit).font(.system(size:10,weight:.bold)) }
                if !tiny {
                    Text(log.trend.isEmpty ? "Strike" : log.trend)
                        .font(.system(size:full ? 11 : 10,weight:.semibold,design:.serif)).minimumScaleFactor(0.84).foregroundStyle(plum)
                }
            } else {
                ForEach(message.components(separatedBy:"\n"),id:\.self) { word in
                    Text(word).font(.system(size:full ? min(24,h*(side ? 0.2 : 0.29)) : 13,weight:.bold,design:.serif))
                        .minimumScaleFactor(0.62)
                }
            }
        }.lineLimit(1).foregroundStyle(ink).padding(.horizontal,side && !full ? 2 : 4).frame(maxWidth:.infinity,maxHeight:.infinity)
        Group {
            if side && full {
                VStack(spacing:0) { scene(log.start,panoramic:true).frame(height:h*0.46); info }
            } else if waiting && (tiny || (side && !full)) {
                scene(log.start)
            } else {
                HStack(spacing:0) {
                    if !side && !tiny { scene(log.start).frame(width:w*(full ? 0.39 : waiting ? 0.43 : 0.27)) }
                    info
                }
            }
        }.frame(width:w,height:h).background(c.isPressed ? gold : paper)
        .clipShape(face).overlay(face.strokeBorder(c.isPopupOpen ? gold : c.isHovered ? plum : ink.opacity(0.24),lineWidth:c.isPopupOpen || c.isHovered ? 3 : 1))
        .tileValue(reading ? "\(log.value) \(log.unit) \(log.trend)" : message)
    }
}

struct Plot: View {
    let log: StormLog
    var body: some View {
        let strikes = log.session
        let top = max(1,ceil(strikes.map(log.distance).max() ?? 1))
        VStack(spacing:5) {
            HStack {
                Text("STORM LOG").tracking(1.4).bold()
                Spacer()
                Text("\(strikes.count) \(strikes.count == 1 ? "strike" : "strikes")" + (strikes.count == StormLog.limit ? " • latest only" : ""))
            }.font(.system(size:12,design:.monospaced))
            if let first = strikes.first, let last = strikes.last {
                HStack(spacing:8) {
                    VStack(alignment:.trailing) {
                        Text("\(Int(top)) \(log.unit)")
                        Spacer()
                        Text("0")
                    }.padding(.vertical,2)
                    Canvas { ctx,size in
                        let w = Double(size.width)-12, h = Double(size.height)-16
                        for i in 0...4 {
                            let y = 8+h*Double(i)/4
                            var line = Path()
                            line.move(to:CGPoint(x:0,y:y))
                            line.addLine(to:CGPoint(x:size.width,y:y))
                            ctx.stroke(line,with:.color(plum.opacity(0.23)),lineWidth:1)
                        }
                        let span = max(0.001,last.time.timeIntervalSince(first.time))
                        let points = strikes.map { s in
                            CGPoint(x:6+w*s.time.timeIntervalSince(first.time)/span,y:8+h*(1-log.distance(s)/top))
                        }
                        var trace = Path()
                        trace.addLines(points)
                        ctx.stroke(trace,with:.color(plum),style:StrokeStyle(lineWidth:2,lineJoin:.round))
                        for (i,p) in points.enumerated() {
                            let latest = i == points.count-1
                            let r = latest ? 5.0 : 3.0
                            let dot = Path(ellipseIn:CGRect(x:p.x-r,y:p.y-r,width:r*2,height:r*2))
                            ctx.fill(dot,with:.color(latest ? gold : paper))
                            ctx.stroke(dot,with:.color(ink),lineWidth:1.6)
                        }
                    }
                }
                HStack {
                    Text(clock(first.time))
                    Spacer()
                    if strikes.count > 1 { Text(clock(last.time)) }
                }.padding(.leading,40)
            } else {
                Text(log.issue == "Log error" ? "Saved log unavailable. Retry to read it again." : log.issue == "Loading" ? "Reading the storm log…" : "Your first strike will appear here.\nDistance is plotted over time.")
                    .multilineTextAlignment(.center).font(.system(size:14,design:.serif))
                    .frame(maxWidth:.infinity,maxHeight:.infinity)
                    .background(plum.opacity(0.06))
            }
        }.font(.system(size:11,design:.monospaced))
    }
    func clock(_ date: Date)->String {
        let format = DateFormatter()
        format.locale = Locale(identifier:"en_US_POSIX")
        format.dateFormat = "HH:mm:ss"
        return format.string(from:date)
    }
}

struct StationPopup: View {
    let c: PopupContext
    @ObservedObject var recorder = Recorder.shared
    @Environment(\.accessibilityReduceMotion) var reduced
    var body: some View {
        let log = c.isPreview ? StormLog.sample(c.previewState,c.previewExample) : recorder.log
        let waiting = log.start != nil
        let failed = log.issue == "Log error"
        let loading = log.issue == "Loading"
        VStack(spacing:0) {
            ZStack(alignment:.leading) {
                Landscape().frame(width:210).frame(maxWidth:.infinity,alignment:.trailing)
                LinearGradient(stops:[.init(color:paper,location:0.47),.init(color:paper.opacity(0),location:0.70)],startPoint:.leading,endPoint:.trailing)
                VStack(alignment:.leading,spacing:3) {
                    Text("Flash Count").font(.custom("Georgia-BoldItalic",size:24))
                    if let last = log.strikes.last {
                        Text("\(log.number(last)) \(log.unit)").font(.system(size:36,weight:.bold,design:.serif))
                        Text((log.trend.isEmpty ? "First strike" : log.trend) + String(format:"  ·  %.1f s",last.seconds))
                    } else {
                        Text(log.issue ?? "No strikes yet").font(.system(size:21,weight:.bold,design:.serif))
                        Text(waiting ? "Listen for thunder" : "Time a strike from indoors")
                    }
                }.font(.system(size:14,weight:.medium,design:.serif)).padding(.leading,20)
            }.frame(height:115)
            Rectangle().fill(ink).frame(height:2)
            HStack {
                Text(log.issue ?? (waiting ? "Waiting for thunder" : "Estimated distance"))
                Spacer()
                if waiting {
                    Button("Cancel") { recorder.change { $0.start = nil } }.frame(height:28)
                } else if !failed && !loading {
                    ForEach([false,true],id:\.self) { miles in
                        Button {
                            recorder.change { $0.miles = miles }
                        } label: {
                            Text(miles ? "Miles" : "Kilometres").padding(.horizontal,9).frame(height:26)
                                .foregroundStyle(log.miles == miles ? paper : plum)
                                .background(log.miles == miles ? plum : plum.opacity(0.09),in:RoundedRectangle(cornerRadius:5))
                        }
                    }
                }
            }.font(.system(size:13,weight:.semibold,design:.serif)).buttonStyle(.plain).frame(height:46).padding(.horizontal,20)
            Button {
                recorder.change { $0.tap(Date()) }
            } label: {
                HStack(spacing:12) {
                    Image(systemName:waiting ? "speaker.wave.3.fill" : "bolt.fill").foregroundStyle(gold)
                    Text(failed ? "Retry log" : loading ? "Loading log" : waiting ? "I hear thunder" : "I see lightning")
                    Text("Space").font(.system(size:11,design:.monospaced)).padding(4).overlay(RoundedRectangle(cornerRadius:4).stroke(paper.opacity(0.6)))
                }.font(.system(size:22,weight:.bold,design:.serif)).foregroundStyle(paper)
                .frame(maxWidth:.infinity).frame(height:72)
                .background {
                    LinearGradient(colors:[plum,ink],startPoint:.topLeading,endPoint:.bottomTrailing)
                    if let start = log.start {
                        if reduced || c.isPreview { ring(0.8) }
                        else {
                            DMAnimation(c,fps:20) { _ in
                                ring(max(0,Date().timeIntervalSince(start)).truncatingRemainder(dividingBy:4)/4)
                            }
                        }
                    }
                }.clipShape(RoundedRectangle(cornerRadius:10)).contentShape(Rectangle())
            }.buttonStyle(.plain).keyboardShortcut(.space,modifiers:[]).disabled(loading).padding(.horizontal,20)
            Plot(log:log).padding(.horizontal,20).padding(.vertical,15)
            HStack(spacing:10) {
                Image(systemName:"house.fill").font(.title2)
                Text("If you can hear thunder, get indoors. Stay there until 30 minutes after the last thunder.")
                    .font(.system(size:14,weight:.semibold,design:.serif)).fixedSize(horizontal:false,vertical:true)
            }.padding(.horizontal,20).frame(maxWidth:.infinity).frame(height:68).background(gold.opacity(0.38))
        }.foregroundStyle(ink).background(paper)
    }
    func ring(_ phase:Double)->some View {
        Color.clear.overlay {
            Circle().stroke(gold.opacity(0.92*(1-pow(phase,4))),lineWidth:4)
                .frame(width:24+360*phase,height:24+360*phase).blur(radius:1.1)
        }.mask { ZStack {
            LinearGradient(stops:[
                .init(color:.white,location:0.14), .init(color:.clear,location:0.34),
                .init(color:.clear,location:0.66), .init(color:.white,location:0.86)
            ],startPoint:.top,endPoint:.bottom)
            HStack { Color.white.frame(width:39); Spacer(); Color.white.frame(width:39) }
            }
        }
    }
}
