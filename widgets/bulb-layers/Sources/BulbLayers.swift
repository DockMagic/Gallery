import SwiftUI
import DockMagicKit
import Combine

struct BulbLayers:DockWidget {
    let id = "bulb-layers"
    let name = "Bulb Layers"
    let symbol = "leaf"
    var tileWidth:TileWidth { .extraWide }
    var tileChrome:TileChrome { .fullBleed }
    var handlesGlyphTier:Bool { true }
    var popupSizing:PopupSizing {
        let size = CGSize(width:610,height:596)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    var previewStates:[PreviewState] { [.empty,.loading,.failed] }
    var previewExamples:[String] { ["Southern spring","Dormant"] }
    func tile(_ c:TileContext)->some View { Face(c:c) }
    func popup(_ c:PopupContext)->some View { Planner(c:c) }
}
struct Display {
    var plan:Plan
    var phase:Phase
    var time:Double
    @MainActor init(_ g:Garden,_ preview:Bool,_ state:PreviewState?,_ example:String?,_ show:Bool) {
        if preview {
            phase = state == .failed ? .failed : state == .loading ? .loading : .ready
            plan = Plan(south:example == "Southern spring",bulbs:state == .empty || phase != .ready ? [] : Set(Bulb.allCases))
            time = example == "Dormant" ? 10 : example == "Southern spring" ? 2 : 4
        } else {
            plan = g.plan
            phase = g.phase
            time = (show ? g.scrub : nil) ?? Double(plan.local(g.month))
        }
    }
    var month:Int { Int(time.rounded()) }
    var blooms:[Bulb] { plan.open(month) }
    var title:String {
        switch phase {
        case .loading: return "Loading pot"
        case .failed: return "Check pot"
        case .unsaved: return "Unsaved"
        case .ready: return plan.bulbs.isEmpty ? "Plant bulbs" : blooms.isEmpty ? "At rest" : blooms.count > 1 ? "\(blooms.count) in bloom" : blooms.first?.name ?? "In bloom"
        }
    }
}
let sky = LinearGradient(colors:[Color(0x24564e),pine,Color(0x0c2b2c)],startPoint:.topLeading,endPoint:.bottomTrailing)
struct Face:View {
    let c:TileContext
    @ObservedObject var g = Garden.shared
    @Environment(\.accessibilityReduceMotion) var reduce
    var body:some View {
        let d = Display(g,c.isPreview,c.previewState,c.previewExample,c.isPopupOpen)
        let w = c.size.width, h = c.size.height
        let side = w/h < 2
        let tiny = side && h < 50
        let pot = Pot(plan:d.plan,time:d.time).animation(reduce ? nil : .easeOut(duration:0.22),value:d.time)
        let heading = Text(d.title).font(.system(size:d.phase != .ready ? 11 : side ? min(18,w*0.19) : min(h*0.34,w*0.143),weight:.bold,design:.serif)).minimumScaleFactor(0.7).lineLimit(1)
        ZStack {
            sky
            if side {
                VStack(spacing:0) {
                    if tiny {
                        MiniPot(plan:d.plan,time:d.time)
                            .animation(reduce ? nil : .easeOut(duration:0.2),value:d.time)
                    } else { pot }
                    if tiny {
                        Text(d.phase == .failed || d.phase == .unsaved ? "Retry" : d.phase == .loading ? "Pot" : d.plan.bulbs.isEmpty ? "Plant" : d.blooms.isEmpty ? "Rest" : "Bloom").font(.system(size:10,weight:.semibold).width(.condensed)).lineLimit(1)
                    } else { heading.frame(height:h*0.29) }
                }.padding(.horizontal,tiny ? 2 : 4).padding(.vertical,tiny ? 0 : 2)
            } else {
                HStack(spacing:2) {
                    pot.frame(width:w*0.33)
                    VStack(alignment:.leading,spacing:1) {
                        if h>=38 {
                            Text(d.plan.bulbs.isEmpty ? "Bulb Layers" : d.plan.label(d.month)+" • Pot").font(.system(size:max(10,h*0.17),weight:.semibold)).foregroundStyle(gold)
                        }
                        heading
                        if h>=62 && !d.plan.bulbs.isEmpty {
                            Text(d.blooms.count > 1 ? d.blooms.map(\.name).joined(separator:" · ") : "\(d.plan.width) cm • "+(d.plan.south ? "South" : "North")).font(.system(size:max(10,h*0.135))).foregroundStyle(mint).lineLimit(1).minimumScaleFactor(0.78)
                        }
                    }.frame(maxWidth:.infinity,alignment:.leading)
                }.padding(.trailing,4)
            }
        }.foregroundStyle(paper).brightness(c.isPressed ? -0.14 : c.isHovered ? 0.09 : 0)
        .overlay(RoundedRectangle(cornerRadius:9).strokeBorder(gold.opacity(c.isPopupOpen ? 1 : 0),lineWidth:2))
        .clipShape(RoundedRectangle(cornerRadius:9))
        .tileValue(d.plan.label(d.month)+" "+d.title+" "+d.blooms.map(\.name).joined(separator:", "))
        .onReceive(NotificationCenter.default.publisher(for:.NSCalendarDayChanged).merge(with:NotificationCenter.default.publisher(for:.NSSystemTimeZoneDidChange))) { _ in
            let m = Plan.month(Date())
            if m != g.month { g.month = m }
        }.onAppear { g.month = Plan.month(Date()) }
    }
}
struct SeedStyle:ButtonStyle {
    var active = false
    func makeBody(configuration:Configuration)->some View {
        configuration.label.padding(.horizontal,9).frame(minHeight:28)
            .foregroundStyle(active ? pine : paper)
            .background(active ? gold : paper.opacity(0.1),in:RoundedRectangle(cornerRadius:9))
            .opacity(configuration.isPressed ? 0.6 : 1)
    }
}
struct Planner:View {
    let c:PopupContext
    @ObservedObject var g = Garden.shared
    @Environment(\.accessibilityReduceMotion) var reduce
    @State private var dragging:Bulb?
    @State private var point = CGPoint.zero
    @State private var hint = ""
    var d:Display { Display(g,c.isPreview,c.previewState,c.previewExample,true) }
    var plan:Plan { d.plan }
    var position:Double { d.time<=5 ? d.time : 1 }
    func drop(_ b:Bulb,_ p:CGPoint) {
        guard p.y >= 289 && p.y < 472 else { hint = "Drag to the matching soil layer."; return }
        let layer = Int(floor((p.y-289)/61))
        guard p.x>40 && p.x<588 && layer == b.layer else {
            hint = "Drop "+b.name+" in the "+["top","middle","deep"][b.layer]+" layer."
            return
        }
        select(b)
    }
    func select(_ b:Bulb) {
        g.change { $0.plant(b,in:b.layer) }
        hint = ""
    }
    var body:some View {
        ZStack(alignment:.topLeading) {
            sky
            VStack(spacing:0) {
                HStack {
                    Text("Bulb Layers").font(.system(size:27,weight:.bold,design:.serif))
                    Spacer()
                    ForEach([false,true],id:\.self) { south in
                        Button(south ? "Southern" : "Northern") { g.change { $0.south = south } }
                            .buttonStyle(SeedStyle(active:plan.south == south))
                    }
                }.frame(height:42)
                HStack {
                    Text("Pot width").foregroundStyle(mint)
                    Button("−") { g.change { $0.width -= 1 } }.disabled(plan.width<=20)
                    Text("\(plan.width) cm").monospacedDigit().frame(width:48)
                    Button("+") { g.change { $0.width += 1 } }.disabled(plan.width>=80)
                    Spacer()
                    Text("Plant to 3 × bulb height").foregroundStyle(mint)
                }.frame(height:40)
                HStack(spacing:6) {
                    ForEach(Bulb.allCases,id:\.self) { b in
                        VStack(spacing:2) {
                            Canvas { ctx,size in Brush(g:ctx).bulb(size.width/2,17,10,b) }.frame(height:34)
                            Text(b.name).foregroundStyle(b.tint)
                            Text("\(b.height) cm tall").font(.system(size:11)).foregroundStyle(mint)
                        }.frame(maxWidth:.infinity).frame(height:76)
                        .background(.black.opacity(0.15),in:RoundedRectangle(cornerRadius:12))
                        .contentShape(Rectangle())
                        .gesture(DragGesture(minimumDistance:0,coordinateSpace:.named("garden")).onChanged { v in
                            dragging = b
                            point = v.location
                        }.onEnded { v in
                            dragging = nil
                            if hypot(v.translation.width,v.translation.height)<5 { select(b) }
                            else { drop(b,v.location) }
                        }).accessibilityAddTraits(.isButton).accessibilityAction { select(b) }
                    }
                }
                HStack(spacing:12) {
                    Pot(plan:plan,time:d.time,target:dragging?.layer).frame(width:300,height:330)
                        .animation(reduce ? nil : .easeOut(duration:0.2),value:d.time)
                    VStack(alignment:.leading,spacing:0) {
                        Text(plan.label(d.month)).font(.system(size:26,weight:.bold,design:.serif)).foregroundStyle(gold)
                        Text(d.blooms.isEmpty ? d.title : d.blooms.map(\.name).joined(separator:" · ")).font(.system(size:13,weight:.bold)).frame(height:34,alignment:.topLeading)
                        Text(dragging.map { "Drop in the "+["top","middle","deep"][$0.layer]+" layer" } ?? (hint.isEmpty ? "Drag bulbs into the soil or tap to plant." : hint)).foregroundStyle(mint).frame(height:40)
                        ForEach(0..<3,id:\.self) { i in layer(i) }
                        Text("Counts estimate a full layer.").font(.system(size:11)).foregroundStyle(mint).frame(height:24)
                    }.frame(maxWidth:.infinity,alignment:.leading)
                }.frame(height:330)
                slider
            }.padding(.horizontal,20).padding(.top,9)
            .disabled(d.phase == .failed || d.phase == .loading)
            if d.phase == .loading || d.phase == .failed {
                VStack(spacing:12) {
                    Text(d.phase == .failed ? "Couldn’t read your pot" : "Opening your pot").font(.system(size:18,weight:.bold,design:.serif))
                    Pot(plan:Plan(),time:1).frame(width:230,height:240)
                    if d.phase == .failed {
                        Text("Your saved plan is untouched.")
                        Button("Try again") { Task { await g.load() } }
                    }
                }.frame(maxWidth:.infinity,maxHeight:.infinity).background(sky)
            }
            if let b = dragging {
                Canvas { ctx,_ in Brush(g:ctx).bulb(23,26,15,b) }.frame(width:46,height:52).position(point).allowsHitTesting(false)
            }
        }.coordinateSpace(name:"garden").buttonStyle(SeedStyle()).foregroundStyle(paper)
        .font(.system(size:13,weight:.semibold))
        .onDisappear { g.scrub = nil }
    }
    func layer(_ i:Int)->some View {
        let row = plan.row(i)
        let b:Bulb = [Bulb.crocus,.daffodil,.tulip][i]
        return VStack(alignment:.leading,spacing:5) {
            HStack {
                Text(["Top","Middle","Deep"][i]+" · \(b.height*3) cm down")
                Spacer()
                Text("≈ \(plan.fit(b)) bulbs").foregroundStyle(gold)
            }
            HStack(spacing:4) {
                if row.isEmpty {
                    Text(Bulb.allCases.filter{$0.layer == i}.map(\.name).joined(separator:" or ")).foregroundStyle(mint)
                }
                ForEach(row,id:\.self) { item in
                    Button { g.change { $0.bulbs.remove(item) } } label:{
                        Text(item.name+" ×").foregroundStyle(item.tint)
                    }.accessibilityLabel("Remove "+item.name)
                }
            }.frame(height:28)
        }.font(.system(size:12,weight:.semibold)).padding(.horizontal,9).frame(height:59)
        .background(dragging?.layer == i ? gold.opacity(0.25) : .black.opacity(0.16),in:RoundedRectangle(cornerRadius:9)).padding(.vertical,1)
    }
    var slider:some View {
        VStack(spacing:4) {
            HStack {
                Text(g.scrub == nil ? "Bloom calendar" : "Preview").foregroundStyle(gold)
                Spacer()
                if d.phase == .unsaved { Button("Save failed · Retry") { g.save() } }
                Button("This month") { g.scrub = nil; g.month = Plan.month(Date()) }
            }
            GeometryReader { geo in
                let span = geo.size.width-74
                ZStack(alignment:.topLeading) {
                    Capsule().fill(mint.opacity(0.4)).frame(width:span,height:4).offset(x:37,y:10)
                    ForEach(1...5,id:\.self) { m in
                        VStack(spacing:5) {
                            Circle().fill(mint).frame(width:8,height:8).frame(height:24)
                            Text(plan.label(m)).foregroundStyle(m == d.month ? gold : paper)
                        }.frame(width:74).offset(x:span*Double(m-1)/4)
                    }
                    Circle().fill(gold).frame(width:18,height:18).offset(x:28+span*(position-1)/4,y:3).opacity(d.time>5 ? 0 : 1)
                }.frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.topLeading).contentShape(Rectangle())
                .gesture(DragGesture(minimumDistance:0).onChanged { v in
                    g.scrub = min(5,max(1,1+Double((v.location.x-37)*4/span)))
                }.onEnded { _ in g.scrub = (g.scrub ?? position).rounded() })
            }.frame(height:49)
        }
    }
}
