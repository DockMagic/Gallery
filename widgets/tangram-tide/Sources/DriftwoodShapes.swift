import DockMagicKit
import SwiftUI

struct DriftwoodShapes: DockWidget {
    let id = "driftwood-shapes"
    let name = "Driftwood Shapes"
    let symbol = "fish"
    var handlesGlyphTier:Bool { true }
    var tileChrome:TileChrome { .fullBleed }
    var popupSizing:PopupSizing {
        let size = CGSize(width:640,height:560)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    var previewStates:[PreviewState] { [.empty,.loading] }
    var previewExamples:[String] { ["Completed"] }
    func tile(_ c:TileContext)->some View { BeachTile(c:c) }
    func popup(_ c:PopupContext)->some View { Puzzle(c:c) }
}
struct BeachTile:View {
    let c:TileContext
    @ObservedObject var model = Beach.shared
    var body:some View {
        let last = c.isPreview ? (c.previewState == .empty || c.previewState == .loading ? nil : c.previewExample == "Completed" ? 0 : 1) : model.book.last
        let f = reef[last ?? 0]
        Canvas { g,size in
            let w = size.width,h = size.height
            let r = CGRect(x:1,y:1,width:w-2,height:h-2)
            let frame = Path(roundedRect:r,cornerRadius:min(w,h)*0.24)
            g.fill(frame,with:.linearGradient(Gradient(colors:[cream,pigment(0xe4ab69)]),startPoint:.zero,endPoint:point(w,h)))
            g.stroke(frame,with:.color(c.isPopupOpen ? sea : .white.opacity(c.isHovered ? 1 : 0.54)),lineWidth:c.isPopupOpen ? 2 : 1)
            g.translateBy(x:w/2,y:h/2)
            let s = min((w-4)/f.outline.boundingRect.width,(h-4)/f.outline.boundingRect.height)*(c.isPressed ? 0.72 : c.isHovered ? 0.96 : 0.89)
            g.scaleBy(x:s,y:s)
            g.fill(f.outline,with:.color(sea))
            if last != nil {
                for i in 0..<6 {
                    if min(w,h)>58 { timber(g,f,i,wet:true) }
                    else {g.fill(f.parts[i],with:.color(pigment(woods[i])))}
                    g.stroke(f.parts[i],with:.color(ink),style:StrokeStyle(lineWidth:5,lineJoin:.round))
                }
                shine(g,f)
            } else {
                g.stroke(f.outline,with:.color(ink.opacity(0.5)),lineWidth:4)
                for i in 0..<6 {g.stroke(f.parts[i],with:.color(cream.opacity(0.55)),lineWidth:3)}
            }
        }.tileValue(last == nil ? "Start a puzzle" : f.name)
    }
}
let slots = [3,0,4,5,2,1]
func home(_ i:Int)->P {
    let slot = slots[i]
    return point(slot<3 ? 81 : 559,76+Double(slot%3)*134)
}
struct Puzzle:View {
    let c:PopupContext
    @ObservedObject var model = Beach.shared
    @State private var selected = 0
    @State private var dragging:Int?
    @State private var location = P.zero
    @State private var guides = false
    @State private var wave = 0.0
    @Environment(\.accessibilityReduceMotion) var reduced
    var book:Logbook {
        if !c.isPreview {return model.book}
        var b = Logbook()
        if c.previewExample == "Completed" { b.current.placed = Array(repeating:true,count:6); b.current.seconds = 153 }
        else if c.previewState != .empty && c.previewState != .loading {
            b.current.placed[3] = true
            b.current.seconds = 37
        }
        return b
    }
    var body:some View {
        let b = book, r = b.current, f = reef[b.index]
        let loading = c.isPreview ? c.previewState == .loading : !model.ready
        VStack(spacing:0) {
            HStack(spacing:12) {
                arrow(-1)
                VStack(spacing:2) {
                    Text(f.name).font(.system(size:23,weight:.bold,design:.serif))
                    Text("Figure \(b.index+1) of 12").font(.system(size:12,weight:.medium))
                }.frame(width:165)
                arrow(1)
                Spacer()
                ClockFace(round:r,live:!c.isPreview && c.isKey,model:model,index:b.index,hidden:b.hidden).id(b.index)
                Button { model.book.hidden.toggle(); model.save() } label:{
                    Image(systemName:b.hidden ? "timer" : "eye.slash").frame(width:32,height:32)
                }.help(b.hidden ? "Show timer" : "Hide timer")
                Button { restart() } label:{ Image(systemName:"arrow.counterclockwise").frame(width:32,height:32) }.help("Restart figure")
            }.disabled(loading).padding(.horizontal,20).frame(height:72).background(cream)
            ZStack {
                Sand()
                board(f,r)
                Surf(progress:wave)
            }.frame(width:640,height:420).clipped()
            HStack(spacing:12) {
                if loading {
                    if model.error && !c.isPreview {
                        Button("Retry loading progress") { Task {await model.load()} }
                    } else {Text("Preparing the beach")}
                } else if model.error && !c.isPreview {
                    Button("Progress unsaved · Retry") {model.save()}
                } else if r.won {
                    Image(systemName:"checkmark.seal.fill")
                    Text("Figure complete").font(.headline)
                    Spacer()
                    action("Next figure","arrow.right",true){navigate(1)}
                } else {
                    Text("\(r.placed.filter{$0}.count) / 6").font(.system(size:20,weight:.bold,design:.rounded))
                    Text("Drag a piece into place").font(.system(size:13))
                    Spacer()
                    action("Rotate","rotate.right",false){change(false)}
                    action("Flip","arrow.left.and.right.righttriangle.left.righttriangle.right",false){change(true)}
                    action("Guides","circle.dashed",guides){guides.toggle()}
                }
            }.padding(.horizontal,20).frame(width:640,height:68).foregroundStyle(cream).background(sea)
        }.font(.system(size:15,weight:.semibold)).foregroundStyle(sea).buttonStyle(.plain)
        .disabled(loading && !model.error)
        .onAppear {choose()}
        .onChange(of:model.ready){_,_ in choose()}
    }
    func action(_ title:String,_ icon:String,_ active:Bool,_ run:@escaping ()->Void)->some View {
        Button(action:run) {
            Label(title,systemImage:icon).font(.system(size:14,weight:.semibold))
                .padding(.horizontal,13).frame(height:36).foregroundStyle(active ? sea : cream)
                .background(active ? cream : cream.opacity(0.14),in:Capsule())
        }
    }
    func arrow(_ step:Int)->some View {
        Button {navigate(step)} label:{
            Image(systemName:step<0 ? "chevron.left" : "chevron.right")
                .frame(width:34,height:34).background(sea.opacity(0.09),in:Circle())
        }.help(step<0 ? "Previous figure" : "Next figure")
    }
    func choose() {
        selected = slots.indices.first(where:{!book.current.placed[$0]}) ?? 0
        dragging = nil
        wave = 0
    }
    func restart() {
        model.book.current = Round()
        choose()
        model.save()
    }
    func navigate(_ step:Int) {
        model.book.index = (book.index+step+reef.count)%reef.count
        choose()
        model.save()
    }
    func change(_ flip:Bool) {
        var r = book.current
        guard !r.placed[selected] else {return}
        r.started = true
        if flip { r.mirrored[selected].toggle() }
        else { r.turns[selected] = (r.turns[selected]+1)%4 }
        model.book.current = r
        model.save()
    }
    func delta(_ f:Figure,_ i:Int)->P {
        point(location.x-320-f.anchors[i].x,location.y-210-f.anchors[i].y)
    }
    func board(_ f:Figure,_ r:Round)->some View {
        Canvas { g,_ in
            var center = g
            center.translateBy(x:320,y:210)
            var rim = center
            rim.translateBy(x:0,y:3)
            rim.stroke(f.outline,with:.color(cream.opacity(0.86)),style:StrokeStyle(lineWidth:6,lineJoin:.round))
            center.fill(f.outline,with:.color(pigment(0x976336).opacity(0.38)))
            center.stroke(f.outline,with:.color(pigment(0x84532c)),style:StrokeStyle(lineWidth:3,lineJoin:.round))
            for i in 0..<6 {
                if r.placed[i] {timber(center,f,i,wet:r.won)}
                else if guides || (dragging == i && r.matches(i,delta(f,i))) {
                    if selected == i {center.fill(f.parts[i],with:.color(sea.opacity(0.26)))}
                    center.stroke(f.parts[i],with:.color(selected == i ? sea : ink.opacity(0.55)),style:StrokeStyle(lineWidth:2,dash:[5,4]))
                }
            }
            if r.won {shine(center,f)}
            for i in 0..<6 where !r.placed[i] {
                let h = home(i)
                let pad = Path(roundedRect:CGRect(x:h.x-61,y:h.y-60,width:122,height:120),cornerRadius:26)
                g.fill(pad,with:.color(cream.opacity(selected == i ? 0.55 : 0.25)))
                if selected == i {g.stroke(pad,with:.color(sea),lineWidth:2)}
                if dragging != i {drawPiece(g,f,r,i,h,false)}
            }
            if let i = dragging { drawPiece(g,f,r,i,location,true) }
        }.contentShape(Rectangle()).gesture(DragGesture(minimumDistance:0)
            .onChanged { v in
                guard !r.won,model.ready,let i = slots.indices.first(where:{
                    !r.placed[$0] && abs(home($0).x-v.startLocation.x)<=61 && abs(home($0).y-v.startLocation.y)<=60
                }) else {return}
                selected = i
                if !r.started {model.book.current.started = true}
                if hypot(v.translation.width,v.translation.height)>3 {
                    dragging = i
                    let rect = f.parts[i].boundingRect
                    let w = (r.turns[i]%2 == 0 ? rect.width : rect.height)/2+5
                    let h = (r.turns[i]%2 == 0 ? rect.height : rect.width)/2+5
                    location = point(max(w,min(640-w,v.location.x)),max(h,min(420-h,v.location.y-8)))
                }
            }.onEnded { _ in
                if let i = dragging {
                    model.book.drop(i,delta(f,i))
                    dragging = nil
                    if model.book.current.placed[i] {
                        choose()
                        if model.book.current.won && !reduced {
                            withAnimation(.easeInOut(duration:2.5)){wave = 1}
                        }
                    }
                }
                model.save()
            })
    }
    func drawPiece(_ context:GraphicsContext,_ f:Figure,_ r:Round,_ i:Int,_ pos:P,_ lift:Bool) {
        var g = context
        let rect = f.parts[i].boundingRect
        let scale = lift ? 1 : min(1,96/max(rect.width,rect.height))
        g.translateBy(x:pos.x,y:pos.y)
        g.scaleBy(x:scale,y:scale)
        g.rotate(by:.degrees(Double(r.turns[i])*90))
        if r.mirrored[i] {g.scaleBy(x:-1,y:1)}
        g.translateBy(x:-rect.midX,y:-rect.midY)
        timber(g,f,i,lift:lift)
    }
}
struct ClockFace:View {
    let round:Round
    let live:Bool
    let model:Beach
    let index:Int
    let hidden:Bool
    @State private var display:String?
    var body:some View {
        if live && round.started && !round.won {
            TimelineView(.periodic(from:.now,by:1)) { time in
                Group {
                    if hidden {Color.clear.frame(width:1,height:1)}
                    else {readout(display ?? round.elapsed)}
                }
                .onChange(of:time.date) { previous,now in
                    model.advance(now.timeIntervalSince(previous),index:index)
                    display = model.book.current.elapsed
                }
            }.onAppear {display = round.elapsed}
        } else if !hidden {readout(round.elapsed)}
    }
    func readout(_ value:String)->some View {
        Text(value).monospacedDigit().font(.system(size:value.count > 7 ? 14 : 18,weight:.medium))
    }
}
