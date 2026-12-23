import DockMagicKit
import SwiftUI

struct PocketPegfall: DockWidget {
    let id = "pocket-pegfall"
    let name = "Pocket Pegfall"
    let symbol = "circle.circle.fill"
    var tileChrome: TileChrome { .fullBleed }
    var tileWidth: TileWidth { .extraWide }
    var handlesGlyphTier: Bool { true }
    var popupSizing: PopupSizing {
        let s = CGSize(width:420,height:614)
        return PopupSizing(preferred:s,min:s,max:s)
    }
    var previewStates: [PreviewState] { [.empty,.loading,.failed] }
    var previewExamples: [String] { ["Top cup"] }
    func tile(_ c: TileContext) -> some View { Face(c:c) }
    func popup(_ c: PopupContext) -> some View { Booth(c:c) }
}
let ink = Color(red:0.06,green:0.16,blue:0.21)
let cream = Color(red:1,green:0.95,blue:0.79)
let ruby = Color(red:0.83,green:0.16,blue:0.19)
let honey = Color(red:1,green:0.72,blue:0.16)
let lagoon = Color(red:0.04,green:0.42,blue:0.45)
func heavy(_ s:Double) -> Font { .system(size:s,weight:.heavy,design:.rounded) }

struct Bulbs: View {
    let rail: Double
    let tile: Bool
    let lights: Celebration?
    var body: some View {
        Canvas { ctx, size in
            let inset = rail/2
            let w = size.width-rail, h = size.height-rail
            let across = max(3,Int((w/(rail*1.65)).rounded()))
            let down = max(2,Int((h/(rail*1.65)).rounded()))
            let count = 2*(across+down)
            let elapsed = lights.map { Date().timeIntervalSince($0.start) } ?? 0
            for i in 0..<count {
                let j = i % (across+down)
                let x = w * Double(min(j,across))/Double(across)
                let y = h * Double(max(0,j-across))/Double(down)
                let reverse = i >= across+down
                let cx = inset + (reverse ? w-x : x)
                let cy = inset + (reverse ? h-y : y)
                func disc(_ radius: Double, _ color: Color, _ dy: Double = 0) {
                    let r = CGRect(x:cx-radius,y:cy-radius+dy,width:2*radius,height:2*radius)
                    ctx.fill(Path(ellipseIn:r),with:.color(color))
                }
                let power = lights?.brightness(i,count:count,tile:tile,elapsed:elapsed) ?? 0
                disc(rail*0.32,ink.opacity(0.55),rail*0.06)
                if power>0 { disc(rail*0.49,honey.opacity(power*0.85)) }
                disc(rail*0.265,honey)
                disc(rail*0.265,.white.opacity(power))
                disc(rail*0.14,cream,-rail*0.08)
            }
        }.allowsHitTesting(false)
    }
}

struct PaintedTile: View {
    let rail: Double
    var body: some View {
        Canvas { ctx,size in
            let rect = CGRect(origin:.zero,size:size)
            func layer(_ inset:Double,_ color:Color) {
                let r = rect.insetBy(dx:inset,dy:inset)
                ctx.fill(Path(roundedRect:r,cornerRadius:max(2,rail*1.2-inset)),with:.color(color))
            }
            layer(0,honey)
            layer(max(0.6,rail*0.1),ruby)
            layer(rail*0.88,ink)
            layer(rail,Color(red:0.025,green:0.34,blue:0.37))
            let face = rect.insetBy(dx:rail,dy:rail)
            ctx.clip(to:Path(roundedRect:face,cornerRadius:2))
            let plank = Double(face.width)/5
            for j in 0..<5 {
                let x = rail+Double(j)*plank
                let board = CGRect(x:x,y:rail,width:plank-0.7,height:face.height)
                ctx.fill(Path(board),with:.color(lagoon.opacity(j%2==0 ? 0.8 : 0.35)))
                for k in 1...4 {
                    let a = x+plank*Double(k)/5
                    var grain = Path()
                    grain.move(to:CGPoint(x:a,y:rail))
                    grain.addCurve(to:CGPoint(x:a,y:face.maxY),control1:CGPoint(x:a+plank*0.16,y:size.height*0.36),control2:CGPoint(x:a-plank*0.2,y:size.height*0.54))
                    ctx.stroke(grain,with:.color(.white.opacity(0.085)),lineWidth:0.7)
                }
            }
        }
    }
}

struct Marble: View {
    let d:Double
    var body: some View {
        Circle().fill(RadialGradient(colors:[.white,.cyan,.blue,Color.indigo,ink],center:UnitPoint(x:0.32,y:0.22),startRadius:0,endRadius:d*0.85))
            .overlay {
                Circle().trim(from:0.56,to:0.73)
                    .stroke(.white,lineWidth:d*0.095).frame(width:d*0.6,height:d*0.6)
                Circle().fill(.cyan.opacity(0.8)).frame(width:d*0.12,height:d*0.12)
                    .offset(x:d*0.18,y:d*0.28)
            }
            .overlay(Circle().strokeBorder(.white.opacity(0.74),lineWidth:1))
            .frame(width:d,height:d).shadow(color:.black.opacity(0.45),radius:1,y:2)
    }
}
struct Face: View {
    let c:TileContext
    @ObservedObject var g = Game.shared
    var body: some View {
        let h = Double(c.size.height), w = Double(c.size.width)
        let tiny = w<43
        let rail = min(13,max(3.7,min(w*0.10,h*0.133)))
        let full = h>=52
        let lights = c.isPreview ? nil : g.celebration
        let loading = c.isPreview ? c.previewState == .loading || c.previewState == .failed : !g.ready
        let failed = c.isPreview ? c.previewState == .failed : g.failed
        let value = c.isPreview ? (c.previewState == .empty ? 0 : 325) : g.round.best
        let label = failed ? "Retry" : loading ? "Loading" : w<120 ? "Best" : "Today’s best"
        HStack(spacing:w<85 ? 2 : 5) {
            if !tiny || loading { Marble(d:tiny ? 14 : min(h*0.56,w*0.245)) }
            if !loading || w>=80 {
                VStack(spacing:0) {
                    if (full && w>=78) || (loading && w>100) {
                        Text(label).font(heavy(max(10,min(13,h*0.20)))).foregroundStyle(honey)
                    }
                    if !loading {
                        Text(String(value)).font(heavy(min(h*(full ? 0.44 : 0.49), tiny ? 11.5 : w<70 ? 12.5 : w*0.218))).monospacedDigit()
                    } else if w<=100 && !tiny {
                        Text(failed ? "Retry" : "Wait").font(heavy(11))
                    }
                }
                .background(Color(red:0.025,green:0.35,blue:0.38)
                    .mask(LinearGradient(colors:[.clear,.black,.black,.clear],startPoint:.leading,endPoint:.trailing))
                    .padding(.horizontal,-5))
            }
        }
        .foregroundStyle(cream).shadow(color:ink,radius:1,y:1)
        .frame(width:w,height:h)
        .background(PaintedTile(rail:rail))
        .overlay {
            if let lights, !lights.reduced {
                DMAnimation(c,fps:16) { _ in Bulbs(rail:rail,tile:true,lights:lights) }
            } else {
                Bulbs(rail:rail,tile:true,lights:lights)
            }
        }
        .saturation(c.isPopupOpen ? 1.35 : 1)
        .brightness(c.isHovered ? 0.09 : 0).scaleEffect(c.isPressed ? 0.88 : 0.96)
        .tileValue(loading ? label : "Today’s best \(value)")
    }
}

struct Mill: View {
    let angle: Double
    var body: some View {
        ZStack {
            ForEach(0..<4) { i in
                ZStack {
                    Capsule().fill(i%2==0 ? ruby : honey)
                    Capsule().strokeBorder(cream,lineWidth:1.5)
                    Capsule().fill(cream).frame(width:12,height:3).offset(x:8)
                }.frame(width:42,height:11).offset(x:20)
                    .rotationEffect(.degrees(Double(i*90)))
            }
            Circle().fill(ink).frame(width:19,height:19)
            Circle().fill(honey.gradient).frame(width:14,height:14)
            Circle().fill(cream).frame(width:5,height:5)
        }.frame(width:84,height:84).rotationEffect(.radians(angle))
            .shadow(color:.black.opacity(0.42),radius:1,y:3)
    }
}

struct Cabinet: View {
    var body: some View {
        Canvas { ctx,_ in
            func rect(_ x:Double,_ y:Double,_ w:Double,_ h:Double,_ r:Double,_ color:Color) {
                ctx.fill(Path(roundedRect:CGRect(x:x,y:y,width:w,height:h),cornerRadius:r),with:.color(color))
            }
            rect(0,0,400,434,19,honey)
            rect(2,2,396,430,17,ruby)
            rect(16,16,368,402,7,ink)
            for j in 0..<6 {
                let x = Double(20+60*j)
                rect(x,20,59.5,390,0,j%2==0 ? lagoon : Color(red:0.04,green:0.39,blue:0.43))
                for i in 1..<13 {
                    var grain = Path()
                    let a = x+Double(i)*4.5
                    let y = 26+Double((i*71+j*23)%190)
                    grain.move(to:CGPoint(x:a,y:y))
                    grain.addCurve(to:CGPoint(x:a,y:y+163),control1:CGPoint(x:a+6,y:y+80),control2:CGPoint(x:a-7,y:y+75))
                    ctx.stroke(grain,with:.color(.white.opacity(0.07)),lineWidth:Double(i%3)*0.55+0.45)
                }
            }
            for peg in Run.pegs {
                let x = peg.x+20,y = peg.y+20
                rect(x-6.5,y-4,13,14,6.5,ink.opacity(0.65))
                rect(x-6,y-6,12,13,6,Color.brown)
                rect(x-6,y-6,12,11,5.5,honey)
                rect(x-5,y-6,10,9,4.5,cream)
                rect(x-3,y-5,5,3,1.5,.white)
            }
            for i in 0..<5 {
                let x = 20+Double(i*72)
                rect(x+2,338,68,43,7,Color(red:0.51,green:0.23,blue:0.09))
                rect(x+3,338,66,41,7,Color(red:0.83,green:0.48,blue:0.16))
                rect(x+5,340,62,39,6,ink)
                rect(x+7,342,58,37,5,.black.opacity(0.32))
                rect(x+9,347,54,28,5,lagoon.opacity(0.22))
            }
            for i in 1...4 {
                let x = 20+Double(i*72)
                rect(x-4,337,8,42,4,Color.brown)
                rect(x-4,337,7,40,3.5,honey)
                rect(x-3,338,3,36,1.5,cream)
            }
        }.frame(width:400,height:434)
    }
}

struct Booth: View {
    let c:PopupContext
    @ObservedObject var g = Game.shared
    @Environment(\.accessibilityReduceMotion) var reduced
    @State private var slide = 0.0
    var sample:Round {
        if !c.isPreview { return g.round }
        if c.previewExample=="Top cup" { return Round(left:0,score:325,best:325,last:50) }
        return c.previewState == .empty || c.previewState == .loading || c.previewState == .failed ? Round() : Round(left:7,score:65,best:185,last:25)
    }
    func pieces(_ f:Frame) -> some View {
        ZStack(alignment:.topLeading) {
            ForEach(0..<2) { i in
                Mill(angle:f.angles[i]).position(x:Run.hubs[i].x,y:Run.hubs[i].y)
            }
            Marble(d:18).position(x:f.p.x,y:f.p.y)
        }.frame(width:360,height:394)
    }
    func board(_ r:Round, _ active:Bool) -> some View {
        ZStack {
            Cabinet().overlay {
                if c.isPreview && c.previewExample=="Top cup" {
                    Bulbs(rail:17,tile:false,lights:Celebration(reduced:true))
                } else if let lights = g.celebration, !lights.reduced {
                    DMAnimation(c,fps:24) { _ in Bulbs(rail:17,tile:false,lights:lights) }
                } else {
                    Bulbs(rail:17,tile:false,lights:g.celebration)
                }
            }
            ZStack(alignment:.topLeading) {
                if let run = g.flight {
                    DMAnimation(c,fps:30) { _ in
                        let index = min(run.frames.count-1,max(0,Int(Date().timeIntervalSince(g.start)*60)))
                        pieces(run.frames[index])
                    }
                } else {
                    pieces(Frame(p:V(r.aim,20),angles:r.angles))
                        .animation(reduced ? nil : .easeOut(duration:0.2),value:r.angles)
                }
                HStack(spacing:0) {
                    ForEach(-2..<5,id: \.self) { index in
                        let points = r.cups[(index+5)%5]
                        let paint = points==50 ? honey : ruby
                        VStack(spacing:0) {
                            Capsule().fill(cream.gradient).frame(width:70,height:6)
                            Text(String(points)).font(heavy(21)).foregroundStyle(points==50 ? ink : cream)
                                .frame(width:62,height:27)
                                .background(RoundedRectangle(cornerRadius:6).fill(paint.gradient))
                                .shadow(color:ink.opacity(0.5),radius:1,y:2)
                        }.frame(width:72,height:36,alignment:.top)
                    }
                }
                .offset(x:slide)
                .frame(width:360,height:36,alignment:.trailing).clipped()
                .offset(y:353)
                .onChange(of:r.left) { old, new in
                    guard !reduced, new<old else { return }
                    slide = new%2 == 0 ? 144 : 72
                    Task { @MainActor in
                        try? await Task.sleep(for:.milliseconds(20))
                        withAnimation(.easeInOut(duration:0.35)) { slide = 0 }
                    }
                }
                Color.clear.frame(width:360,height:312).contentShape(Rectangle())
                    .gesture(DragGesture(minimumDistance:0).onChanged { v in
                        if active { g.round.aim = min(350,max(10,v.location.x)) }
                    }.onEnded { _ in if active { g.save() } })
            }.frame(width:360,height:394)
        }
    }
    func stat(_ name:String,_ value:Int) -> some View {
        VStack(spacing:0) {
            Text(name).font(heavy(12)).foregroundStyle(honey)
            Text(String(value)).font(heavy(24)).monospacedDigit()
        }.frame(width:89)
    }
    var body: some View {
        let r = sample
        let failed = c.isPreview ? c.previewState == .failed : g.failed
        let ready = c.isPreview ? !failed && c.previewState != .loading : g.ready
        let active = slide==0 && ready && g.flight==nil && r.left>0
        VStack(spacing:9) {
            HStack {
                VStack(alignment:.leading,spacing:-5) {
                    Text("Pocket").foregroundStyle(honey)
                    Text("Pegfall")
                }.font(.system(size:25,weight:.black,design:.serif)).italic()
                Spacer()
                stat("Marbles left",r.left)
                stat("Score",r.score)
                stat("Today’s best",r.best)
            }.padding(.horizontal,16)
            board(r,active)
            Text(failed ? "Couldn’t read the saved game." : !ready ? "Loading your game…" : g.unsaved ? "Couldn’t save progress. Try again." : g.flight != nil ? "Marble in play" : r.left==0 ? "Round complete!   •   Last cup +\(r.last)" : (r.last>0 ? "+\(r.last)   •   " : "") + "Click or drag on the board to aim")
                .font(heavy(14))
            HStack(spacing:9) {
                ForEach(0..<2) { i in
                    Button {
                        guard g.flight==nil && g.round.left>0 else { return }
                        g.round.angles[i] += .pi/12
                        g.save()
                    } label: {
                        Label(i==0 ? "Left mill" : "Right mill",systemImage:"rotate.right")
                            .frame(width:107,height:40).background(lagoon,in:RoundedRectangle(cornerRadius:11))
                    }.disabled(!active)
                }
                Button {
                    if failed { Task { await g.load() } }
                    else if g.unsaved { g.save() }
                    else { g.drop(reduced:reduced) }
                } label: {
                    Text(failed || g.unsaved ? "Retry" : r.left==0 ? "New round" : "Drop marble")
                        .foregroundStyle(ink).frame(width:152,height:40)
                        .background(honey,in:RoundedRectangle(cornerRadius:11))
                }.disabled(!failed && (!ready || g.flight != nil)).keyboardShortcut(.defaultAction)
            }.buttonStyle(.plain).font(heavy(15))
        }.foregroundStyle(cream).frame(width:420,height:614).background(ink)
    }
}
