import DockMagicKit
import SwiftUI

struct OrbitSling: DockWidget {
    let id = "orbit-sling"
    let name = "Orbit Sling"
    let symbol = "moon.stars.fill"
    var tileWidth: TileWidth { .wide }
    var tileChrome: TileChrome { .fullBleed }
    var handlesGlyphTier: Bool { true }
    var popupSizing: PopupSizing {
        let size = CGSize(width:682,height:520)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    var previewStates: [PreviewState] { [.empty,.loading] }
    var previewExamples: [String] { ["Aiming","Level map","In flight","Gate reached","How to play"] }

    func tile(_ c: TileContext) -> some View { SlingTile(c:c) }
    func popup(_ c: PopupContext) -> some View { Console(c:c) }
}

@MainActor
final class Logbook: ObservableObject {
    static let shared = Logbook()
    @Published private(set) var saved = Campaign()
    @Published var ready = false
    @Published var issue = false
    private var busy = false
    private var pending: Task<Void,Never>?
    private let key = "orbit.campaign.v1"

    func load() async {
        guard !ready, !busy else { return }
        busy = true
        defer { busy = false }
        do {
            saved = try Campaign.read(try await DM.storageGet(key))
            ready = true
            issue = false
        } catch { issue = true }
    }
    func write(_ campaign: Campaign) {
        guard ready else { return }
        saved = campaign
        let previous = pending
        pending = Task {
            await previous?.value
            do {
                try await DM.storageSet(key,try campaign.encoded())
                issue = false
            } catch { issue = true }
        }
    }
}

func sampleGame(_ name: String?) -> Campaign {
    var game = Campaign()
    let target: Int
    switch name {
    case "Level map": target = 9
    case "In flight": target = 14
    case "Gate reached": target = 0
    case "How to play": target = 5
    default: return game
    }
    for i in 0..<target {
        game.records[i] = Record(attempts:1+i%3,dust:i%3 == 0 ? 3 : 7,stars:3-i%3,cleared:true)
    }
    game.index = target
    if name == "Gate reached" {
        let v = V.polar(-39 * .pi/180,255)
        game.current.finish(Flight(Stage.all[0],v),velocity:v)
    }
    return game
}

struct SlingTile: View {
    let c: TileContext
    @ObservedObject var log = Logbook.shared

    var body: some View {
        let h = Double(c.size.height)
        let w = Double(c.size.width)
        let loading = c.isPreview ? c.previewState == .loading : !log.ready
        let small = h < 30 || w < 48
        let narrow = w < 65
        let left = loading ? w : small ? w*0.46 : min(w-29, w*0.55)
        let level = 1 + (c.isPreview ? sampleGame(c.previewExample).index : log.saved.index)
        let r = min(left * (narrow && !loading ? 0.244 : 0.27),h*0.32)
        let center = V(left/2+(loading ? 0 : narrow ? 0.4 : 1),h/2)
        let panel = RoundedRectangle(cornerRadius:min(h,w)*0.22,style:.continuous)
        let accent = c.isPressed ? Ink.gold : c.isPopupOpen ? Ink.teal : c.isHovered ? Ink.deep : Ink.night
        let ink = c.isPressed ? Ink.night : Ink.paper
        ZStack(alignment:.leading) {
            panel.fill(accent)
            panel.strokeBorder(c.isPopupOpen ? Ink.gold : Ink.sea.opacity(0.48),lineWidth:c.isPopupOpen ? 2 : 1)
            Canvas { g,_ in
                g.planet(Planet(center.x,center.y,r),gold:!c.isPressed,tile:true)
                if !small && !narrow {
                    g.fillInk(spark(V(left*0.22,h*0.22),r*0.21),ink)
                    g.fillInk(spark(V(left*0.79,h*0.8),r*0.14),Ink.sea)
                }
            }
            DMAnimation(c,fps:10) { time in
                Canvas { g,_ in
                    g.translateBy(x:center.x,y:center.y)
                    g.rotate(by:.degrees(-29))
                    let ring = Path(ellipseIn:CGRect(x:-1.47*r,y:-0.43*r,width:2.94*r,height:0.86*r))
                    g.outline(ring,Ink.night,max(1.9,r*0.17))
                    g.outline(ring,ink,max(1,r*0.09))
                    let a = time*0.82+0.32
                    let dot = circle(V(1.47*r*cos(a),0.43*r*sin(a)),max(2,r*0.21))
                    g.outline(dot,Ink.night,1.5)
                    g.fillInk(dot,c.isPopupOpen ? Ink.gold : Ink.sea)
                }
            }
            if !loading {
                VStack(spacing:0) {
                    if !small {
                        Text("Level").font(.system(size:min(13,max(10,w*0.112)),weight:.bold,design:.rounded).width(narrow ? .condensed : .standard))
                    }
                    Text(String(level)).font(.system(size:max(11,min(h*(small ? 0.56 : (h < 35 ? 0.44 : 0.49)),(w-left-5)*0.73)),weight:.black,design:.rounded).width(small ? .condensed : .standard))
                        .monospacedDigit()
                }
                .foregroundStyle(ink)
                .frame(width:w-left-3,height:h)
                .offset(x:left-(narrow ? 0 : 1))
            }
        }
        .frame(width:w,height:h)
        .tileValue(loading ? "Opening flight log" : "Level \(level)")
        .task { if !c.isPreview { await log.load() } }
    }
}
