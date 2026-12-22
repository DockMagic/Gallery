import DockMagicKit
import SwiftUI

struct BlockRuler: DockWidget {
    let id = "block-ruler"
    let name = "Block Ruler"
    let symbol = "ruler"
    var handlesGlyphTier: Bool { true }
    var tileWidth: TileWidth { .extraWide }
    var tileChrome: TileChrome { .fullBleed }
    var popupSizing: PopupSizing {
        PopupSizing(preferred: CGSize(width: 660, height: 560),
                    min: CGSize(width: 600, height: 526), max: CGSize(width: 710, height: 620))
    }
    var previewStates: [PreviewState] { [.empty] }
    var previewExamples: [String] { ["Next", "Tomorrow", "Templates", "Review"] }
    func tile(_ c: TileContext) -> some View {
        TileRoot(c:c)
    }
    func popup(_ c: PopupContext) -> some View {
        PopupRoot(c:c)
    }
}
struct TileRoot: View {
    var c: TileContext
    var body: some View {
        RulerTile(c: c, model: c.isPreview ? Notebook(example: .example(empty: c.previewState == .empty, next: c.previewExample == "Next")) : .shared)
    }
}
struct PopupRoot: View {
    var c: PopupContext
    var body: some View {
        RulerPopup(c: c, model: c.isPreview ? Notebook(example: .example(empty: c.previewState == .empty, next: c.previewExample == "Next")) : .shared)
    }
}

struct MinuteClock<Content: View>: View {
    var preview: Bool
    @ViewBuilder var content: (Date) -> Content
    var body: some View {
        if preview { content(Book.sampleTime) }
        else {
            TimelineView(.periodic(from: Calendar.current.dateInterval(of: .minute, for: .now)?.start ?? .now, by: 60)) { time in
                content(time.date)
            }
        }
    }
}

struct RulerTile: View {
    let c: TileContext
    @ObservedObject var model: Notebook
    @Environment(\.accessibilityReduceMotion) var reduce
    var body: some View {
        MinuteClock(preview: c.isPreview) { now in
            let face = model.book.face(at: now)
            let title = face?.block.title ?? "Block Ruler"
            let value = face.map { f in
                f.left.map { Scale.duration($0) } ?? Scale.time(f.block.start)
            } ?? "Plan day"
            let caption = face == nil ? "No blocks" : (face?.left != nil ? "left" : (face?.tomorrow == true ? "Tmr" : "Next"))
            let kind = face?.block.kind ?? .focus
            let w = c.size.width, h = c.size.height
            let wide = w > 1.85 * h
            let tiny = h < 34 || w < 48
            let short = face?.left.map { "\($0)m" } ?? value
            let labelSize = wide ? h*0.235 : min(h*0.19,w*0.15)
            let type = NSFont(name:"Baskerville-Bold", size:labelSize) ?? NSFont.boldSystemFont(ofSize:labelSize)
            let available = wide ? w*0.858-5-h*0.24 : (w-12)*1.7
            let fitted = fittedName(title, font:type, width:available)
            let track = h * 0.19
            let ratio = face.flatMap { f in f.left.map { 1 - Double($0)/Double(f.block.length*15) } }
            let shape = RoundedRectangle(cornerRadius: min(10,h*0.16), style: .continuous)
            VStack(spacing: 0) {
                Group {
                    if tiny {
                        if face == nil { Tools().padding(1) }
                        else {
                            Text(wide ? value : short).font(lettering(min(h*0.46,(w-10)/(wide ? 4.5 : (face?.left == nil ? 3.1 : 2.5))),.bold))
                        }
                    } else if wide {
                        HStack(spacing: w * 0.032) {
                            if face == nil { Tools().frame(width:h*0.62) }
                            else { Hatch(kind: kind).frame(width:h*0.24,height:h*0.55).border(kind.ink) }
                            VStack(alignment: .leading, spacing: 0) {
                                Text(fitted).font(serif(h*0.326)).minimumScaleFactor(0.65)
                                HStack(spacing: 4) {
                                    if face != nil && face?.left == nil { Text(caption) }
                                    Text(face == nil ? "Plan your day" : value).bold()
                                    if face?.left != nil { Text("left") }
                                }.font(lettering(h*0.24)).foregroundStyle(kind.ink)
                            }.frame(maxWidth:.infinity,alignment:.leading)
                        }
                    } else if face == nil {
                        Tools().padding(2)
                    } else {
                        VStack(spacing: 0) {
                            Text(fitted).font(serif(min(h*0.211,w*0.165))).lineLimit(2)
                                .multilineTextAlignment(.center).minimumScaleFactor(0.72)
                            let compact = value.replacingOccurrences(of:" ",with:"")
                            let tag = face?.left != nil ? "" : (face?.tomorrow == true ? "T " : "→")
                            Text(tag + compact).font(lettering(min(h*0.246,(w-13)/4.3),.bold)).foregroundStyle(kind.ink)
                        }
                    }
                }
                .lineLimit(1).minimumScaleFactor(0.78)
                .padding(.horizontal, wide ? w*0.055 : 3)
                .frame(maxWidth:.infinity,maxHeight:.infinity)
                GeometryReader { g in
                    let span = g.size.width
                    let count = max(8,Int(span / 16)*4)
                    ZStack(alignment: .topLeading) {
                        Canvas { ctx, s in
                            var path = Path()
                            path.line(0,0,s.width,0)
                            for i in 0...count {
                                let x = CGFloat(i)*s.width/CGFloat(count)
                                path.line(x,0,x,s.height*(i%4 == 0 ? 1 : (i%2 == 0 ? 0.65 : 0.38)))
                            }
                            ctx.stroke(path, with: .color(graphite), lineWidth: 1)
                        }
                        if let ratio {
                            Needle().fill(vermilion).frame(width:track,height:track*0.95)
                                .offset(x:(span-track)*ratio)
                                .animation(reduce ? nil : .easeInOut(duration:0.45), value:ratio)
                        }
                    }
                }.frame(height:track).padding(.horizontal, w*0.075)
            }
            .foregroundStyle(graphite)
            .background(c.isPressed ? kind.wash : (c.isHovered ? Color.white : paper))
            .clipShape(shape)
            .overlay(shape.strokeBorder(c.isPopupOpen ? vermilion : (c.isHovered ? kind.ink : graphite.opacity(0.45)), lineWidth: c.isPopupOpen || c.isHovered ? 2 : 0.8))
            .padding(2)
            .frame(width:w,height:h)
            .scaleEffect(c.isPressed ? 0.93 : 1)
            .animation(reduce ? nil : .easeOut(duration:0.16),value:c.isHovered)
            .animation(reduce ? nil : .easeOut(duration:0.12),value:c.isPressed)
            .tileValue("\(title), \(value), \(caption)")
            .onChange(of: now) { _,_ in model.refresh() }
        }
        .task { await model.load() }
    }
}
