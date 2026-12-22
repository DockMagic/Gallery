import DockMagicKit
import SwiftUI

struct TonightsStar: DockWidget {
    let id = "tonights-star"
    let name = "Tonight's Star"
    let symbol = "sparkle"
    var tileWidth: TileWidth { .wide }
    var tileChrome: TileChrome { .fullBleed }
    var handlesGlyphTier: Bool { true }
    var previewStates:[PreviewState] { [.empty,.loading,.failed] }
    var previewExamples:[String] { ["Southern sky"] }
    var popupSizing: PopupSizing {
        let size = CGSize(width:400,height:542)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    func tile(_ c:TileContext) -> some View {
        TimelineView(.periodic(from:.now,by:60)) { t in
            let star = Night(t.date,sample:c.isPreview ? (c.previewExample == "Southern sky" ? 4 : 15) : nil).star
            Face(c:c,name:star.name)
        }
    }
    func popup(_ c:PopupContext) -> some View { Atlas(c:c) }
}

private let ice = Color(red:0.64,green:0.91,blue:1)
private let ink = Color(red:0.015,green:0.085,blue:0.26)
private let cobalt = Color(red:0.025,green:0.26,blue:0.57)
private let paper = LinearGradient(colors:[cobalt,ink],startPoint:.topLeading,endPoint:.bottomTrailing)

private struct Flare: Shape {
    func path(in rect:CGRect) -> Path {
        var path = Path()
        let r = min(rect.width,rect.height)/2
        for i in 0..<16 {
            let a:Double = Double(i)*Double.pi/8
            let d = r * (i%4 == 0 ? 1 : i%2 == 0 ? 0.54 : 0.2)
            let p = CGPoint(x:rect.midX+d*CGFloat(Darwin.cos(a)),y:rect.midY+d*CGFloat(Darwin.sin(a)))
            if i == 0 { path.move(to:p) } else { path.addLine(to:p) }
        }
        path.closeSubpath()
        return path
    }
}

private struct Face:View {
    let c:TileContext
    let name:String
    var body:some View {
        let w = c.size.width, h = c.size.height
        let glyph = c.tier == .glyph && (h < 30 || w < 48)
        let diameter = min(w*0.86,h*(glyph ? 0.83 : (h < 40 ? 0.43 : 0.53)))
        let shape = RoundedRectangle(cornerRadius:min(w,h)*0.21)
        VStack(spacing:0) {
            DMAnimation(c,fps:6) { seconds in
                let wave = (1+sin(seconds*1.65+0.45*sin(seconds*2.3)))/2
                ZStack {
                    Circle().fill(ice.opacity(0.5)).blur(radius:diameter*0.16).scaleEffect(0.48+wave*0.27)
                    Flare().fill(.white).scaleEffect(0.78+wave*0.21)
                    ForEach(0..<4) { i in
                        Circle().fill(ice).frame(width:diameter*0.07).opacity(i%2 == 0 ? 1-wave*0.6 : 0.4+wave*0.6)
                            .offset(x:diameter*(i<2 ? -0.49 : 0.49),y:diameter*[-0.23,0.34,-0.35,0.22][i])
                    }
                }
            }.frame(width:diameter,height:diameter)
            if !glyph {
                let narrow = w < 100 && name.count >= 7
                let stretch:CGFloat = narrow ? min(1,(w-8)/55) : 1
                Text(name)
                    .font(narrow ? .system(size:min(max(11,(w-9)/4.9),h*0.35),weight:.semibold).width(.condensed) :
                            .system(size:min(max(11,h*0.325),26),weight:.semibold,design:.serif))
                    .minimumScaleFactor(narrow ? 0.91 : 0.49).lineLimit(1)
                    .frame(width:(w-8)/stretch)
                    .scaleEffect(x:stretch,y:1).frame(width:w-8)
            }
        }
        .foregroundStyle(.white).frame(width:w,height:h)
        .background(paper,in:shape)
        .overlay(shape.strokeBorder(ice.opacity(c.isPopupOpen ? 1 : c.isHovered ? 0.8 : 0.36),lineWidth:c.isPopupOpen ? 2 : 1))
        .brightness(c.isPressed ? -0.16 : c.isHovered ? 0.08 : 0)
        .scaleEffect(c.isPressed ? 0.93 : 1).tileValue(name)
    }
}

private struct MapPrint:View {
    let star:Beacon
    let preview:Bool
    @State private var progress:CGFloat = 0
    @Environment(\.accessibilityReduceMotion) var reduced
    var body:some View {
        let chart = star.chart
        let left = chart.points.map(\.x).min()!
        let width = chart.points.map(\.x).max()! - left
        let height = chart.points.map(\.y).max()!
        let scale = min(263/width,131/height)
        let points = chart.points.map { CGPoint(x:178+($0.x-left-width/2)*scale,y:91+($0.y-height/2)*scale) }
        ZStack {
            Canvas { ctx,size in
                var seed:UInt64 = 939
                func random() -> CGFloat {
                    seed = seed &* 6364136223846793005 &+ 1
                    return CGFloat(seed >> 32)/4294967296
                }
                for i in 0..<3500 {
                    let d:CGFloat = i < 110 ? 0.6+random()*1.4 : 0.75
                    let p = CGRect(x:random()*size.width,y:random()*size.height,width:d,height:d)
                    ctx.fill(Path(ellipseIn:p),with:.color(ice.opacity(i<110 ? 0.52 : 0.13)))
                }
                for x in stride(from:8,to:356,by:10) {
                    let length:CGFloat = x%50 == 8 ? 6 : 3
                    for y:CGFloat in [0,182-length] {
                        ctx.fill(Path(CGRect(x:CGFloat(x),y:y,width:1,height:length)),with:.color(ice.opacity(0.5)))
                    }
                }
            }
            Path { p in
                for stroke in chart.strokes {
                    p.move(to:points[stroke[0]])
                    for i in stroke.dropFirst() { p.addLine(to:points[i]) }
                }
            }.trim(from:0,to:preview || reduced ? 1 : progress).stroke(ice.opacity(0.86),lineWidth:1.6)
            ForEach(points.indices,id:\.self) { i in
                if i == star.focus {
                    ZStack {
                        Circle().fill(cobalt).frame(width:13)
                        Circle().stroke(ice.opacity(0.55)).frame(width:25)
                        Flare().fill(.white).shadow(color:ice,radius:5)
                    }.frame(width:35,height:35).position(points[i])
                } else {
                    Circle().fill(.white).frame(width:i%3 == 0 ? 8 : 6).shadow(color:ice,radius:3).position(points[i])
                }
            }
        }.frame(width:356,height:182)
        .background(RadialGradient(colors:[cobalt,ink],center:.center,startRadius:12,endRadius:218))
        .overlay(Rectangle().strokeBorder(ice.opacity(0.4)))
        .onAppear { withAnimation(.easeInOut(duration:2.3)) { progress = 1 } }
    }
}

private struct Atlas:View {
    let c:PopupContext
    @ObservedObject var journal = Journal.shared
    var southern:Bool { c.isPreview ? c.previewExample == "Southern sky" : journal.south }
    func label(_ text:String) -> some View {
        Text(text).font(.system(size:11,weight:.bold)).tracking(1.6).foregroundStyle(ice)
    }
    var body:some View {
        TimelineView(.periodic(from:.now,by:60)) { t in
            let n = Night(c.isPreview ? Date(timeIntervalSince1970: southern ? 1798000000 : 1783000000) : t.date,sample:c.isPreview ? (southern ? 4 : 15) : nil)
            let star = n.star
            let marked = c.isPreview ? southern : journal.seen.contains(star.name)
            let failed = c.isPreview ? c.previewState == .failed : journal.failed
            let loading = c.isPreview ? c.previewState == .loading : !journal.ready
            VStack(alignment:.leading,spacing:0) {
                HStack {
                    label("TONIGHT’S STAR")
                    Spacer()
                    Text(star.chart.title).font(.system(size:14,weight:.medium)).foregroundStyle(ice)
                }
                HStack(alignment:.firstTextBaseline) {
                    Text(star.name).font(.system(size:34,weight:.semibold,design:.serif))
                    Spacer()
                    Text("≈ \(star.years) light years").font(.system(size:15,weight:.medium))
                }.padding(.bottom,10)
                MapPrint(star:star,preview:c.isPreview).id(star.name)
                Text(star.fact).font(.system(size:15,design:.serif)).lineSpacing(2)
                    .frame(height:49,alignment:.leading)
                Spacer()
                label("WHEN THE LIGHT LEFT")
                Text(n.history).frame(height:40,alignment:.leading)
                Spacer()
                HStack {
                    label("WHERE TO LOOK")
                    Spacer()
                    Picker("Hemisphere",selection:Binding(get:{ southern },set:{journal.select($0)})) {
                        Text("Northern").tag(false)
                        Text("Southern").tag(true)
                    }.labelsHidden().pickerStyle(.segmented).frame(width:174).disabled(loading)
                }
                Text(n.guide(south:southern)).frame(height:43,alignment:.leading)
                Spacer()
                HStack {
                    if failed {
                        Text(loading ? "Journal unavailable" : "Changes unsaved")
                        Spacer()
                        Button("Retry") { Task { if loading { await journal.load() } else { journal.save() } } }
                    } else {
                        let count = c.isPreview ? (southern ? 5 : 0) : journal.seen.count
                        Text(loading ? "Opening journal" : "\(count) of \(Beacon.all.count) seen").foregroundStyle(ice)
                        Spacer()
                        Button { journal.toggle(star) } label: {
                            Label(marked ? "Seen" : "Mark as seen",systemImage:marked ? "checkmark.circle.fill" : "circle")
                                .font(.system(size:14,weight:.semibold)).foregroundStyle(ink)
                                .frame(width:145,height:35).background(ice,in:Capsule())
                        }.buttonStyle(.plain).disabled(loading).help(marked ? "Remove from seen stars" : "Add to seen stars")
                    }
                }.frame(height:36)
            }
            .font(.system(size:14)).foregroundStyle(.white)
            .padding(22).frame(width:400,height:542)
            .background(LinearGradient(colors:[cobalt,ink,ink],startPoint:.topLeading,endPoint:.bottomTrailing))
            .environment(\.colorScheme,.dark)
        }.task { if !c.isPreview { await journal.load() } }
    }
}
