import DockMagicKit
import SwiftUI

struct MetarStrip: DockWidget {
    let id = "metar-strip"
    let name = "Metar Strip"
    let symbol = "airplane"
    var tileWidth: TileWidth { .extraWide }
    var tileChrome: TileChrome { .fullBleed }
    var handlesGlyphTier: Bool { true }
    var refreshInterval: TimeInterval? { 900 }
    var popupSizing: PopupSizing {
        let size = CGSize(width: 500, height: 524)
        return PopupSizing(preferred:size, min:size, max:size)
    }
    var previewStates: [PreviewState] { [.empty,.loading,.failed] }
    var previewExamples: [String] { ["Quiz","Offline","Clear","No network"] }
    func tile(_ c: TileContext) -> some View { MetarStripTile(c:c) }
    func popup(_ c: PopupContext) -> some View { StudyDesk(c:c) }
}

let ink = Color(red:0.085,green:0.135,blue:0.18)
let amber = Color(red:1,green:0.72,blue:0.24)
let stock = Color(red:0.99,green:0.955,blue:0.85)
let bluePaper = Color(red:0.81,green:0.90,blue:0.92)

extension Category {
    var paint: Color {
        switch self {
        case .vfr: Color(red:0.0,green:0.49,blue:0.245)
        case .mvfr: Color(red:0.025,green:0.34,blue:0.78)
        case .ifr: Color(red:0.81,green:0.105,blue:0.13)
        case .lifr: Color(red:0.77,green:0.02,blue:0.55)
        }
    }
}

func type(_ n: CGFloat, _ weight: Font.Weight = .bold) -> Font {
    .system(size:n, weight:weight, design:.monospaced)
}

struct Screw: View {
    var body: some View {
        ZStack {
            Circle().fill(LinearGradient(colors:[.white.opacity(0.66),.black.opacity(0.58)], startPoint:.top, endPoint:.bottom))
                .overlay(Circle().stroke(.black.opacity(0.68),lineWidth:1))
            Capsule().fill(.black.opacity(0.85)).frame(height:1.5).padding(.horizontal,1.4).rotationEffect(.degrees(-35))
        }.shadow(color:.white.opacity(0.35),radius:0,y:0.7)
    }
}

struct Stripes: View {
    var body: some View {
        Canvas { ctx, size in
            let step = max(4,min(10,size.height*0.74))
            for x in stride(from: -size.height, through:size.width, by:step) {
                var p = Path()
                p.move(to:.init(x:x,y:size.height))
                p.addLine(to:.init(x:x+size.height*0.55,y:0))
                ctx.stroke(p,with:.color(ink),lineWidth:step*0.5)
            }
        }.background(amber).clipped()
    }
}

// Sleep until the next visible change. SwiftUI cancels the sleep on dismissal
// or when a replacement report gives the view a different deadline.
struct ObservationTime<Content: View>: View {
    let report: Report?
    let previewDate: Date?
    let showsAge: Bool
    @ViewBuilder var content: (Date) -> Content
    @State private var now = Date()

    var body: some View {
        let deadline = previewDate == nil ? report?.nextChange(after: now, showsAge: showsAge) : nil
        content(previewDate ?? now)
            .task(id: deadline) {
                guard let deadline else { return }
                let delay = deadline.timeIntervalSinceNow
                if delay > 0 {
                    do { try await Task.sleep(for: .seconds(delay)) }
                    catch { return }
                }
                guard !Task.isCancelled else { return }
                now = Date()
            }
    }
}

enum StripSurface {
    case tile(TileContext)
    case popup(PopupContext)

    var visible: Bool {
        switch self {
        case .tile(let c): c.dockVisible && !c.isPreview
        case .popup(let c): !c.isPreview
        }
    }
}

enum StripFeed {
    static let duration: TimeInterval = 0.50

    // The rollers make a long pull and two shorter advances. Each pause
    // lasts longer than one frame at 30 fps, even on the smallest tile.
    static func offset(width: CGFloat, elapsed: TimeInterval) -> CGFloat {
        guard elapsed < duration else { return 0 }
        func advance(from start: Double, to end: Double) -> Double {
            let t = min(1, max(0, (elapsed - start) / (end - start)))
            return t * t * (3 - 2 * t)
        }
        let travel = 0.74 * advance(from: 0, to: 0.22)
                   + 0.19 * advance(from: 0.28, to: 0.38)
                   + 0.07 * advance(from: 0.43, to: duration)
        return -width * (1 - travel)
    }
}

// Measure the laid-out paper without changing how the rails fit around it.
private struct FeedTranslation: GeometryEffect {
    let sideInset: CGFloat
    let elapsed: TimeInterval

    func effectValue(size: CGSize) -> ProjectionTransform {
        let holderWidth = size.width + 2 * sideInset
        let x = StripFeed.offset(width: holderWidth, elapsed: elapsed)
        return ProjectionTransform(CGAffineTransform(translationX: x, y: 0))
    }
}

// Mount the frame driver only for a replacement sheet. Leave the holder
// and its clipping rectangle stationary throughout the feed.
private struct SlideIn: ViewModifier {
    let identity: String
    let surface: StripSurface
    let sideInset: CGFloat
    @Environment(\.accessibilityReduceMotion) private var reduced
    @State private var start = ContinuousClock.now
    @State private var elapsed = StripFeed.duration
    @State private var currentSheet: String?

    func body(content: Content) -> some View {
        let enabled = surface.visible && !reduced
        // Hide the new sheet outside the slot even on the first render,
        // before onChange has reset the clock.
        let replacing = currentSheet != nil && currentSheet != identity
        let time = replacing ? 0 : elapsed
        content
            .modifier(FeedTranslation(sideInset:sideInset, elapsed:enabled ? time : StripFeed.duration))
            .background {
                if enabled && time < StripFeed.duration {
                    switch surface {
                    case .tile(let c): DMAnimation(c, fps: 30) { tick in frame(tick) }
                    case .popup(let c): DMAnimation(c, fps: 30) { tick in frame(tick) }
                    }
                }
            }
            .onChange(of: identity, initial: true) { previous, next in
                currentSheet = next
                start = .now
                elapsed = enabled && previous != next ? 0 : StripFeed.duration
            }
            .onChange(of: enabled) { if !enabled { elapsed = StripFeed.duration } }
            .onDisappear { elapsed = StripFeed.duration }
    }

    private func frame(_ tick: Double) -> some View {
        Color.clear.onChange(of: tick) {
            elapsed = start.duration(to: .now) / Duration.seconds(1)
        }
    }
}

// Recessed paper race with machined lips above and below the moving sheet.
struct Holder<Content: View>: View {
    let identity: String
    let surface: StripSurface
    var lip: CGFloat = 8
    var paper = stock
    @ViewBuilder var content: () -> Content
    var body: some View {
        let sideInset = max(1,lip*0.55)
        ZStack {
            Color.black
            ZStack {
                sheet
            }
            .modifier(SlideIn(identity:identity, surface:surface, sideInset:sideInset))
            .clipped()
            .padding(.vertical,lip).padding(.horizontal,sideInset)
            VStack(spacing:0) {
                rail
                Spacer(minLength:0)
                rail
            }
        }
        .clipShape(RoundedRectangle(cornerRadius:max(2,lip*0.67)))
        .overlay(RoundedRectangle(cornerRadius:max(2,lip*0.67)).strokeBorder(.black.opacity(0.74),lineWidth:0.8))
        .shadow(color:.black.opacity(0.5),radius:1,y:1)
    }
    private var sheet: some View {
        content()
            .foregroundStyle(ink)
            .frame(maxWidth:.infinity,maxHeight:.infinity)
            .background {
                LinearGradient(colors:[paper.opacity(0.89),paper,paper,paper.opacity(0.95),paper.opacity(0.84)],startPoint:.top,endPoint:.bottom)
                Canvas { ctx,size in
                    for i in 0..<Int(size.width * size.height / 38) {
                        let x = CGFloat((i*8191 + i*i*3) % 15401) / 15401 * size.width
                        let y = CGFloat((i*211 + i*i*7) % 7907) / 7907 * size.height
                        ctx.fill(Path(CGRect(x:x,y:y,width:1.2,height:0.55)),with:.color(ink.opacity(0.10)))
                    }
                }
            }
            .background(Color.black)
            .id(identity)
    }

    var rail: some View {
        ZStack {
            LinearGradient(colors:[Color(white:0.69),Color(red:0.31,green:0.37,blue:0.42),ink,Color(white:0.08)],startPoint:.top,endPoint:.bottom)
            if lip >= 5 {
                HStack {
                    Screw().frame(width:lip*0.65,height:lip*0.65)
                    Spacer()
                    Screw().frame(width:lip*0.65,height:lip*0.65)
                }.padding(.horizontal,lip)
            }
        }.frame(height:lip)
    }
}

struct MetarStripTile: View {
    let c: TileContext
    @ObservedObject private var model = StripModel.shared
    var body: some View {
        let scene = c.isPreview ? Display.preview(c.previewState,c.previewExample) : model.display
        let home = scene.rack.home
        let report = scene.rack.reports[home]
        let status = scene.status(home)
        ObservationTime(report: status == .ready && c.dockVisible ? report : nil,
                        previewDate: scene.previewDate, showsAge: false) { now in
            face(home, report, status, scene.old(home, at: now))
        }
        .task { if !c.isPreview { await model.start() } }
    }

    func face(_ home: String, _ report: Report?, _ status: Condition, _ old: Bool) -> some View {
        let w = c.size.width, h = c.size.height
        let lip = max(1.5,min(9,h*0.105))
        let height = h-2*lip
        let wide = w > h*1.65
        let full = c.tier == .full
        let tiny = h < 34
        let category = report?.category
        let condensed = tiny && !wide
        let fallback = report == nil ? status.rawValue : "Unknown"
        let short = ["Unknown":"N/A","Loading":"Wait","Storage":"Retry","No data":"None"][fallback] ?? fallback
        let label = category?.rawValue ?? (condensed ? short : fallback)
        let code = home.isEmpty ? "METAR" : home
        let title = old ? "OLD" : home.isEmpty ? "STUDY" : "METAR"
        let symbol = old ? "clock.fill" : "airplane"
        return Holder(identity:home+label+(report?.raw ?? ""), surface:.tile(c), lip:lip) {
            if wide {
                HStack(spacing:0) {
                    Stripes().frame(width:height*0.14)
                    VStack(spacing:0) {
                        if full || height > 35 {
                            HStack(spacing:4) {
                                Image(systemName:symbol)
                                Text(title)
                            }.font(type(max(10,height*0.205))).frame(height:height*0.33)
                            Rectangle().frame(height:0.85).opacity(0.62)
                        }
                        HStack(spacing:2) {
                            if !full && height <= 35 && (old || w > 102) { Image(systemName:symbol).font(.system(size:10)) }
                            Text(code).font(type(max(10,height*0.46),.heavy))
                        }.frame(maxHeight:.infinity).padding(.horizontal,2)
                    }.frame(width:w*0.43)
                    Rectangle().fill(ink).frame(width:1)
                    value(label,category,height,stack:false)
                }
            } else {
                VStack(spacing:0) {
                    if full {
                        HStack(spacing:3) {
                            Image(systemName:symbol)
                            Text(title)
                        }.font(type(max(10,height*0.19)))
                        .frame(maxWidth:.infinity).frame(height:height*0.255).background(old ? amber : .clear)
                        Rectangle().frame(height:0.7)
                    }
                    HStack(spacing:1) {
                        if !full && !tiny && !old { Image(systemName:symbol).font(.system(size:10)) }
                        Text(code).font(type(max(10,height*(full ? 0.29 : 0.39)),.heavy)).fixedSize(horizontal:false,vertical:tiny)
                    }.padding(.leading,old && !full ? 9 : (tiny ? 3 : 5))
                    .frame(maxWidth:.infinity,maxHeight:.infinity).padding(.horizontal,1)
                    .overlay(alignment:.leading) {
                        if old && !full { Image(systemName:"clock.fill").font(.system(size:9)).background(amber) }
                        else { Stripes().frame(width:tiny ? 3 : 5) }
                    }
                    value(label,category,height,stack:true).frame(height:height*(full ? 0.41 : 0.53))
                }
            }
        }
        .lineLimit(1).minimumScaleFactor(0.54)
        .frame(width:w,height:h)
        .brightness(c.isPressed ? -0.15 : c.isHovered ? 0.07 : 0)
        .overlay(RoundedRectangle(cornerRadius:lip*0.7).strokeBorder(c.isPopupOpen ? amber : c.isHovered ? .white.opacity(0.85) : .clear,lineWidth:1.5))
        .scaleEffect(c.isPressed ? 0.96 : 1)
        .tileValue("\(code) \(label)\(old ? ", saved observation" : ""). For study only. Not for flight planning.")
    }
    func value(_ s: String,_ category: Category?,_ height: CGFloat,stack: Bool) -> some View {
        let n = max(11,height*(stack ? (c.tier == .full ? 0.36 : 0.49) : 0.60))
        return Text(s)
            .font(.system(size:category == nil ? min(18,min(n,max(11,height*0.34))) : n,weight:.black).width(.condensed))
            .fixedSize(horizontal:false,vertical:stack && height < 22 && category != nil)
            .foregroundStyle(category == nil ? ink : .white)
            .padding(.horizontal,1.5)
            .frame(maxWidth:.infinity,maxHeight:.infinity)
            .background(category?.paint ?? bluePaper)
            .overlay(Rectangle().strokeBorder(ink.opacity(0.25),lineWidth:0.8))
    }
}
