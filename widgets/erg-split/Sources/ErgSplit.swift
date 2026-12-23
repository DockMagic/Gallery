import DockMagicKit
import SwiftUI

struct ErgSplit: DockWidget {
    let id = "erg-split"
    let name = "Erg Split"
    let symbol = "figure.rower"
    var handlesGlyphTier: Bool { true }
    var tileWidth: TileWidth { .extraWide }
    var tileChrome: TileChrome { .fullBleed }
    var previewExamples:[String] { ["Mid-stroke"] }
    var previewStates:[PreviewState] { [.empty,.loading,.failed] }
    var popupSizing: PopupSizing {
        let s = CGSize(width:416,height:614)
        return PopupSizing(preferred:s,min:s,max:s)
    }
    func tile(_ c:TileContext) -> some View { Face(c:c) }
    func popup(_ c:PopupContext) -> some View { House(c:c) }
}
extension Crew {
    func view(_ preview:Bool,_ state:PreviewState?) -> (Logbook,String) {
        if !preview { return (book,status) }
        switch state {
        case .empty: return (Logbook(),"")
        case .failed: return (Logbook(),"Retry")
        case .loading: return (Logbook(),"Loading")
        default: return (Logbook(split:112.5,best:438),"")
        }
    }
}
let cream = Color(red:1,green:0.93,blue:0.78)
let brass = Color(red:1,green:0.76,blue:0.38)
let ink = Color(red:0.16,green:0.075,blue:0.04)
let lake = Color(red:0.025,green:0.24,blue:0.26)
struct Cedar:View {
    var body:some View {
        Canvas { g,s in
            let h = s.height > 180 ? 43.0 : s.height
            for j in 0..<Int(ceil(s.height/h)) {
                let y = CGFloat(j)*h
                let r = CGRect(x:0,y:y,width:s.width,height:h)
                g.fill(Path(r),with:.linearGradient(Gradient(colors:[Color(red:0.5,green:0.24,blue:0.12),Color(red:0.32,green:0.13,blue:0.07),ink]),startPoint:r.origin,endPoint:CGPoint(x:0,y:y+h)))
                for i in 0..<Int(h/2) {
                    let b = y+CGFloat(i)*2
                    var p = Path()
                    for x in stride(from:0.0,through:s.width+4,by:4) {
                        let pt = CGPoint(x:x,y:b+sin(x/28+Double(j)+b/6)*1.4+sin(x/11+b)*0.45)
                        if x == 0 { p.move(to:pt) } else { p.addLine(to:pt) }
                    }
                    g.stroke(p,with:.color(i%3 == 0 ? brass.opacity(0.12):.black.opacity(0.16)),lineWidth:0.8)
                }
                g.fill(Path(CGRect(x:0,y:y,width:s.width,height:1)),with:.color(brass.opacity(0.32)))
            }
        }
    }
}
struct Shell:View {
    let pace:Double?
    @Environment(\.accessibilityReduceMotion) var reduce
    var previewFrame:Int? = nil
    @State private var currentFrame = 0
    private var frameIndex:Int { previewFrame ?? currentFrame }
    private var phase:Double { Stroke.progress(frameIndex) }
    @State private var run = 0
    var body:some View {
        Canvas { g,s in
            let w = s.width, h = s.height
            let f = pace.map { min(1,max(0,(180-$0)/90)) } ?? 0
            let sea = Color(red:0.04,green:0.33+f*0.24,blue:0.36+f*0.25)
            g.fill(Path(CGRect(origin:.zero,size:s)),with:.linearGradient(Gradient(colors:[lake,sea,lake]),startPoint:.zero,endPoint:CGPoint(x:0,y:h)))
            g.translateBy(x:w/2,y:h/2)
            func point(_ x:Double,_ y:Double)->CGPoint { CGPoint(x:x,y:y) }
            func line(_ a:CGPoint,_ b:CGPoint,_ color:Color,_ size:Double) {
                var p = Path(); p.move(to:a); p.addLine(to:b)
                g.stroke(p,with:.color(color),style:StrokeStyle(lineWidth:size,lineCap:.round))
            }
            for i in 0..<Int(w*h/(85+h*0.8)) {
                let x = sin(Double(i)*73)*w/2, y = cos(Double(i)*13)*h/2
                line(point(x,y),point(x+3+h*0.16,y),.white.opacity(0.16),max(0.6,h/105))
            }
            let detailed = h >= 180 && w > 300
            let l = detailed ? w*0.33 : min(w*0.45,h*2.1)
            let a = min(h*0.44,w*0.42)
            let b = detailed ? 15.0 : min(l*0.22,max(1.7,h*0.091))
            if pace != nil && w > 26 {
                for side in [-1.0,1.0] {
                    for i in 0...2 {
                        let y = side*b*(1.4+Double(i)*0.47)
                        line(point(-l*0.25,y),point(-l*(0.44+0.52*f-Double(i)*0.1),y*1.45),cream.opacity(0.6),max(0.8,b*0.15))
                    }
                }
            }
            var hull = Path()
            hull.move(to:point(-l,0))
            for side in [1.0,-1.0] {
                hull.addCurve(to:point(side*l,0),control1:point(-side*l*0.43,side*b*1.36),control2:point(side*l*0.55,side*b*1.36))
            }
            g.fill(hull.offsetBy(dx:0,dy:max(1,b*0.35)),with:.color(.black.opacity(0.55)))
            g.fill(hull,with:.linearGradient(Gradient(colors:[.white,cream,brass]),startPoint:point(0,-b),endPoint:point(0,b)))
            if l > 25 {
                for x in [0.45,0.52] {
                    line(point(l*x,-b*0.62),point(l*x,b*0.62),Color(red:0.82,green:0.15,blue:0.06),max(1,l*0.042))
                }
            }
            let well = CGRect(x:-l*0.28,y:-b*0.73,width:l*(detailed ? 0.61:0.53),height:b*1.46)
            g.fill(Path(roundedRect:well,cornerRadius:b),with:.color(ink))
            for side in [-1.0,1.0] {
                line(point(-l*0.18,b*0.38*side),point(l*0.17,b*0.38*side),brass,max(0.5,b*0.15))
                if b > 3 && !detailed {
                    line(point(-l*0.115,-b*0.44),point(-l*0.115,b*0.44),Color(red:0.64,green:0.32,blue:0.14),b*0.78)
                    line(point(-l*0.115,-b*0.4),point(-l*0.115,b*0.4),brass,b*0.19)
                }
                let lock = point(0,a*0.30*side)
                let ripple = Stroke.ripple(frameIndex)
                if ripple > 0 {
                    let radius = a*(0.08+0.22*ripple)
                    let center = point(a*0.39,side*a*0.77)
                    for scale in [1.0,0.56] {
                        let x = radius*scale, y = x*0.69
                        let ring = CGRect(x:center.x-x,y:center.y-y,width:2*x,height:2*y)
                        g.stroke(Path(ellipseIn:ring),with:.color(.white.opacity(0.93*(1-ripple))),lineWidth:max(0.8,a*0.022))
                    }
                }
                for x in [-0.22,0.17] { line(point(x*l,side*b*0.7),lock,cream,max(1,b*0.24)) }
                var o = g
                o.translateBy(x:0,y:lock.y)
                o.rotate(by:.degrees(side*Stroke.angle(frameIndex)))
                o.scaleBy(x:1,y:side)
                let thick = max(1.2,a*0.059)
                func bar(_ x:Double,_ y:Double,_ width:Double,_ height:Double,_ color:Color) {
                    o.fill(Path(roundedRect:CGRect(x:x-width/2,y:y,width:width,height:height),cornerRadius:width*0.16),with:.color(color))
                }
                bar(0,-a*0.32,thick*1.45,a*0.96,ink)
                bar(0,-a*0.32,thick*0.84,a*0.96,brass)
                let blade = max(2.1,a*0.175)
                bar(0,a*0.46,blade,a*0.26,ink)
                bar(0,a*0.44,blade,a*0.26,Color(red:0.94,green:0.21,blue:0.1))
                bar(0,a*0.52,blade,a*0.062,.white)
                bar(-blade*0.34,a*0.45,blade*0.16,a*0.24,cream.opacity(0.65))
            }
            if detailed {
                let seat = Stroke.seat(frameIndex)
                let shoulder = seat - 2 + 10*phase
                let jersey = Color(red:0.93,green:0.21,blue:0.09)
                let skin = Color(red:0.99,green:0.69,blue:0.42)
                let navy = Color(red:0.05,green:0.10,blue:0.17)
                let angle = Stroke.angle(frameIndex)*Double.pi/180
                for side in [-1.0,1.0] {
                    let foot = point(-28,side*5)
                    let knee = point((seat-28)*0.5,side*(9-4*phase))
                    line(foot,knee,navy,6)
                    line(knee,point(seat,side*4),navy,7)
                    line(foot,point(-32,side*5),cream,5)
                }
                line(point(seat,-7),point(seat,7),navy,10)
                line(point(seat+6,0),point(shoulder,0),jersey,19)
                for side in [-1.0,1.0] {
                    let hand = point(a*0.30*sin(angle),side*a*0.30*(1-cos(angle)))
                    let elbow = point(shoulder-11+14*phase,side*(14+6*phase))
                    let joint = point(shoulder,side*12)
                    line(joint,elbow,ink,6)
                    line(elbow,hand,ink,5)
                    line(joint,elbow,skin,5)
                    line(elbow,hand,skin,4)
                    line(point(shoulder,0),joint,jersey,11)
                    line(point(shoulder-3,side*8),point(shoulder+3,side*8),cream,2)
                }
                let head = shoulder-2
                line(point(head-2,0),point(head,0),ink,14)
                line(point(head-6,0),point(head,0),brass,9)
                line(point(head-1,0),point(head+1,0),cream,12)
                line(point(head-3,-4),point(head-3,4),jersey,2)
            }
        }
        .onChange(of:pace) { _,_ in run += 1 }
        .onChange(of:reduce) { _,_ in run = 0; currentFrame = 0 }
        .task(id:reduce ? -1 : run) {
            currentFrame = 0
            guard run > 0, !reduce, let pace else { return }
            let interval = Stroke.duration(pace)
            do {
                try await Task.sleep(for:.milliseconds(210))
                for i in 1...48 {
                    try await Task.sleep(for:.seconds(interval/24))
                    currentFrame = i
                }
            } catch { return }
        }
    }
}
struct Face:View {
    let c:TileContext
    @ObservedObject var crew = Crew.shared
    var body:some View {
        let (log,status) = crew.view(c.isPreview,c.previewState)
        let w = c.size.width, h = c.size.height
        let side = c.edge != .bottom
        let full = c.tier == .full
        let tiny = side && h < 34
        let shape = RoundedRectangle(cornerRadius:min(10,h*0.19))
        let msg = status.isEmpty ? "Set split" : status
        let label = log.split.map { Logbook.clock($0) } ?? msg
        let layout = side ? AnyLayout(VStackLayout(spacing:0)) : AnyLayout(HStackLayout(spacing:0))
        let narrow = side && h < 45 && log.split != nil
        let mainSize = full ? h*(side ? 0.265:0.33) : max(11,h*(side ? (narrow ? 0.46:0.28):0.41))
        let splitText = Text(tiny && log.split == nil ? (status.isEmpty ? "Split":status == "Loading" ? "Wait":"Retry") : label)
            .font(.system(size:log.split == nil ? min(13,max(10,h*0.35)):mainSize,weight:.bold,design:.rounded).monospacedDigit())
            .minimumScaleFactor(0.64)
        let watts = Text(log.split.map { Logbook.power($0)+" W" } ?? "")
            .font(.system(size:max(10,h*(side ? (narrow ? 0.36:0.15):full ? 0.19:0.29)),weight:.semibold))
            .foregroundStyle(brass).minimumScaleFactor(0.65)
        Group {
            if narrow {
                VStack(spacing:0) {
                    splitText.frame(height:h*0.51)
                    HStack(spacing:1) {
                        Shell(pace:log.split,previewFrame:c.isPreview && c.previewExample == "Mid-stroke" ? 7:nil).frame(width:w*0.29,height:h*0.43).clipShape(RoundedRectangle(cornerRadius:2))
                        watts.fontWidth(.condensed)
                    }.frame(height:h*0.45)
                }.padding(.horizontal,1)
            } else {
                layout {
                    Shell(pace:log.split,previewFrame:c.isPreview && c.previewExample == "Mid-stroke" ? 7:nil)
                        .frame(width:side ? w : w*(full ? 0.49:0.39),height:side ? h*(full ? 0.365:0.40):h)
                    VStack(spacing:0) {
                        if full {
                            Text("Erg Split").foregroundStyle(brass).font(.system(size:max(10,h*(side ? 0.155:0.18)),weight:.bold,design:.serif))
                        }
                        splitText
                        if log.split != nil { watts }
                    }.padding(.horizontal,tiny ? 1:4).frame(maxWidth:.infinity,maxHeight:.infinity)
                }
            }
        }.lineLimit(1)
        .frame(width:w,height:h).foregroundStyle(cream).background(Cedar()).clipShape(shape)
        .overlay(shape.fill(c.isPressed ? .black.opacity(0.32):c.isHovered ? .white.opacity(0.14):.clear))
        .overlay(shape.strokeBorder(c.isPopupOpen ? brass : cream.opacity(0.36),lineWidth:c.isPopupOpen ? 2:1))
        .tileValue("Erg Split " + label + (log.split.map { ", " + Logbook.power($0) + " watts" } ?? ""))
    }
}
struct House:View {
    let c:PopupContext
    @ObservedObject var crew = Crew.shared
    @State private var editing = [String:String]()
    @FocusState private var focus:String?
    @State private var confirm = ""
    @State private var choosing = false
    var log:Logbook { crew.view(c.isPreview,c.previewState).0 }
    func change(_ action:(inout Logbook)->Void) {
        var next = log
        action(&next)
        crew.save(next)
    }
    func field(_ key:String,_ title:String,_ value:String,_ hint:String) -> some View {
        VStack(alignment:.leading,spacing:5) {
            Text(title).font(.system(size:12,weight:.semibold))
            TextField("",text:Binding(get:{
                log.draft?[key] ?? (focus == key ? editing[key] : nil) ?? value
            },set:{ v in
                editing[key] = String(v.prefix(64))
                change { _ = $0.enter(key,v) }
            }))
            .background(alignment:.leading) {
                if (log.draft?[key] ?? value).isEmpty && focus != key {
                    Text(hint).foregroundStyle(ink.opacity(0.68))
                }
            }
            .focused($focus,equals:key)
            .onSubmit { focus = nil }
            .textFieldStyle(.plain).foregroundStyle(ink).font(.system(size:17,weight:.bold).monospacedDigit())
            .padding(.horizontal,8).frame(height:34)
            .background(LinearGradient(colors:[brass,cream,cream],startPoint:.top,endPoint:.bottom),in:RoundedRectangle(cornerRadius:6))
            .overlay(RoundedRectangle(cornerRadius:6).strokeBorder(log.draft?[key] != nil ? .red:focus == key ? Color.cyan:ink,lineWidth:2))
        }
    }
    func button(_ text:String,_ active:Bool = false,_ action:@escaping ()->Void)->some View {
        Button { focus = nil; action() } label:{
            Text(text).font(.system(size:12,weight:.bold)).padding(.horizontal,9).frame(minWidth:27,minHeight:26)
                .foregroundStyle(active ? ink:cream)
                .background(active ? brass:lake,in:RoundedRectangle(cornerRadius:6))
                .overlay(RoundedRectangle(cornerRadius:6).strokeBorder(brass.opacity(0.55)))
        }.buttonStyle(.plain)
    }
    @ViewBuilder func clear(_ key:String)->some View {
        if confirm == key {
            button("Delete",true) {
                change {
                    if key == "best" { $0.best = nil; $0.draft?["best"] = nil }
                    else if key == "distance" { $0.custom = nil; $0.course = nil; $0.draft?["distance"] = nil; choosing = false }
                    else { $0.split = nil; for k in ["split","watts","time"] { $0.draft?[k] = nil } }
                }
                editing = [:]; confirm = ""
            }
            button("Keep") { confirm = "" }
        } else { button("Clear") { confirm = key } }
    }
    var body:some View {
        let status = crew.view(c.isPreview,c.previewState).1
        let custom = choosing || ![2000,5000].contains(log.meters) || log.draft?["distance"] != nil
        VStack(spacing:0) {
            HStack {
                Text("Erg Split").font(.system(size:24,weight:.bold,design:.serif))
                Spacer()
                if crew.unsaved { button("Retry save",true) { crew.save(log) } }
                else if log.split != nil { clear("goal") }
            }.padding(.horizontal,18).frame(height:49).background(Cedar())
            Shell(pace:log.split,previewFrame:c.isPreview && c.previewExample == "Mid-stroke" ? 7:nil).frame(height:status.isEmpty ? 201:265)
                .overlay(Rectangle().strokeBorder(brass,lineWidth:1.5))
            if status.isEmpty {
                VStack(spacing:11) {
                    HStack(spacing:7) {
                        button("2,000 m",!custom && log.meters == 2000){ select(2000) }
                        button("5,000 m",!custom && log.meters == 5000){ select(5000) }
                        button("Custom",custom) {
                            choosing = true
                            if let m = log.custom { select(m); choosing = true }
                            focus = "distance"
                        }
                        Spacer()
                        if custom {
                            TextField("",text:Binding(get:{ log.draft?["distance"] ?? log.custom.map(String.init) ?? "" },set:{ v in change { _ = $0.enter("distance",v) } }))
                                .focused($focus,equals:"distance").accessibilityLabel("Custom metres").textFieldStyle(.plain).padding(5).foregroundStyle(ink).background(cream,in:RoundedRectangle(cornerRadius:5)).frame(width:77)
                            Text("m")
                        }
                    }
                    HStack(spacing:9) {
                        field("split","Split / 500 m",log.split.map(Logbook.clock) ?? "","m:ss")
                        field("watts","Watts",log.split.map(Logbook.power) ?? "","Power")
                        field("time","Finish time",log.split.map{Logbook.clock($0*Double(log.meters)/500)} ?? "","m:ss")
                    }
                    HStack {
                        if let key = log.draft?.keys.sorted().first {
                            Text(key == "distance" ? "Enter 1–1,000,000 metres." : key == "best" ? "Best 2k must be 2:00–40:00." : "Use a split of 0:30–10:00 per 500 m.")
                            Spacer()
                            button("Revert"){ change { $0.draft?[key] = nil }; editing[key] = nil }
                        } else if custom {
                            Text(log.custom == nil ? "Using \(log.meters) m until set" : "Custom distance")
                            Spacer()
                            if log.custom != nil { clear("distance") }
                        } else {
                            Text("Enter any one value. Use minutes:seconds or seconds.")
                            Spacer()
                        }
                    }.font(.system(size:12)).foregroundStyle(brass).frame(height:26)
                    Rectangle().fill(brass.opacity(0.6)).frame(height:1)
                    HStack {
                        field("best","Best 2,000 m",log.best.map(Logbook.clock) ?? "","m:ss").frame(width:112)
                        if log.best != nil { clear("best") }
                        Spacer()
                        VStack(alignment:.trailing,spacing:4) {
                            Text(confirm == "best" ? "Targets":"Training splits").font(.system(size:17,weight:.bold,design:.serif))
                            Text(confirm == "best" ? "Per 500 m":"Best pace ± seconds").font(.system(size:11)).foregroundStyle(brass)
                        }
                    }
                    ForEach(0..<3,id:\.self) { i in
                        let delta = log.offsets[i]
                        HStack(spacing:6) {
                            Text(["Steady","Threshold","Sprint"][i]).frame(width:80,alignment:.leading)
                            button("−"){ shift(i,-1) }.disabled(delta <= -60)
                            Text(String(format:"%+d s",delta)).monospacedDigit().frame(width:48)
                            button("+"){ shift(i,1) }.disabled(delta >= 60)
                            Spacer()
                            if let p = log.target(i) {
                                Text(Logbook.clock(p)).bold().monospacedDigit()
                                button("Use"){ change { $0.split = p; for k in ["split","time","watts"] { $0.draft?[k] = nil } }; editing = [:] }
                            } else { Text(log.best == nil ? "Set best 2k":"Outside range").foregroundStyle(brass) }
                        }.font(.system(size:13))
                    }
                }.padding(.horizontal,18).padding(.top,14)
            } else {
                Spacer()
                Text(status == "Loading" ? "Opening the logbook" : "Couldn’t read the logbook").font(.title3.bold())
                if status != "Loading" { button("Try again",true){ Task { await crew.load() } }.padding() }
            }
            Spacer(minLength:0)
        }.frame(width:416,height:614).background(
            LinearGradient(colors:[ink,Color(red:0.34,green:0.145,blue:0.076),ink],startPoint:.topLeading,endPoint:.bottomTrailing)
        ).foregroundStyle(cream)
        .onChange(of:focus){ old,_ in if let old { editing[old] = nil } }
    }
    func select(_ m:Int) {
        choosing = false
        change { $0.course = m; $0.draft?["time"] = nil; $0.draft?["distance"] = nil }
    }
    func shift(_ i:Int,_ step:Int) {
        change { var a = $0.offsets; a[i] = min(60,max(-60,a[i]+step)); $0.shifts = a }
    }
}
