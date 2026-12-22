import DockMagicKit
import SwiftUI

let ink = Color(red:0.062,green:0.073,blue:0.105)
let ivory = Color(red:1,green:0.94,blue:0.78)
let coral = Color(red:1,green:0.39,blue:0.29)
let ice = Color(red:0.36,green:0.84,blue:1)
extension Face {
    var tint: Color { phase == "Work" ? coral : phase == "Rest" ? ice : ivory }
}
struct RoundBell: DockWidget {
    let id = "round-bell"
    let name = "Round Bell"
    let symbol = "bell.fill"
    var handlesGlyphTier: Bool { true }
    var tileWidth: TileWidth { .wide }
    var tileChrome: TileChrome { .fullBleed }
    var previewStates: [PreviewState] { [.empty,.loading] }
    var previewExamples: [String] { ["Rest","Done"] }
    var popupSizing: PopupSizing {
        let s = CGSize(width:420,height:492)
        return PopupSizing(preferred:s,min:s,max:s)
    }
    func tile(_ c: TileContext) -> some View { ScoreTile(c:c) }
    func popup(_ c: PopupContext) -> some View { Arena(c:c) }
}
func sampleMatch(_ example:String?, _ state:PreviewState?) -> Match {
    var m = Match()
    if state == .empty || state == .loading { return m }
    m.plan.name = "Heavy bag"
    m.save()
    m.paused = example != "Done"
    m.held = example == "Rest" ? 447 : example == "Done" ? 660 : 263
    return m
}

struct ScoreTile: View {
    let c: TileContext
    @ObservedObject var ref = Referee.shared
    var body: some View {
        let m = c.isPreview ? sampleMatch(c.previewExample,c.previewState) : ref.match
        Group {
            if m.start != nil && c.dockVisible {
                TimelineView(.periodic(from:m.start!,by:1)) { tick in score(m,tick.date) }
            } else { score(m,.now) }
        }
        .onChange(of:c.dockVisible,initial:true) { _,v in if !c.isPreview { ref.visible = v } }
        .task { if !c.isPreview { await ref.load() } }
    }
    func score(_ m:Match,_ date:Date) -> some View {
        let f = m.face(date)
        let h = c.size.height, w = c.size.width
        let big = h >= 58 && w >= 68
        let tiny = h < 36
        let micro = h < 27
        let label = big ? "\(f.phase.uppercased())  •  ROUND \(f.round)" : "\(f.phase) \(f.round)"
        let digits = micro ? "\(f.left/60)" + String(format:":%02d",f.left%60) : clockText(f.left)
        return VStack(spacing:0) {
            Text(label).font(.system(size:max(10,h*0.19),weight:.black).width(.condensed))
                .foregroundStyle(ink).minimumScaleFactor(0.75)
                .padding(.horizontal,3).frame(maxWidth:.infinity).frame(height:max(10,h*0.32)).background(f.tint)
            Text(digits).font(.system(size:micro ? 12 : min(h*0.51,w*0.38),weight:.heavy).width(.condensed))
                .monospacedDigit().fixedSize(horizontal:false,vertical:micro).foregroundStyle(ivory).minimumScaleFactor(0.65)
                .padding(.horizontal,tiny ? 1 : 4).frame(maxWidth:.infinity,maxHeight:.infinity)
            if big {
                HStack(spacing:2) {
                    ForEach(1...m.plan.rounds,id:\.self) { i in
                        Capsule().fill(i <= f.round ? f.tint : .white.opacity(0.23))
                    }
                }.frame(height:3).padding(.horizontal,8).padding(.bottom,5)
            }
        }
        .frame(width:w-2,height:micro ? h : h-2)
        .background(ink).clipShape(RoundedRectangle(cornerRadius:h*0.12))
        .overlay(RoundedRectangle(cornerRadius:h*0.12).strokeBorder(c.isPopupOpen ? ivory : f.tint.opacity(0.52),lineWidth:c.isPopupOpen ? 1.5 : micro ? 0 : 1))
        .brightness(c.isHovered ? 0.11 : 0).scaleEffect(c.isPressed ? 0.92 : 1)
        .frame(width:w,height:h)
        .tileValue("\(f.phase), round \(f.round), \(f.left) seconds left")
    }
}

struct Rig: View {
    let remaining: CGFloat
    var body: some View {
        Canvas { ctx,s in
            for side in [false,true] {
                var g = ctx
                if side { g.translateBy(x:s.width,y:0); g.scaleBy(x:-1,y:1) }
                for i in 0..<3 {
                    let y = s.height-24-CGFloat(i)*15
                    var p = Path()
                    p.move(to:CGPoint(x:0,y:y-6))
                    p.addLine(to:CGPoint(x:44,y:y))
                    let rope = [ice,ivory,coral][i]
                    g.stroke(p,with:.color(rope.opacity(0.22)),lineWidth:3)
                    g.stroke(p.trimmedPath(from:0,to:remaining),with:.color(rope),lineWidth:3)
                }
                for x: CGFloat in [23,61] {
                    let y:CGFloat = x == 23 ? 31 : 19
                    g.fill(Path(CGRect(x:x-1,y:0,width:2,height:y)),with:.color(.gray))
                    var shade = Path()
                    shade.addLines([CGPoint(x:x-6,y:y-8),CGPoint(x:x+6,y:y-8),CGPoint(x:x+13,y:y),CGPoint(x:x-13,y:y)])
                    shade.closeSubpath()
                    g.fill(shade,with:.color(.gray))
                    g.fill(Path(ellipseIn:CGRect(x:x-12,y:y-2,width:24,height:5)),with:.color(ivory))
                    g.fill(Path(CGRect(x:x-38,y:y,width:76,height:42)),with:.radialGradient(Gradient(colors:[ivory.opacity(0.38),.clear]),center:CGPoint(x:x,y:y),startRadius:0,endRadius:38))
                }
            }
        }
    }
}
struct Flip: AnimatableModifier {
    var angle:Double
    var animatableData:Double { get { angle } set { angle = newValue } }
    func body(content:Content) -> some View {
        content.opacity(abs(angle) > 45 ? 0 : 1).rotation3DEffect(.degrees(angle*2),axis:(1,0,0),perspective:0.35)
    }
}
struct Arena: View {
    let c: PopupContext
    @ObservedObject var ref = Referee.shared
    @Environment(\.accessibilityReduceMotion) var reduce
    var m: Match { c.isPreview ? sampleMatch(c.previewExample,c.previewState) : ref.match }
    var body: some View {
        VStack(spacing:14) {
            Group {
                if let start = m.start {
                    TimelineView(.periodic(from:start,by:1)) { tick in board(m.face(tick.date)) }
                } else { board(m.face(.now)) }
            }.frame(height:170).background(ink.gradient)
                .clipShape(RoundedRectangle(cornerRadius:16))
            HStack(spacing:10) {
                Button { ref.change { $0.toggle(.now) } } label:{
                    Label(m.start != nil ? "Pause" : m.paused ? "Resume" : m.held > 0 ? "Start again" : "Start",
                          systemImage:m.start != nil ? "pause.fill" : "play.fill")
                        .frame(maxWidth:.infinity,minHeight:48).background(ivory,in:RoundedRectangle(cornerRadius:12)).foregroundStyle(ink)
                }.keyboardShortcut(.return,modifiers:.command)
                Button { ref.change { $0.reset() } } label:{
                    Label("Reset",systemImage:"arrow.counterclockwise").frame(width:116,height:48)
                        .background(.white.opacity(0.1),in:RoundedRectangle(cornerRadius:12))
                }
            }.font(.system(size:17,weight:.bold)).buttonStyle(.plain)
            editor.disabled(!m.editable)
            Divider()
            HStack {
                Toggle("Bell",isOn:binding(\.bell))
                Spacer()
                Toggle(ref.denied ? "Alerts unavailable" : "Alerts while Dock is hidden",isOn:binding(\.alerts))
            }.toggleStyle(.switch).controlSize(.small)
        }
        .disabled(!c.isPreview && !ref.ready)
        .padding(16).frame(maxWidth:.infinity,maxHeight:.infinity)
        .background(Color(red:0.115,green:0.124,blue:0.16))
        .overlay(alignment:.bottom) {
            if !ref.error.isEmpty {
                Button(ref.error + " · Retry") { Task { if ref.ready { ref.persist() } else { await ref.load() } } }
                    .padding(8).background(ink)
            }
        }
        .task { if !c.isPreview { await ref.load() } }
    }
    func binding<T>(_ path:WritableKeyPath<Match,T>) -> Binding<T> {
        Binding(get:{ m[keyPath:path] },set:{ v in ref.change { $0[keyPath:path] = v } })
    }
    func board(_ f:Face) -> some View {
        VStack(spacing:12) {
            Text("ROUND BELL").tracking(3).font(.system(size:15,weight:.black)).foregroundStyle(ivory)
            HStack(spacing:18) {
                ZStack {
                    VStack(spacing:0) {
                        Text("ROUND").font(.system(size:13,weight:.black)).tracking(1)
                        Text("\(f.round)").font(.system(size:54,weight:.black).width(.condensed))
                        Text("of \(m.plan.rounds)").font(.system(size:12,weight:.bold))
                    }.foregroundStyle(ink).frame(width:88,height:110)
                        .background(ivory.gradient,in:RoundedRectangle(cornerRadius:9))
                        .id(f.round).transition(.asymmetric(insertion:.modifier(active:Flip(angle:-90),identity:Flip(angle:0)),removal:.modifier(active:Flip(angle:90),identity:Flip(angle:0))))
                }.animation(reduce ? nil : .easeInOut(duration:0.42),value:f.round)
                VStack(spacing:0) {
                    Text(f.phase.uppercased()).tracking(3).font(.system(size:19,weight:.black)).foregroundStyle(f.tint)
                    Text(clockText(f.left)).font(.system(size:65,weight:.heavy).width(.condensed)).monospacedDigit().foregroundStyle(.white)
                    Text(m.paused ? "PAUSED" : f.left == 0 ? "COMPLETE" : c.previewState == .loading || (!c.isPreview && !ref.ready) ? "LOADING" : m.start == nil ? "READY" : "TIME LEFT")
                        .font(.system(size:11,weight:.bold)).tracking(2).foregroundStyle(.secondary)
                }.frame(width:184)
            }
        }.frame(maxWidth:.infinity,maxHeight:.infinity)
        .padding(.bottom,10)
        .background(Rig(remaining:f.remaining))
        .overlay(alignment:.bottom) {
            GeometryReader { area in
                Capsule().fill(.white.opacity(0.16))
                    .overlay(alignment:.leading) {
                        Capsule().fill(f.tint).frame(width:area.size.width * f.remaining)
                    }
            }.frame(height:4).padding(.horizontal,16).padding(.bottom,7)
        }
    }
    var editor: some View {
        VStack(spacing:12) {
            HStack {
                Text("Set editor").font(.headline)
                Spacer()
                if !m.editable { Text("Reset to edit").foregroundStyle(.secondary) }
                else if m.saved.isEmpty { Text("Name your first set").foregroundStyle(.secondary) }
                else {
                    Menu("Saved sets (\(m.saved.count))") {
                        ForEach(m.saved,id:\.name) { p in
                            Button(p.name) { ref.change { $0.plan = p } }
                        }
                    }.fixedSize()
                }
            }.frame(height:24)
            HStack(spacing:8) {
                field("Work",\.plan.work,coral)
                field("Rest",\.plan.rest,ice)
                field("Rounds",\.plan.rounds,ivory)
            }
            HStack {
                TextField("Set name",text:Binding(get:{m.plan.name},set:{ value in ref.change { $0.plan.name = String(value.prefix(32)) } }))
                    .textFieldStyle(.roundedBorder)
                Button(m.index == nil ? "Save set" : "Update") { ref.change { $0.save() } }
                    .disabled(m.key.isEmpty || (m.saved.count >= 12 && m.index == nil))
                if let i = m.index {
                    Button { ref.change { $0.saved.remove(at:i); $0.plan.name = "" } } label:{ Image(systemName:"trash") }.accessibilityLabel("Delete set")
                }
            }.controlSize(.large)
        }
    }
    func field(_ title:String,_ path:WritableKeyPath<Match,Int>,_ color:Color) -> some View {
        let n = m[keyPath:path]
        let count = title == "Rounds"
        let step = count ? 1 : 10
        let limit = count ? 20 : 3599
        return VStack(spacing:7) {
            Group {
                if count { Text(title) }
                else {
                    Menu {
                        ForEach(["00:10","00:20","00:30","00:45","01:00","01:30","02:00","03:00","05:00","10:00","15:00","20:00","25:00","30:00","45:00","50:00"],id:\.self) { value in
                            Button(value) {
                                if let seconds = SetPlan.parse(value) { ref.change { $0[keyPath:path] = seconds } }
                            }
                        }
                    } label: { HStack(spacing:4) { Text(title); Image(systemName:"chevron.down") } }
                    .menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize()
                }
            }.font(.system(size:13,weight:.bold)).foregroundStyle(color).frame(height:20)
            HStack(spacing:1) {
                ForEach([-1,1],id:\.self) { d in
                    if d == 1 {
                        Text(count ? "\(n)" : clockText(n)).monospacedDigit().font(.system(size:17,weight:.bold)).frame(maxWidth:.infinity)
                    }
                    Button { ref.change { $0[keyPath:path] = min(limit,max(step,n+d*step)) } } label:{
                        Image(systemName:d == 1 ? "plus" : "minus").frame(width:28,height:30).background(.white.opacity(0.09),in:RoundedRectangle(cornerRadius:7))
                    }.buttonStyle(.plain).disabled(d < 0 ? n <= step : n >= limit)
                        .accessibilityLabel((d == 1 ? "Increase " : "Decrease ")+title)
                        .buttonRepeatBehavior(.enabled)
                }
            }
        }.padding(.vertical,10).padding(.horizontal,4).background(.black.opacity(0.21),in:RoundedRectangle(cornerRadius:11))
    }
}
