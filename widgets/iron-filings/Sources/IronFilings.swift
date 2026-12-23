import DockMagicKit
import SwiftUI
import AppKit

struct IronFilings: DockWidget {
    let id = "iron-filings"
    let name = "Iron Filings"
    let symbol = "magnet"
    var handlesGlyphTier:Bool { true }
    var tileChrome:TileChrome { .fullBleed }
    var tileWidth:TileWidth { .extraWide }
    var popupSizing: PopupSizing {
        let s=CGSize(width:600,height:480)
        return PopupSizing(preferred:s,min:s,max:s)
    }
    var previewStates:[PreviewState] { [.empty,.loading,.failed] }
    var previewExamples:[String] { ["Four magnets"] }
    func tile(_ c:TileContext)->some View { Face(c:c) }
    func popup(_ c:PopupContext)->some View { Bench(c:c) }
}
let brown=Color(red:0.22,green:0.105,blue:0.056)
func preview(_ state:PreviewState?,_ example:String?)->(Sheet,String) {
    if state == .empty { return (Sheet(),"") }
    if state == .loading { return (Sheet(),"Loading") }
    if state == .failed { return (Sheet(),"Unavailable") }
    if example == "Four magnets" {
        var s=Sheet(lines:true)
        for _ in 0..<4 { s.add() }
        return (s,"")
    }
    return (.demo,"")
}
struct Paper:View {
    var sheet:Sheet
    var tile=false
    var selection:Int?=nil
    var previewing:Bool
    var hovered=false
    @MainActor var swivel:Swivel {
        if !previewing { return Experiment.shared.swivel }
        var sample=sheet
        sample.settle(from:Sheet(),bed:Bed(sheet))
        return Swivel(sample)
    }
    @Environment(\.accessibilityReduceMotion) var reduce
    var body:some View {
        MaterialSurface().overlay {
            let motion=swivel
            let clock=motion.since.isFinite ? motion.since:0
            Pattern(sheet:sheet,selected:selection,tile:tile,swivel:motion,reduce:reduce,tick:clock,hover:hovered ? 1:0,progress:Double(sheet.seed%2))
                .animation(reduce ? nil:.linear(duration:Swivel.duration),value:clock)
                .animation(reduce ? nil:.easeInOut(duration:0.46),value:hovered)
                .animation(reduce ? nil:.easeOut(duration:0.42),value:sheet.seed)
        }
    }
}
struct Face:View {
    let c:TileContext
    @ObservedObject var model=Experiment.shared
    @Environment(\.accessibilityReduceMotion) var reduce
    var body:some View {
        let (s,status)=c.isPreview ? preview(c.previewState,c.previewExample):(model.sheet,model.state)
        let wide=c.size.width>c.size.height*1.65
        let large=c.size.height>=54
        let caption = !status.isEmpty ? (status=="Unavailable" ? "Retry":status) : s.bars.isEmpty ? "Add magnet" : "\(s.bars.count) magnet" + (s.bars.count==1 ? "":"s")
        let stack = wide ? AnyLayout(HStackLayout(spacing:0)):AnyLayout(VStackLayout(spacing:0))
        stack {
            Paper(sheet:s,tile:true,previewing:c.isPreview,hovered:c.isHovered && !c.isPopupOpen && !c.isPressed)
                .clipShape(RoundedRectangle(cornerRadius:3))
                .padding(2)
            if wide && c.size.width<219 {
                VStack(spacing:0) {
                    if !status.isEmpty {
                        Text(caption).minimumScaleFactor(0.86)
                    } else if s.bars.isEmpty {
                        Text("Add")
                        if large { Text("magnet") }
                    } else {
                        Text(String(s.bars.count)).font(.system(size:large ? 18:13,weight:.bold,design:.serif))
                        Text(s.bars.count==1 ? "magnet":"magnets").fixedSize()
                    }
                }.font(.system(size:10,weight:.semibold))
                    .foregroundStyle(Color(red:1,green:0.94,blue:0.8))
                    .frame(width:large ? 44:47).padding(.trailing,2)
            } else if wide || c.size.height>=39 || s.bars.isEmpty {
                VStack(spacing:1) {
                    if large {
                        Text("Iron Filings").font(.system(size:wide && c.size.width>295 ? 15:11,weight:.bold,design:.serif))
                    }
                    if wide || !large || c.size.height>=78 || s.bars.isEmpty {
                        Text(c.size.width<64 && s.bars.isEmpty ? (status.isEmpty ? "Add" : status=="Loading" ? "Wait":"Retry") : caption).font(.system(size:wide && c.size.width>295 ? 13:10,weight:.semibold))
                    }
                }.foregroundStyle(Color(red:1,green:0.94,blue:0.8)).fixedSize().padding(wide ? .horizontal:.bottom,wide ? 4:3)
            }
        }
        .background(MaterialSurface(wood:true).overlay(brown.opacity(0.44)))
        .clipShape(RoundedRectangle(cornerRadius:6))
        .overlay(RoundedRectangle(cornerRadius:6).strokeBorder(c.isPressed ? .yellow:c.isPopupOpen ? .orange:c.isHovered ? .white:.clear,lineWidth:2))
        .tileValue("Iron Filings, "+caption)
    }
}

struct Wheel:NSViewRepresentable {
    var drag:(CGPoint,CGPoint,Bool)->Void
    var action:(CGPoint,Double)->Void
    class Receiver:NSView {
        var action:((CGPoint,Double)->Void)?
        var drag:((CGPoint,CGPoint,Bool)->Void)?
        var start=CGPoint.zero
        override func mouseDown(with event:NSEvent) {
            start=convert(event.locationInWindow,from:nil)
            drag?(start,start,false)
        }
        override func mouseDragged(with event:NSEvent) {
            drag?(start,convert(event.locationInWindow,from:nil),false)
        }
        override func mouseUp(with event:NSEvent) {
            drag?(start,convert(event.locationInWindow,from:nil),true)
        }
        override var isFlipped:Bool { true }
        override func scrollWheel(with event:NSEvent) {
            guard event.momentumPhase.isEmpty else { return }
            let d=abs(event.scrollingDeltaY)>=abs(event.scrollingDeltaX) ? event.scrollingDeltaY:event.scrollingDeltaX
            action?(convert(event.locationInWindow,from:nil),d*(event.hasPreciseScrollingDeltas ? 0.013:0.16))
        }
    }
    func makeNSView(context:Context)->Receiver { Receiver() }
    func updateNSView(_ view:Receiver,context:Context) { view.action=action; view.drag=drag }
}
struct KeyStyle:ButtonStyle {
    var active:Bool
    func makeBody(configuration:Configuration)->some View {
        configuration.label.font(.system(size:13,weight:.bold,design:.rounded))
            .foregroundStyle(active ? Color.white:brown).padding(.horizontal,13).frame(height:32)
            .background {
                RoundedRectangle(cornerRadius:7).fill(LinearGradient(colors:active ? [Color(red:0.87,green:0.25,blue:0.15),Color(red:0.57,green:0.07,blue:0.04)]:[Color.white,Color(red:0.86,green:0.74,blue:0.55)],startPoint:.top,endPoint:.bottom))
                    .shadow(color:.black.opacity(0.55),radius:2,y:2)
            }.opacity(configuration.isPressed ? 0.72:1)
    }
}
struct Bench:View {
    let c:PopupContext
    @ObservedObject var model=Experiment.shared
    @State var origin:Bar?
    @Environment(\.accessibilityReduceMotion) var reduce
    var body:some View {
        let (s,status)=c.isPreview ? preview(c.previewState,c.previewExample):(model.sheet,model.state)
        VStack(spacing:0) {
            HStack {
                Text("Iron Filings").font(.system(size:24,weight:.bold,design:.serif))
                Spacer()
                Text(status.isEmpty ? (s.bars.isEmpty ? "No magnets":"\(s.bars.count) of 4 magnets"):status)
                    .font(.system(size:14,weight:.semibold))
            }.frame(height:55)
            Paper(sheet:s,selection:s.bars.isEmpty ? nil:model.selected,previewing:c.isPreview)
                .frame(width:560,height:354)
                .overlay {
                    Wheel(drag: { start,p,ended in
                        let dx=p.x-start.x, dy=p.y-start.y
                        if origin == nil, let i=s.bars.lastIndex(where:{$0.contains(start)}) {
                            model.selected=i
                            origin=s.bars[i]
                        }
                        if let b=origin {
                            model.change(reduce:reduce) { sheet in
                                if sheet.bars.indices.contains(model.selected) {
                                    sheet.bars[model.selected].move(b.x+dx,b.y+dy)
                                }
                            }
                        } else if ended && hypot(dx,dy)<5 {
                            model.change(reduce:reduce) { $0.seed=($0.seed+1)%1000000 }
                        }
                        if ended { origin=nil }
                    }) { p,d in
                        guard let i=s.bars.lastIndex(where:{$0.contains(p)}) else { return }
                        model.selected=i
                        model.change(reduce:reduce) { if $0.bars.indices.contains(i) { $0.bars[i].rotate(d) } }
                    }
                }
                .overlay {
                    if s.bars.isEmpty {
                        Text(status=="Unavailable" ? "Couldn’t read the saved sheet" : status=="Loading" ? "Opening the sheet" : "Add a magnet to align the filings")
                            .font(.system(size:18,weight:.semibold,design:.serif)).foregroundStyle(brown)
                            .padding(14).background(MaterialSurface()).shadow(color:.black.opacity(0.25),radius:4,y:2)
                            .allowsHitTesting(false)
                    }
                }
                .shadow(color:.black.opacity(0.52),radius:5,y:3)
            HStack(spacing:10) {
                if status.isEmpty || status=="Unsaved" {
                    if s.bars.count<4 {
                        Button("+ Add magnet") { model.change(reduce:reduce){$0.add()}; model.selected=max(0,model.sheet.bars.count-1); model.undo=nil }.buttonStyle(KeyStyle(active:true))
                    }
                    if !s.bars.isEmpty {
                        Button(s.lines ? "Hide lines":"Show lines") { model.change(reduce:reduce){$0.lines.toggle()} }
                        Button("Remove") {
                            guard s.bars.indices.contains(model.selected) else { return }
                            model.undo=s.bars[model.selected]
                            model.change(reduce:reduce){$0.remove(model.selected)}
                            model.selected=max(0,model.sheet.bars.count-1)
                        }
                    }
                    if let old=model.undo {
                        Button("Undo removal") {
                            model.change(reduce:reduce){$0.bars.append(old)}; model.selected=model.sheet.bars.count-1; model.undo=nil
                        }
                    }
                    if status=="Unsaved" { Button("Retry save"){model.save()} }
                } else if status=="Unavailable" {
                    Button("Retry"){Task { await model.load() }}
                }
            }.buttonStyle(KeyStyle(active:false)).frame(height:46)
            Text(status=="Unavailable" ? "Your saved sheet hasn’t been changed" : status=="Loading" ? "Reading the saved arrangement" : s.bars.isEmpty ? "Tap the paper to resprinkle" : "Drag to move   ·   Scroll over a magnet to rotate   ·   Tap the paper to resprinkle")
                .font(.system(size:13,weight:.medium)).frame(height:17)
            Spacer(minLength:0)
        }.padding(.horizontal,20).foregroundStyle(Color(red:1,green:0.95,blue:0.84))
            .background(MaterialSurface(wood:true))
    }
}
