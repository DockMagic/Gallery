import DockMagicKit
import SwiftUI

struct FilterBeam: DockWidget {
    let id = "filter-beam"
    let name = "Filter Beam"
    let symbol = "light.beacon.max"
    var tileWidth:TileWidth { .extraWide }
    var handlesGlyphTier:Bool { true }
    var tileChrome:TileChrome { .fullBleed }
    var previewStates:[PreviewState] { [.empty,.loading,.failed] }
    var previewExamples:[String] { ["Solved","Six lamps"] }
    var popupSizing:PopupSizing {
        let size = CGSize(width:510,height:540)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    func tile(_ c:TileContext) -> some View { BeamTile(c:c) }
    func popup(_ c:PopupContext) -> some View { Playhouse(c:c) }
}
struct Face {
    let stage:Stage?
    let message:String
    @MainActor init(_ preview:Bool,_ state:PreviewState?,_ example:String?,_ rig:Rig) {
        if preview {
            var s = Stage.example
            if example == "Solved" { for p in s.solution { _ = s.place(p) } }
            if example == "Six lamps" { s = .make(24); for p in s.solution.prefix(4) { _ = s.place(p) } }
            stage = state == .empty || state == .failed || state == .loading ? nil : s
            message = state == .failed ? "Retry" : state == .loading ? "Wait" : "Play"
        } else {
            stage = rig.stage
            message = rig.loading ? "Wait" : rig.failed ? "Retry" : "Play"
        }
    }
}
struct BeamTile:View {
    let c:TileContext
    @ObservedObject var rig = Rig.shared
    @Environment(\.accessibilityReduceMotion) var reduce
    var body:some View {
        let f = Face(c.isPreview,c.previewState,c.previewExample,rig)
        let w = c.size.width, h = c.size.height
        let wide = w > h*1.65
        let little = h < 35
        let n = f.stage?.width ?? 3
        let title = f.stage.map{ $0.won ? "Solved" : $0.title } ?? f.message
        let labelWidth = wide ? w*0.45 : w-4
        let label = f.stage?.tileLabel(width:labelWidth) ?? title
        let fontSize = wide ? min(24,max(10,w*0.103)) : little ? 10 : min(16,w*0.19)
        let hall = wide ? w*0.53 : w
        let high = wide ? h*0.86 : h - (little ? 12 : 19)
        let pitch = hall*0.78/CGFloat(n)
        let x = wide ? w*0.29 : w/2
        let y = wide ? h*0.5 : high/2+1
        let active = c.isHovered || c.isPopupOpen || c.isPressed
        ZStack {
            Velvet()
            ForEach(0..<n,id:\.self) { i in
                let center = x + (CGFloat(i)-CGFloat(n-1)/2)*pitch
                let tint = f.stage?.light(i) ?? .white
                Beam(light:tint,small:true).frame(width:pitch*0.99,height:high*0.60)
                    .opacity(f.stage == nil ? 0.53 : 1)
                    .position(x:center,y:y+high*0.17)
                if high >= 40 {
                    Dancer(flipped:i%2 == 1)
                        .frame(width:min(pitch*0.76,high*0.31),height:min(pitch*1.09,high*0.44))
                        .position(x:center,y:y+high*0.41-min(pitch*1.09,high*0.44)/2)
                }
                Lamp().frame(width:min(pitch*0.69,high*0.42),height:high*0.22)
                    .position(x:center,y:y-high*0.35)
            }
            TileSlides(stage:f.stage, pitch:pitch, high:high, count:n, reduce:reduce)
                .frame(width:CGFloat(n)*pitch,height:high).position(x:x,y:y)
            VStack(spacing:1) {
                if wide && w >= 134 { Text("Filter Beam").font(.system(size:min(16,w*0.077),weight:.medium,design:.serif)).foregroundStyle(gilt) }
                Text(label).font(.system(size:fontSize,weight:.bold)).fontWidth(label == "Random" && labelWidth < 42 ? .condensed : .standard)
                    .foregroundStyle(.white).lineLimit(1).minimumScaleFactor(0.82)
            }.frame(width:labelWidth).position(x:wide ? w*0.73 : w/2,y:wide ? h/2 : h-(little ? 7 : 11))
        }
        .frame(width:w,height:h)
        .clipShape(RoundedRectangle(cornerRadius:7))
        .overlay(RoundedRectangle(cornerRadius:7).strokeBorder(c.isPressed ? .white : c.isPopupOpen ? gilt : gilt.opacity(active ? 0.85 : 0.24),lineWidth:c.isPressed ? 3 : c.isPopupOpen ? 2 : 1))
        .tileValue("Filter Beam, "+title)
    }
}

struct Foil:View {
    let gel:Gel
    var body:some View {
        ZStack {
            RoundedRectangle(cornerRadius:5).fill(LinearGradient(colors:[.white,gel.color.tint,gel.color.tint,gel.color.tint.opacity(0.65)],startPoint:.topLeading,endPoint:.bottomTrailing))
                .overlay(RoundedRectangle(cornerRadius:5).strokeBorder(.white.opacity(0.55)))
            HStack(spacing:0) {
                ForEach(0..<gel.span,id:\.self) { _ in
                    Text(gel.color.letter).bold().foregroundStyle(night).frame(maxWidth:.infinity)
                }
            }
        }
    }
}
struct Ticket: ButtonStyle {
    var primary = false
    func makeBody(configuration:Configuration) -> some View {
        configuration.label.font(.system(size:13,weight:.semibold)).padding(.horizontal,14).frame(height:32)
            .foregroundStyle(primary ? night : gilt)
            .background(RoundedRectangle(cornerRadius:8).fill(primary ? gilt : wine).overlay(RoundedRectangle(cornerRadius:8).strokeBorder(gilt.opacity(0.45))))
            .opacity(configuration.isPressed ? 0.65 : 1)
    }
}
struct Playhouse:View {
    let c:PopupContext
    @ObservedObject var rig = Rig.shared
    @State private var selected:Int?
    @State private var hint = ""
    @State private var confirming = false
    @Environment(\.accessibilityReduceMotion) var reduce
    var body:some View {
        let face = Face(c.isPreview,c.previewState,c.previewExample,rig)
        ZStack {
            night
            Velvet().frame(height:345).position(x:255,y:172.5)
            if let s = face.stage {
                board(s)
            } else {
                opening(face.message)
            }
        }.frame(width:510,height:540).foregroundStyle(.white).buttonStyle(.plain)
    }
    func start(_ stage:Stage?) {
        rig.history = []; hint = ""; selected = nil; confirming = false
        rig.update(stage)
    }
    func opening(_ mode:String) -> some View {
        VStack(spacing:14) {
            Text("Filter Beam").font(.system(size:36,weight:.bold,design:.serif)).foregroundStyle(gilt)
            HStack(spacing:4) {
                ForEach(0..<3,id:\.self) { i in
                    VStack(spacing:0) {
                        Lamp().frame(width:36,height:20)
                        Beam(light:.white,small:false).frame(width:98,height:180)
                            .overlay(alignment:.bottom){ Dancer(flipped:i == 1).frame(width:64,height:94).padding(.bottom,14) }
                    }
                }
            }
            Text(mode == "Retry" ? "Saved stage unavailable" : mode == "Wait" ? "Opening the theatre" : "Match the lights to the costumes")
                .font(.system(size:20,weight:.semibold,design:.serif))
            Text("Cyan removes red. Magenta removes green.\nYellow removes blue. Stack two gels to mix colours.")
                .multilineTextAlignment(.center).lineSpacing(4)
            Text("Choose a gel, then a slot. A long gel covers two lights.").foregroundStyle(gilt)
            if mode == "Play" {
                Button("Start level 1"){start(.make(0))}.buttonStyle(Ticket(primary:true))
            } else if mode == "Retry" {
                HStack {
                    Button("Retry"){rig.reload()}.buttonStyle(Ticket())
                    Button(confirming ? "Confirm new game" : "New game"){if confirming {start(.make(0))} else {confirming = true}}.buttonStyle(Ticket(primary:true))
                }
            }
        }.font(.system(size:14))
    }
    func choose(_ s:Stage,_ r:Int,_ x:Int) {
        var next = s
        if let i = s.pieces.firstIndex(where:{$0.row == r && $0.covers(x)}) {
            next.pieces.remove(at:i)
        } else if let k = selected {
            guard next.place(Placement(kind:k,row:r,col:x)) else { hint = "Choose two open slots starting at the left one."; return }
        } else { hint = "Choose a gel from the box first."; return }
        rig.history = Array((rig.history + [s.pieces]).suffix(80))
        selected = nil; hint = ""; rig.update(next)
    }
    func board(_ s:Stage) -> some View {
        let pitch = min(113,420/CGFloat(s.width))
        return ZStack {
            HStack {
                Text("Filter Beam").font(.system(size:20,weight:.bold,design:.serif)).foregroundStyle(gilt)
                Spacer()
                Text(s.level == 25 ? "Random" : s.title+" of 25")
                Spacer()
                Text(s.won ? "Solved" : "\(s.matches) of \(s.width) matched").foregroundStyle(gilt)
            }.font(.system(size:13,weight:.semibold)).padding(.horizontal,44).position(x:255,y:21)
            ForEach(0..<s.width,id:\.self) { i in
                let x = 255+(CGFloat(i)-CGFloat(s.width-1)/2)*pitch
                column(s,i,pitch).position(x:x,y:175)
                ForEach(0..<2,id:\.self) { r in
                    Button {choose(s,r,i)} label:{
                        RoundedRectangle(cornerRadius:5).fill(night.opacity(0.85))
                            .overlay(RoundedRectangle(cornerRadius:5).strokeBorder(gilt.opacity(selected == nil ? 0.44 : 0.96),style:StrokeStyle(lineWidth:1.2,dash:[5,3])))
                            .overlay(Text("+").foregroundStyle(gilt))
                            .frame(width:pitch-6,height:27)
                    }.accessibilityLabel("Lamp \(i+1), slot \(r+1)").position(x:x,y:58+CGFloat(r)*33)
                }
            }
            controls(s)
            ForEach(s.solution.indices,id:\.self) { i in
                strip(s,i,pitch)
            }
        }
    }
    func strip(_ s:Stage,_ i:Int,_ pitch:CGFloat) -> some View {
        let k = s.solution[i].kind
        let index = s.solution.prefix(i).filter{$0.kind == k}.count
        let p = s.pieces.first{$0.kind == k && $0.copy == index}
        let gel = s.solution[i].gel
        let x = p.map{255+(CGFloat($0.col)+CGFloat(gel.span-s.width)/2)*pitch} ?? (60+78*CGFloat(k))
        let y = p.map{58+CGFloat($0.row)*33} ?? 396
        return Foil(gel:gel).frame(width:p == nil ? (gel.span == 1 ? 29 : 56) : pitch*CGFloat(gel.span)-6,height:p == nil ? 22 : 27)
            .position(x:x,y:y).animation(reduce ? nil : .easeInOut(duration:0.3),value:p)
            .allowsHitTesting(false)
    }
    func column(_ s:Stage,_ i:Int,_ pitch:CGFloat) -> some View {
        let light = s.light(i), target = s.light(i,target:true)
        return ZStack {
            Beam(light:light,small:false).frame(width:pitch-3,height:136).position(x:pitch/2,y:198)
            Lamp().frame(width:33,height:19).position(x:pitch/2,y:121)
            Dancer(flipped:i%2 == 1).frame(width:56,height:81).position(x:pitch/2,y:212)
            Text(light.letter+" · "+light.name).font(.system(size:pitch < 80 ? 10 : 11,weight:.bold)).lineLimit(1).fixedSize().foregroundStyle(light.tint)
                .position(x:pitch/2,y:276)
            VStack(spacing:1) {
                HStack(spacing:3) {
                    if light == target { Image(systemName:"checkmark.circle.fill") }
                    Text(target.letter)
                }.font(.system(size:16,weight:.heavy))
                Text(target.name).font(.system(size:12,weight:.bold))
            }.foregroundStyle(night).frame(width:min(82,pitch-6),height:45)
                .background(RoundedRectangle(cornerRadius:6).fill(target.tint.gradient).overlay(RoundedRectangle(cornerRadius:6).strokeBorder(.white.opacity(0.5))))
                .position(x:pitch/2,y:310)
        }.frame(width:pitch,height:350)
    }
    func controls(_ s:Stage) -> some View {
        VStack(spacing:8) {
            Text(s.won ? "Every costume matches!" : !hint.isEmpty ? hint : selected.map{Gel.kinds[$0].span == 2 ? "Choose the left slot of a neighbouring pair." : "Choose an empty slot above a lamp."} ?? "Choose a gel, then a slot. Click a fitted gel to return it.")
                .foregroundStyle(gilt).font(.system(size:13,weight:.medium)).frame(height:21)
            HStack(spacing:6) {
                ForEach(0..<6,id:\.self) { k in
                    let gel = Gel.kinds[k]
                    Button {selected = selected == k ? nil : k; hint = ""} label:{
                        VStack(spacing:3) {
                            if s.left(k) == 0 { Text(gel.span == 1 ? gel.color.letter : gel.color.letter+"   "+gel.color.letter).frame(height:22) }
                            else { Color.clear.frame(height:22) }
                            Text(gel.color.name).bold()
                            Text("\(gel.span == 1 ? "Short" : "Long") × \(s.left(k))")
                        }.font(.system(size:11)).frame(width:72,height:69)
                            .background(RoundedRectangle(cornerRadius:8).fill(selected == k ? wine : Color(rgb:0x2c192a)).overlay(RoundedRectangle(cornerRadius:8).strokeBorder(selected == k ? gilt : gilt.opacity(0.25),lineWidth:selected == k ? 2 : 1)))
                    }.disabled(s.left(k)==0).opacity(s.left(k)==0 ? 0.85 : 1)
                }
            }
            Text("Cyan cuts red     •     Magenta cuts green     •     Yellow cuts blue").font(.system(size:12)).foregroundStyle(gilt)
            HStack {
                Button("Undo"){
                    var next = s
                    if let last = rig.history.popLast() { next.pieces = last } else { _ = next.pieces.popLast() }
                    selected = nil; hint = ""; rig.update(next)
                }.disabled(rig.history.isEmpty && s.pieces.isEmpty).opacity(rig.history.isEmpty && s.pieces.isEmpty ? 0.45 : 1)
                Button("Clear"){
                    rig.history = Array((rig.history + [s.pieces]).suffix(80)); var next = s; next.pieces = []; rig.update(next); selected = nil; hint = ""
                }.disabled(s.pieces.isEmpty).opacity(s.pieces.isEmpty ? 0.45 : 1)
                Spacer()
                if rig.unsaved { Button("Retry save"){ rig.update(s) } }
                if s.won {
                    Button(s.level >= 24 ? "Random stage  →" : "Next level  →"){start(s.level >= 24 ? .randomStage() : .make(s.level+1))}.buttonStyle(Ticket(primary:true))
                }
            }.buttonStyle(Ticket()).frame(width:462).padding(.top,4)
        }.position(x:255,y:436)
    }
}

extension Stage {
    func tileLabel(width:CGFloat) -> String {
        if won { return width < 48 ? "Won" : "Solved" }
        if level == 25 { return title }
        return width < (level < 9 ? 36 : 43) ? "Lv \(level+1)" : title
    }
}

struct TileSlides:View {
    let stage:Stage?
    let pitch, high:CGFloat
    let count:Int
    let reduce:Bool

    var body:some View {
        let thickness = max(0.85,high*0.031)
        let gap = max(1.25,high*0.057)
        let top = high*0.26 + gap*0.65
        ZStack {
            ForEach(0..<count,id:\.self) { i in
                let x = (CGFloat(i)+0.5)*pitch
                ForEach(0..<2,id:\.self) { row in
                    let y = top+CGFloat(row)*gap
                    Rectangle().fill(.white.opacity(0.16))
                        .frame(width:pitch*0.76,height:thickness)
                        .position(x:x,y:y)
                }
            }
            ForEach(0..<count,id:\.self) { i in
                ForEach(0..<2,id:\.self) { row in
                    let gel = stage?.pieces.first{$0.row == row && $0.col == i}?.gel
                    let tint = gel?.color.tint ?? .clear
                    let bridge:CGFloat = gel?.span == 2 ? 1 : 0
                    Rectangle()
                        .fill(LinearGradient(colors:[tint.opacity(0.7),tint,tint.opacity(0.75)],startPoint:.leading,endPoint:.trailing))
                        .overlay(alignment:.top) { Rectangle().fill(.white.opacity(gel == nil ? 0 : 0.28)).frame(height:0.35) }
                        .frame(width:pitch*(0.72+bridge),height:thickness)
                        .position(x:(CGFloat(i)+0.5+bridge/2)*pitch,y:gel == nil ? thickness : top+CGFloat(row)*gap)
                        .animation(reduce ? nil : .easeInOut(duration:0.3),value:gel)
                }
            }
        }
    }
}
