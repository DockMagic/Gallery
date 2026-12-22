import DockMagicKit
import SwiftUI

let ink = Color(red:0.028,green:0.072,blue:0.15)
let water = Color(red:0.055,green:0.14,blue:0.25)
let sun = Color(red:1,green:0.81,blue:0.31)

struct BeamKeeper: DockWidget {
    let id = "beam-keeper"
    let name = "Beam Keeper"
    let symbol = "sailboat.fill"
    var handlesGlyphTier:Bool { true }
    var tileChrome:TileChrome { .fullBleed }
    var popupSizing:PopupSizing {
        let size = CGSize(width:432,height:576)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    var previewStates:[PreviewState] { [.empty,.loading,.failed] }
    var previewExamples:[String] { ["Solved","Practice"] }
    func tile(_ c:TileContext) -> some View { Beacon(c:c) }
    func popup(_ c:PopupContext) -> some View { Harbor(c:c) }
}

struct Boat:View {
    let lit:Bool
    var body:some View {
        Canvas { g,size in
            let u = size.width/100
            g.scaleBy(x:u,y:u)
            func shape(_ points:[CGPoint],_ color:Color) {
                var path = Path()
                path.addLines(points)
                path.closeSubpath()
                g.fill(path,with:.color(color))
            }
            let paint:Color = lit ? sun : .white.opacity(0.56)
            shape([.init(x:46,y:6),.init(x:46,y:62),.init(x:10,y:62)],paint)
            shape([.init(x:53,y:18),.init(x:89,y:62),.init(x:53,y:62)],lit ? .white : .white.opacity(0.35))
            shape([.init(x:3,y:69),.init(x:97,y:69),.init(x:80,y:88),.init(x:20,y:88)],paint)
            g.fill(Path(roundedRect:CGRect(x:28,y:95,width:44,height:4),cornerRadius:2),with:.color(paint.opacity(0.6)))
        }.aspectRatio(1,contentMode:.fit)
        .shadow(color:lit ? sun.opacity(0.55) : .clear,radius:5)
    }
}

struct Beacon:View {
    let c:TileContext
    @ObservedObject var model = Keeper.shared
    var body:some View {
        let lit = c.isPreview ? c.previewExample=="Solved" : model.ready && model.book.daily.won
        let u = min(c.size.width,c.size.height)
        ZStack {
            RoundedRectangle(cornerRadius:u*0.24).fill(c.isHovered ? water : ink)
                .overlay(RoundedRectangle(cornerRadius:u*0.24).strokeBorder(c.isPopupOpen ? sun : .white.opacity(c.isHovered ? 0.55 : 0.17),lineWidth:1.5))
            if lit {
                DMAnimation(c,fps:8) { t in
                    Boat(lit:true).frame(width:u*0.61).rotationEffect(.degrees(4*sin(t*1.8)))
                }.offset(x:-u*0.07,y:u*0.035)
                Image(systemName:"checkmark").font(.system(size:max(10,u*0.28),weight:.black))
                    .foregroundStyle(sun).offset(x:u*0.21,y:-u*0.21)
            } else {
                Boat(lit:false).frame(width:u*0.69)
            }
        }.padding(1.5).scaleEffect(c.isPressed ? 0.88 : 1)
        .tileValue(lit ? "Daily puzzle solved" : "Daily puzzle")
    }
}

struct Harbor:View {
    let c:PopupContext
    @ObservedObject var model = Keeper.shared
    var sample:Logbook {
        var b = Logbook(daily:Round(739700))
        if c.previewExample=="Solved" {
            b.daily.slash = Sea(seed:b.daily.seed).solution
            b.daily.moves = 9
            b.days = Set(739695...739700)
        }
        b.practice = c.previewExample=="Practice"
        return b
    }
    func action(_ label:String,_ icon:String,active:Bool=false,run:@escaping ()->Void) -> some View {
        Button(action:run) {
            Label(label,systemImage:icon).font(.system(size:13,weight:.semibold))
                .padding(.horizontal,13).frame(height:32)
                .foregroundStyle(active ? ink : Color.white)
                .background(active ? sun : .white.opacity(0.10),in:Capsule())
        }.buttonStyle(.plain)
    }
    var body:some View {
        let b = c.isPreview ? sample : model.book
        let round = b.current
        let sea = Sea(seed:round.seed)
        let ray = sea.trace(round.slash)
        let won = ray.hits.count==3
        let loading = c.isPreview ? c.previewState == .loading : !model.ready
        let error = c.isPreview ? c.previewState == .failed : model.failed
        VStack(spacing:0) {
            HStack {
                Text("Beam Keeper").font(.system(size:25,weight:.bold,design:.rounded))
                Spacer()
                action("Daily","calendar",active:!b.practice) { model.refresh(); model.book.practice = false }
                action("Practice","sailboat.fill",active:b.practice) { model.book.practice = true }
            }.frame(height:36).disabled(loading || (error && c.isPreview))
            HStack(spacing:18) {
                Label("\(ray.hits.count) of 3 lit",systemImage:"lightbulb.fill").foregroundStyle(sun)
                Spacer()
                Text("\(round.moves) \(round.moves==1 ? "move" : "moves")")
                Label("\(b.streak)-day streak",systemImage:"flame.fill")
            }.font(.system(size:14,weight:.medium).monospacedDigit()).frame(height:48)
            Board(c:c,sea:sea,round:round,ray:ray) { i in
                model.refresh()
                if model.book.current.seed==round.seed { model.book.rotate(i) }
            }.frame(width:396,height:396).disabled(loading || won || (error && c.isPreview))
            Spacer()
            HStack {
                if error {
                    Text(loading || c.isPreview ? "Couldn’t load your puzzle." : "Progress hasn’t saved.")
                    Spacer()
                    action("Retry","arrow.clockwise") {
                        if model.ready { model.book = b } else { Task { await model.load() } }
                    }
                } else if loading {
                    Label("Loading your puzzle",systemImage:"moon.stars.fill")
                } else {
                    VStack(alignment:.leading,spacing:4) {
                        Text(won ? "All boats lit!" : "Click a mirror or prism to turn it.")
                            .font(.system(size:14,weight:.semibold)).foregroundStyle(won ? sun : .white)
                        Text(won ? (b.practice ? "Practice leaves your streak unchanged." : "A new puzzle at midnight.") : "Mirrors reflect. Prisms also let light through.")
                            .font(.system(size:12)).foregroundStyle(.white.opacity(0.72))
                    }
                    Spacer()
                    if b.practice {
                        action("New","shuffle",active:won) { model.book.extra = Round(round.seed <= -999999999 ? -1 : round.seed-1) }
                    } else if !won {
                        action("Reset","arrow.counterclockwise") { model.book.daily = Round(round.seed) }.disabled(round.moves==0)
                    }
                }
            }.frame(height:42)
        }.padding(18).foregroundStyle(.white).background(ink)
        .onAppear { if !c.isPreview { model.refresh() } }
    }
}
