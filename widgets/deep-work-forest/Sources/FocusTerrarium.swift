import SwiftUI
import DockMagicKit

let pine = ink(0x174f41)
let textInk = ink(0x183e32)
let quiet = ink(0x506655)
let cream = ink(0xfaf8ed)

struct FocusTerrarium: DockWidget {
    let id = "focus-terrarium"
    let name = "Focus Terrarium"
    let symbol = "leaf.fill"
    var handlesGlyphTier: Bool { true }
    var tileWidth: TileWidth { .wide }
    var tileChrome: TileChrome { .fullBleed }
    var popupSizing: PopupSizing {
        let size = CGSize(width:432,height:456)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    var previewStates: [PreviewState] { [.empty] }
    var previewExamples: [String] { ["Paused", "Harvest", "Fireflies", "New sprout", "First jar"] }
    func tile(_ c: TileContext) -> some View {
        GardenClock(preview:c.isPreview, empty:c.previewState == .empty, example:c.previewExample) { g,now in
            Face(c:c,g:g,now:now)
        }
    }
    func popup(_ c: PopupContext) -> some View {
        GardenClock(preview:c.isPreview, empty:c.previewState == .empty, example:c.previewExample) { g,now in
            GardenPopup(c:c,g:g,now:now)
        }
    }
}

extension Garden {
    static let exampleDate = Calendar.current.date(from:DateComponents(year:2026,month:5,day:8,hour:16))!
    static func sample(_ example: String?, _ empty: Bool) -> Garden {
        var g = Garden()
        if empty { return g }
        let now = exampleDate
        for i in 0..<8 {
            let seconds = i == 2 ? 312 : i%3 == 0 ? 3000 : 1500
            g.shelf.append(Specimen(plant: Species.allCases[(i+2)%3],
                                    ended:now.addingTimeInterval(-Double(i+1)*39100),
                                    seconds:Double(seconds),mature:i != 2))
        }
        switch example {
        case "Paused":
            g.phase = .paused
            g.minutes = 50
            g.banked = 1768
            g.plant = .mint
        case "First jar":
            g.shelf = [Specimen(plant:.lavender,ended:now,seconds:42,mature:false)]
            g.alerts = false
            g.plant = .lavender
            g.minutes = 50
        case "Harvest":
            g.phase = .grown
            g.minutes = 50
            g.plant = .lavender
        case "Fireflies":
            g.phase = .resting
            g.minutes = 50
            g.end = now.addingTimeInterval(241)
            g.plant = .lavender
        case "New sprout":
            g.phase = .growing
            g.end = now.addingTimeInterval(1490)
        default:
            g.phase = .growing
            g.minutes = 50
            g.end = now.addingTimeInterval(404)
        }
        return g
    }

    func stage(_ now: Date) -> Int {
        phase.focusing ? min(10,Int(progress(now)*11)) : 10
    }
}

struct GardenClock<Content: View>: View {
    let preview: Bool
    let empty: Bool
    let example: String?
    @ViewBuilder let content: (Garden, Date) -> Content
    @ObservedObject private var model = Conservatory.shared

    var body: some View {
        Group {
            if preview {
                content(Garden.sample(example,empty), Garden.exampleDate)
            } else if model.garden.phase.timed {
                TimelineView(.periodic(from:.now,by:1)) { tick in
                    content(model.garden,tick.date)
                        .onChange(of:tick.date) { _,_ in model.tick() }
                }
            } else {
                content(model.garden,Date())
            }
        }.task { if !preview { await model.load() } }
    }
}

struct Face: View {
    let c: TileContext
    let g: Garden
    let now: Date

    var body: some View {
        let w = c.size.width, h = c.size.height
        let night = g.phase == .resting
        let fg = night ? cream : textInk
        let face = RoundedRectangle(cornerRadius:min(w,h)*0.24,style:.continuous)
        let tiny = c.tier == .glyph
        let jar = min(h*0.9,w*(w < 55 ? 0.42 : 0.5))
        let font = min(h*0.414, (w-jar-5)*0.49)
        let mins = Int(ceil(g.remaining(now)/60))
        let label = g.phase == .grown ? (w < 65 ? "✓" : "Done") : "\(mins)m"
        ZStack {
            face.fill(LinearGradient(colors:night ? [ink(0x1b494c),ink(0x102e40)] :
                                       [ink(0xfffbe7),ink(0xe0f1d7)],startPoint:.topTrailing,endPoint:.bottomLeading))
            HStack(spacing:0) {
                Jar(species:g.plant,stage:g.stage(now)).equatable().frame(width:jar,height:h*0.92)
                    .overlay {
                        if night { DMAnimation(c,fps:6) { time in Lights(time:time,night:true) } }
                    }
                VStack(spacing:h*0.045) {
                    if c.tier == .full && w/h > 1.45 {
                        Text(status.uppercased()).tracking(0.8)
                            .font(.system(size:h*0.15,weight:.semibold)).minimumScaleFactor(0.78).foregroundStyle(night ? cream : quiet)
                    }
                    Text(label).font(.system(size:max(11,font),weight:.bold,design:.rounded))
                        .minimumScaleFactor(0.62).lineLimit(1).foregroundStyle(fg)
                    if !tiny && g.phase != .ready {
                        HStack(spacing:2) {
                            if g.phase == .paused {
                                Image(systemName:"pause.fill").font(.system(size:h*0.19)).foregroundStyle(fg)
                            }
                            ProgressStem(fraction:g.progress(now),night:night)
                                .frame(height:max(2,h*0.064))
                        }.frame(width:w*0.35)
                    }
                }.frame(width:max(1,w-jar-6))
                    .padding(.trailing,2)
            }
            face.fill(pine.opacity(c.isPressed ? 0.23 : c.isHovered ? 0.09 : 0))
            face.strokeBorder((night ? cream : pine).opacity(c.isPopupOpen ? 1 : c.isHovered ? 0.64 : 0.18),
                              lineWidth:c.isPopupOpen ? 2 : 1)
        }
        .frame(width:w,height:h)
        .scaleEffect(c.isPressed ? 0.91 : 0.96)
        .tileValue("\(status), \(mins) minutes, \(g.plant.rawValue)")
    }
    var status: String {
        switch g.phase {
        case .ready: return "Focus"
        case .growing: return "Focus"
        case .paused: return "Paused"
        case .grown: return "Grown"
        case .resting: return "Break"
        }
    }
}

struct ProgressStem: View {
    var fraction: Double
    var night: Bool
    var body: some View {
        GeometryReader { geo in
            let color = night ? ink(0xffe488) : pine
            Capsule().fill(color.opacity(0.17))
                .overlay(alignment:.leading) {
                    Capsule().fill(color).frame(width:max(geo.size.height,geo.size.width*fraction))
                }
        }
    }
}
