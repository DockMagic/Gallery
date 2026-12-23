import DockMagicKit
import SwiftUI

struct FerryBallast: DockWidget {
    let id = "ferry-ballast"
    let name = "Ferry Ballast"
    let symbol = "ferry.fill"
    var tileWidth: TileWidth { .extraWide }
    var tileChrome: TileChrome { .fullBleed }
    var handlesGlyphTier: Bool { true }
    var popupSizing: PopupSizing {
        let fixed = CGSize(width: 600, height: 566)
        return PopupSizing(preferred: fixed, min: fixed, max: fixed)
    }
    var previewStates: [PreviewState] { [.empty, .loading, .failed] }
    var previewExamples: [String] { ["At limit","Listed","Full deck"] }
    func tile(_ c: TileContext) -> some View { FerryBallastTile(c: c) }
    func popup(_ c: PopupContext) -> some View { FerryBallastPopup(c: c) }
}

// Both views sample the same instant in the maneuver. No clock is mounted at rest.
struct Frame {
    let scene: SceneData
    let time: Double
    init(_ scene: SceneData, elapsed: Double? = nil) {
        self.scene = scene
        time = elapsed ?? scene.move?.elapsed ?? (Movement.contact + Movement.swingDuration)
    }
    var game: Trip? { scene.game }
    var move: Movement? { scene.move }
    // Four half-cosines meet at zero velocity. Use an angular impulse so even
    // a centre load excites the hull when the equilibrium angle is unchanged.
    private var phase: Double {
        guard let move, move.lane != nil, time < move.duration else { return 4 }
        return max(0,time - Movement.contact) * 4 / Movement.swingDuration
    }
    private func swing(from old: Double, to target: Double, impulse: Double) -> Double {
        let t = phase
        guard t < 4 else { return target }
        let fraction = (1 - cos(.pi * (t - floor(t)))) / 2
        let first = target + impulse
        let second = target - impulse * 0.5
        let third = target + impulse * 0.2
        if t < 1 { return mix(old,first,fraction) }
        if t < 2 { return mix(first,second,fraction) }
        if t < 3 { return mix(second,third,fraction) }
        return mix(third,target,fraction)
    }
    private var kick: Double {
        guard let lane = move?.lane else { return 0 }
        if lane == 3 { return (game?.tilt ?? 0) > 0 ? -2.5 : 2.5 }
        return lane < 3 ? -3 : 3
    }
    var degrees: Double {
        swing(from:move?.old.degrees ?? 0, to:game?.degrees ?? 0, impulse:kick)
    }
    var needle: Double {
        let limit = Double(Trip.limit)
        let target = min(limit,max(-limit,Double(game?.tilt ?? 0)))
        // Keep a little travel beyond the last tick without hitting the labels.
        let gain = min(limit / 10, (limit + 0.75 - abs(target)) / 3)
        return swing(from:Double(move?.old.tilt ?? 0), to:target, impulse:kick * gain)
    }
    var dip: Double {
        guard move?.lane == 3 else { return 0 }
        return ease(phase * 2) - ease(phase - 0.5)
    }
    var listingProgress: Double {
        game?.listed == true ? (1 - cos(.pi * min(1,phase))) / 2 : 0
    }
    var scale: Double { 1 - 0.22 * listingProgress }
    var hullY: Double {
        let lift = game?.listed == true ? 0 : 6 * ease((abs(degrees) - 10) / 3)
        return 227 + 8 * dip - lift
    }
    var driving: Bool { move?.lane != nil && time < 0.5 }
    var target: CGPoint? {
        guard let move, let lane = move.lane else { return nil }
        return Press.spot(lane,move.old.count(lane))
    }
    var approach: Double { ease(time/0.33) }
    var queueShift: Double { move == nil ? 1 : ease((time-0.15)/0.3) }
    var refusedX: Double { 70-120*ease(time/0.3) }
    func vehiclePoint(_ pt: CGPoint) -> CGPoint {
        let theta = degrees * .pi/180
        let dx = Double(pt.x), dy = Double(pt.y)
        let tx: Double = 300 + scale*(dx*cos(theta)-dy*sin(theta))
        let ty: Double = hullY + scale*(dy*cos(theta)+dx*sin(theta))
        let park = ease((time-0.29)/0.21)
        return CGPoint(x:mix(70,tx,approach),y:mix(mix(529,349,approach),ty,park))
    }
    func drawPopup(_ p: Press,_ hover: Int?) {
        p.coast()
        let ship = p.at(300,hullY,scale,degrees)
        ship.ferry(game,hover:hover,skipLast:driving)
        if let game, scene.status == .ready {
            gauge(p,game,hover)
            if !game.ended || move != nil { road(p,game) }
        }
        if driving, let pt = target, let v = move?.old.queue.first {
            let point = vehiclePoint(pt)
            let size = mix(1.14,(0.87+(Double(pt.y)+8)*0.00175)*scale,ease(time/0.5))
            p.at(point.x,point.y,size,degrees*approach).vehicle(v)
        }
    }
    func gauge(_ p: Press,_ trip: Trip,_ hover: Int?) {
        let moment = trip.tilt
        let risk = abs(moment) >= 10
        p.box(paper,0,388,600,68)
        p.label("TILT  \(signed(moment))",63,406,19,risk ? rust : navy)
        p.label("LIMIT  ±12",532,406,17)
        p.box(petrol,129,402,342,8,4)
        for k in -12...12 {
            let x = 300+Double(k)*14
            p.box(abs(k) >= 10 ? red : k == 0 ? navy : paper,x-1, k % 3 == 0 ? 398 : 404,2,k % 3 == 0 ? 16 : 4)
        }
        if let hover, let outcome = trip.prediction(hover) {
            let x = 300+Double(max(-12,min(12,outcome)))*14
            p.poly(abs(outcome)>12 ? rust : navy,x-5,389,x+5,389,x,397)
        }
        let x = 300 + needle * 14
        p.dot(navy,x,406,9)
        p.dot(risk ? red : sun,x,406,6)
        var help = "Choose a lane   •   Tilt changes by tonnes × lane number"
        if trip.listed { help = "Limit exceeded   •   The last vehicle doesn’t count" }
        else if trip.ended { help = "All 21 places filled   •   Ready to sail" }
        else if let hover, let lead = trip.queue.first {
            if let outcome = trip.prediction(hover) {
                let note = abs(outcome) > 12 ? "Trip would end" : "Safe to load"
                help = "\(signed(moment))  +  (\(lead.rawValue) × \(signed(hover-3)))  =  \(signed(outcome))     •     \(note)"
            } else { help = "Lane full   •   Choose another lane" }
        } else if risk { help = "Near the limit   •   Load toward the \(moment > 0 ? "left" : "right") or the centre" }
        p.label(help,300,437,16,trip.listed ? rust : navy,.bold)
    }
    func road(_ p: Press,_ game: Trip) {
        p.box(navy,0,456,600,110)
        p.box(sun,0,456,140,5)
        p.label("BOARDING",70,476,15,sun)
        p.label("NEXT",217,476,15,paper)
        p.label("THEN",364,476,15,paper)
        for x in [143.0,290,437] {
            for k in 0..<5 { p.box(petrol,x,471+Double(k)*17,2,10) }
        }
        if let move, move.lane == nil, let v = move.old.queue.first {
            p.at(refusedX,529,1.14).vehicle(v)
        }
        let shift = queueShift
        for (i,v) in game.queue.enumerated() {
            let x = 70+147*Double(i)+147*(1-shift)
            // The new arrival comes out from behind the right-hand gate.
            var g = p.g
            g.clip(to:Path(CGRect(x:0,y:486,width:437,height:80)))
            let q = Press(g:g)
            q.at(x,529,i == 0 ? 1+0.14*shift : 1).vehicle(v)
            q.label("\(v.name)   \(tonnes(v.rawValue))",x,546,17,i == 0 ? sun : whiteInk,.bold)
        }
    }
}

struct Enamel: ButtonStyle {
    var light = false
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(posterFont(17))
            .foregroundStyle(navy)
            .padding(.horizontal,15).frame(height:37)
            .background {
                RoundedRectangle(cornerRadius:6).fill(light ? paper : sun)
                    .shadow(color: configuration.isPressed ? .clear : (light ? tan : rust),radius:0,y:3)
            }
            .offset(y:configuration.isPressed ? 3 : 0)
    }
}

struct DeckLane: Shape {
    let index: Int
    // Coordinates in the unrolled 600-point poster. Each lane tapers
    // from its number plate to the far row, like the painted deck.
    static let levels: [(Double,Double)] = [(182,48),(303,60),(307,53),(336,53)]
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let left = Double(index) - 3.5
        for (j,level) in Self.levels.enumerated() {
            let point = CGPoint(x:300+level.1*left,y:level.0)
            if j == 0 { path.move(to:point) } else { path.addLine(to:point) }
        }
        for (y,width) in Self.levels.reversed() {
            path.addLine(to:CGPoint(x:300+width*(left+1),y:y))
        }
        path.closeSubpath()
        return path
    }
    static func hit(_ point: CGPoint) -> Int? {
        (0..<7).first { DeckLane(index:$0).path(in:.zero).contains(point) }
    }
}

struct FerryBallastPopup: View {
    let c: PopupContext
    @Environment(\.accessibilityReduceMotion) var reduced
    @ObservedObject private var model = Harbor.shared
    @State private var hover: Int?
    @State private var confirming = false
    var body: some View {
        let scene = SceneData(model,c.isPreview,c.previewState,c.previewExample,reduced)
        ZStack {
            if scene.move != nil {
                DMAnimation(c,fps:30) { _ in painting(Frame(scene)) }
            } else { painting(Frame(scene)) }
            heading(scene)
            if let game = scene.game, scene.status == .ready, scene.move == nil, !game.ended, !confirming {
                lanes(game)
            }
            if scene.move == nil || scene.game?.ended != true {
                footer(scene)
            }
        }
        .frame(width:600,height:566)
    }
    func painting(_ frame: Frame) -> some View {
        Canvas { context,_ in frame.drawPopup(Press(g:context),c.isPreview && c.previewExample == "At limit" ? 6 : hover) }
            .allowsHitTesting(false)
    }
    func heading(_ scene: SceneData) -> some View {
        HStack(spacing:24) {
            Text("FERRY BALLAST").font(posterFont(45)).tracking(-1.4)
            Spacer(minLength:0)
            if scene.status == .ready, let game = scene.game {
                stat("ABOARD",tonnes(game.score))
                stat("BEST",scene.record == 0 ? "—" : tonnes(scene.record))
            }
        }
        .foregroundStyle(navy)
        .padding(.horizontal,22)
        .frame(width:600,height:73).background(paper)
        .overlay(alignment:.bottom) { Rectangle().fill(red).frame(height:4) }
        .position(x:300,y:36.5)
    }
    func stat(_ title: String,_ value: String) -> some View {
        VStack(spacing:0) {
            Text(title).font(posterFont(13)).tracking(1.5).foregroundStyle(rust)
            Text(value).font(posterFont(26)).monospacedDigit()
        }
    }
    func act(_ order: Logbook.Order) {
        hover = nil
        confirming = false
        model.act(order,reduced:reduced)
    }
    func lanes(_ game: Trip) -> some View {
        ZStack {
            ForEach(0..<7,id:\.self) { i in
                let label = signed(i-3)
                let result = game.prediction(i)
                let hint = result.map { "Tilt would be \(signed($0)). \(abs($0)>12 ? "Trip would end" : "Safe")" } ?? "Lane full"
                Button { act(.load(i)) } label: {
                    Color.clear.frame(width:600,height:566).contentShape(DeckLane(index:i))
                }
                .buttonStyle(.plain)
                .disabled(result == nil || model.saving)
                .keyboardShortcut(KeyEquivalent(Character(String(i+1))), modifiers: [])
                .accessibilityLabel("Lane \(label), \(game.count(i)) of 3 filled. \(hint)")
            }
        }
        .frame(width:600,height:566)
        .onContinuousHover { phase in
            switch phase {
            case .active(let point):
                let lane = DeckLane.hit(point)
                if lane != hover { hover = lane }
            case .ended: hover = nil
            }
        }
        .rotationEffect(.degrees(game.degrees),anchor:UnitPoint(x:0.5,y:227.0/566))
    }
    @ViewBuilder func footer(_ scene: SceneData) -> some View {
        if scene.status != .ready {
            let loading = scene.status == .loading
            let write = scene.status == .writeError
            panel(loading ? "Opening the logbook" : write ? "Trip hasn’t saved" : "Can’t read the logbook",
                  loading ? "Checking for a trip in progress" : write ? "Your move is still here. Retry to save it." : "The saved trip has been left untouched.") {
                if !loading {
                    Button("Try again") { model.retry() }.buttonStyle(Enamel()).disabled(model.saving)
                }
            }
        } else if let game = scene.game {
            if confirming {
                panel("Clear the logbook?", "This removes the trip and your best score.") {
                    HStack {
                        Button("Keep") { confirming = false }.buttonStyle(Enamel(light:true))
                        Button("Clear") { act(.clear) }.buttonStyle(Enamel())
                    }
                }
            } else if game.ended {
                HStack {
                    VStack(alignment:.leading,spacing:4) {
                        Text(game.listed ? "FERRY LISTED" : "DECK FULL").font(posterFont(26)).foregroundStyle(sun)
                        Text("Carried \(tonnes(game.score))   •   Best \(tonnes(scene.record))").font(posterFont(17,weight:.bold))
                    }
                    Spacer()
                    Button("Clear logbook") { confirming = true }.buttonStyle(Enamel(light:true))
                    Button("New trip") { act(.start) }.buttonStyle(Enamel()).keyboardShortcut(.defaultAction)
                }
                .padding(.horizontal,24).foregroundStyle(paper).frame(width:600,height:110).background(navy).position(x:300,y:511)
            } else {
                VStack(spacing:8) {
                    if game.passes > 0 {
                        Button("Refuse") { act(.refuse) }.buttonStyle(Enamel())
                            .keyboardShortcut("r",modifiers:[])
                            .disabled(scene.move != nil || model.saving)
                        Text("\(game.passes) left").font(posterFont(16,weight:.bold))
                    } else {
                        Text("No refusals\nleft").font(posterFont(17)).multilineTextAlignment(.center)
                    }
                }.foregroundStyle(paper).position(x:518,y:511)
            }
        } else {
            panel("You’re the loading officer", "Fill seven lanes, three vehicles deep. Each load adds\nits tonnes × lane number to tilt. Stay within ±12.\nYou can refuse two vehicles per trip.") {
                Button("Start trip") { act(.start) }.buttonStyle(Enamel()).keyboardShortcut(.defaultAction)
            }
        }
    }
    func panel<V:View>(_ title:String,_ detail:String,@ViewBuilder controls:()->V) -> some View {
        HStack(spacing:8) {
            VStack(alignment:.leading,spacing:8) {
                Text(title).font(posterFont(26)).foregroundStyle(sun)
                Text(detail).font(.system(size:15,weight:.medium)).lineSpacing(3).fixedSize(horizontal:false,vertical:true)
            }
            Spacer(minLength:0)
            controls()
        }
        .foregroundStyle(paper).padding(.horizontal,24)
        .frame(width:600,height:178).background(navy).position(x:300,y:477)
    }
}
