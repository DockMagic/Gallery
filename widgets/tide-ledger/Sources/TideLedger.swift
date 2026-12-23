import DockMagicKit
import SwiftUI

let ink=Color(red:0.055,green:0.19,blue:0.26)
let paper=Color(red:1,green:0.963,blue:0.86)
let redInk=Color(red:0.69,green:0.2,blue:0.11)
let sea=Color(red:0.03,green:0.43,blue:0.46)
let gold=Color(red:1,green:0.79,blue:0.32)
func serif(_ size:CGFloat)->Font { .system(size:size,weight:.bold,design:.serif) }
struct TideLedger: DockWidget {
    let id="tide-ledger",name="Tide Ledger",symbol="water.waves"
    var tileWidth:TileWidth { .extraWide }
    var tileChrome:TileChrome { .fullBleed }
    var handlesGlyphTier:Bool {true}
    var refreshInterval:TimeInterval? {21600}
    var previewStates:[PreviewState] {[.empty,.loading,.failed]}
    var previewExamples:[String] {["Offline","Metres","Low water","High water"]}
    var popupSizing:PopupSizing {
        let s=CGSize(width:620,height:606)
        return PopupSizing(preferred:s,min:s,max:s)
    }
    func tile(_ c:TileContext)->some View { Face(c:c) }
    func popup(_ c:PopupContext)->some View { Page(c:c) }
}
struct SeaLine: Shape {
    var level: Double
    var phase: Double = 1
    var amplitude: Double = 0
    var animatableData: AnimatablePair<Double, AnimatablePair<Double, Double>> {
        get { .init(level, .init(phase, amplitude)) }
        set { level = newValue.first; phase = newValue.second.first; amplitude = newValue.second.second }
    }
    static func transition(from: Double, to: Double, elapsed: Double) -> SeaLine {
        let t = min(1, max(0, elapsed / 0.85))
        let phase = min(1, max(0, (elapsed - 0.55) / 1.15))
        return SeaLine(level: from + (to-from)*t*t*(3-2*t), phase: phase,
                       amplitude: phase == 1 ? 0 : sin(.pi*phase))
    }
    func surface(_ u:Double, _ h:Double) -> Double {
        let d = u - (1.36*phase - 0.18)
        let ripple = amplitude * exp(-25*d*d) * cos(10*d)
        return h*(0.83-0.58*level) + min(1.3,h*0.045)*sin(5 * .pi*u) - min(5,h*0.13)*ripple
    }
    func path(in r:CGRect)->Path {
        var p=Path()
        p.move(to:.init(x:0,y:surface(0,r.height)))
        for i in 1...64 {
            let u=Double(i)/64
            p.addLine(to:.init(x:u*r.width,y:surface(u,r.height)))
        }
        p.addLine(to:.init(x:r.width,y:r.height))
        p.addLine(to:.init(x:0,y:r.height))
        p.closeSubpath()
        return p
    }
    var engraved:some View {
        Canvas { ctx,s in
            let area = path(in:CGRect(origin:.zero,size:s))
            ctx.fill(area,with:.color(sea))
            ctx.clip(to:area)
            let pitch = max(3,s.height*0.064)
            for i in 0...16 {
                let offset = i == 0 ? 0.6 : pitch*Double(i)
                var line = Path()
                for j in 0...48 {
                    let u=Double(j)/48
                    let pt=CGPoint(x:u*s.width,y:surface(u,s.height)+offset+sin(u*13+Double(i))*min(0.65,offset*0.15))
                    if j==0 {line.move(to:pt)} else {line.addLine(to:pt)}
                }
                let shade = i == 0 ? paper : (i.isMultiple(of:2) ? paper.opacity(0.55):ink.opacity(0.8))
                ctx.stroke(line,with:.color(shade),style:StrokeStyle(lineWidth:i==0 ? 1.2:0.75,dash:i==0 ? []:[9,2,3,2],dashPhase:Double(i)*5))
            }
        }
    }
}
struct Harbour:View {
    let level:Double
    @Environment(\.accessibilityReduceMotion) var reduce
    var tile: TileContext? = nil
    @State private var began: Date?
    @State private var origin = 0.12

    @ViewBuilder private var water: some View {
        if let tile, tile.dockVisible, !tile.isPreview, !reduce, let began {
            DMAnimation(tile, fps: 24) { _ in
                SeaLine.transition(from:origin,to:level,elapsed:Date().timeIntervalSince(began)).engraved
            }
        } else {
            SeaLine(level: level).engraved
        }
    }
    var body:some View {
        ZStack {
            Color(red:0.76,green:0.88,blue:0.84)
            Canvas { ctx,s in
                let h=min(s.height,s.width*1.24),x=s.width*0.32,y=s.height-h
                func point(_ a:Double,_ b:Double)->CGPoint {.init(x:x+h*a,y:y+h*b)}
                func shape(_ coords:[Double],_ color:Color){
                    var p=Path()
                    for i in stride(from:0,to:coords.count,by:2){
                        let v=point(coords[i],coords[i+1])
                        if i==0 {p.move(to:v)} else {p.addLine(to:v)}
                    }
                    p.closeSubpath()
                    ctx.fill(p,with:.color(color))
                }
                ctx.fill(Path(ellipseIn:CGRect(origin:point(0.13,0.09),size:.init(width:h*0.26,height:h*0.26))),with:.color(gold))
                shape([-0.16,0.85,-0.08,0.24,0.08,0.24,0.16,0.85],ink)
                shape([-0.117,0.83,-0.06,0.27,0.06,0.27,0.117,0.83],paper)
                shape([-0.08,0.39,0.08,0.32,0.09,0.45,-0.1,0.53],redInk)
                shape([-0.11,0.65,0.1,0.56,0.12,0.69,-0.12,0.8],redInk)
                shape([-0.12,0.28,-0.12,0.23,-0.08,0.23,-0.08,0.13,-0.12,0.13,0,0.035,0.12,0.13,0.08,0.13,0.08,0.23,0.12,0.23,0.12,0.28],ink)
                shape([-0.045,0.22,-0.045,0.144,0.045,0.144,0.045,0.22],gold)
                shape([-2,0.8,-0.23,0.7,0.19,0.76,0.42,1,-2,1],ink)
            }
            Canvas { ctx,s in
                guard s.height >= 12 else {return}
                let x = s.width*0.82, width = min(14,max(4,s.width*0.17))
                func bar(_ y:Double,_ w:Double,_ h:Double,_ color:Color) {
                    ctx.fill(Path(CGRect(x:x-width/2,y:y,width:w,height:h)),with:.color(color))
                }
                bar(s.height*0.09,width,s.height,ink)
                for i in 0..<10 {
                    let y=s.height*(0.15+Double(i)*0.077)
                    bar(y,width*(i.isMultiple(of:2) ? 0.8:0.45),max(0.8,s.height*0.027),paper)
                }
                bar(s.height*0.09,width,max(1.2,s.height*0.045),redInk)
            }
            water
        }.clipped()
        .onChange(of: level, initial: true) { old, new in
            guard let tile, tile.dockVisible, !tile.isPreview, !reduce else {return}
            origin = old == new ? 0.12 : old
            began = Date()
        }
        .task(id: began) {
            guard began != nil else {return}
            do { try await Task.sleep(for: .milliseconds(1700)) } catch {return}
            began = nil
        }
    }
}
struct Snapshot {
    var b:Book, now:Date, busy:Bool, error:String
    init(_ book:Book,_ date:Date,_ loading:Bool,_ message:String,_ preview:Bool,_ state:PreviewState?,_ example:String?) {
        b=book;now=date;busy=loading;error=message
        guard preview else{return}
        b=Book();busy=state == .loading;error=state == .failed ? "No usable predictions for 1234567. Check the number or retry.":""
        if busy || !error.isEmpty {b.draft="1234567"}
        if state == .empty || busy || !error.isEmpty {return}
        let base=Date(timeIntervalSince1970:1782864000)
        now=base.addingTimeInterval(example=="Metres" ? 3600:21600)
        if example=="Low water" {now=base.addingTimeInterval(33500)}
        if example=="High water" {now=base.addingTimeInterval(11120)}
        b.id="9414290";b.draft=b.id;b.fetched=now.addingTimeInterval(-3600)
        for i in -4...32 {
            let high=i.isMultiple(of:2)
            let d=base.addingTimeInterval(Double(11220+i*22320))
            let v=(high ? 1.54:0.22)+0.39*cos(Double(i)*1.51)
            b.turns.append(Turn(utc:d,local:d,m:v,high:high))
        }
        if example=="Metres" {b.switchUnits()}
        if example=="Offline" {error="Offline. Reconnect and retry."}
    }
    var label:String {
        if busy {return "Loading"}
        if error.hasPrefix("Offline") {return "Offline"}
        if !error.isEmpty {return "Retry"}
        return b.id.isEmpty ? "Set tide":"Refresh"
    }
    var stale:Bool {!error.isEmpty || now.timeIntervalSince(b.fetched ?? now)>=86400}
}
struct Face:View {
    let c:TileContext
    @ObservedObject var model=Ledger.shared
    @State private var wake = Date()
    var body:some View {
        let now = max(wake, Date())
        let deadline = c.isPreview || !c.dockVisible ? nil : model.book.nextChange(now, tile:true)
        draw(Snapshot(model.book,now,model.busy,model.message,c.isPreview,c.previewState,c.previewExample))
            .task(id: deadline) {
                guard let deadline else {return}
                do { try await Task.sleep(for: .seconds(max(0,deadline.timeIntervalSinceNow))) } catch {return}
                wake = Date()
            }
            .dmRefresh {if !c.isPreview {await model.start()}}
    }
    func draw(_ s:Snapshot)->some View {
        let w=c.size.width,h=c.size.height
        let side=c.edge != .bottom
        let full=c.tier == .full
        let tiny=c.tier == .glyph
        let t=s.b.next(s.now)
        let displayLevel = (s.b.level(s.now) * 64).rounded() / 64
        let picture=Harbour(level:displayLevel,tile:t == nil ? nil:c)
        let main=t?.trend ?? s.label
        let title=Text(t == nil && full && main=="Set tide" ? "Set station":main).font(serif(t == nil ? min(13,h*0.31):min(h*(full ? 0.34:0.37),side ? w*0.24:w*0.17))).minimumScaleFactor(0.75)
        let outline=RoundedRectangle(cornerRadius:min(11,h*0.18))
        return Group {
            if side {
                VStack(spacing:0) {
                    if tiny {
                        ZStack {
                            picture
                            Image(systemName:t == nil ? (s.busy ? "hourglass":s.error.isEmpty ? "water.waves":"exclamationmark") :(t?.high==true ? "arrow.up":"arrow.down")).font(.system(size:13,weight:.black)).padding(2).background(paper,in:Circle()).offset(x:w*0.2)
                        }
                    } else {
                        title.padding(.top,full ? 3:1)
                        if let t,full {
                            Text("\(t.kind) tide \(t.time)").font(.system(size:10,weight:.bold))
                            Text("\(s.b.height(t)) \(s.b.unit)").font(.system(size:11,weight:.semibold))
                        } else if let t {
                            Text("\(t.kind) \(t.time)").font(.system(size:min(12,max(10,w*0.17)),weight:.bold)).fontWidth(.condensed)
                        } else if full {Text("Tide Ledger").font(serif(11))}
                        picture
                    }
                }
            } else {
                HStack(spacing:0) {
                    picture.frame(width:w*(full ? 0.29:0.27))
                    VStack(spacing:0) {
                        title
                        if let t,!tiny {
                            Text("\(t.kind) \(full ? "tide " : "")\(t.time)").font(.system(size:full ? min(16,h*0.205):11,weight:.bold))
                            if full {Text("\(s.b.height(t)) \(s.b.unit)").font(serif(min(15,h*0.21))).foregroundStyle(sea)}
                        } else if full {Text("Tide Ledger").font(serif(13))}
                    }.frame(maxWidth:.infinity,maxHeight:.infinity).padding(.horizontal,full ? 7:4)
                    .overlay {
                        if full {
                            ForEach([2.0,4.0],id:\.self) { inset in
                                RoundedRectangle(cornerRadius:6-inset/2).strokeBorder(ink.opacity(0.64),lineWidth:0.6).padding(inset)
                            }
                        }
                    }
                }
            }
        }.monospacedDigit().lineLimit(1).foregroundStyle(ink).frame(width:w,height:h).background(paper)
        .overlay(alignment:.bottomLeading){
            if s.stale && t != nil && side && !full {Circle().fill(redInk).frame(width:6,height:6).padding(3)} else if s.stale && t != nil {Text("Old").font(.system(size:10,weight:.bold)).padding(.horizontal,2).background(gold).padding(.leading,2)}
        }.clipShape(outline).overlay(outline.strokeBorder(c.isPopupOpen ? redInk:c.isHovered ? gold:ink.opacity(0.35),lineWidth:c.isPopupOpen || c.isHovered ? 3:1))
        .scaleEffect(c.isPressed ? 0.92:1)
        .tileValue(t.map{"\($0.trend), \($0.kind) \($0.time), \(s.b.height($0)) \(s.b.unit)"} ?? s.label)
    }
}
