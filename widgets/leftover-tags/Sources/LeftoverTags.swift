import DockMagicKit
import SwiftUI
import AppKit

struct LeftoverTags: DockWidget {
    let id="leftover-tags"
    let name="Leftover Tags"
    let symbol="refrigerator"
    var tileWidth:TileWidth{.extraWide}
    var tileChrome:TileChrome{.fullBleed}
    var handlesGlyphTier:Bool{true}
    var previewStates:[PreviewState]{[.empty,.loading,.failed]}
    var previewExamples:[String]{["Today","Past due"]}
    var popupSizing:PopupSizing {
        let size=CGSize(width:424,height:546)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    func tile(_ c:TileContext)->some View { Face(c:c,m:c.isPreview ? Fridge(preview:c.previewState,example:true,scenario:c.previewExample):.shared) }
    func popup(_ c:PopupContext)->some View { Door(m:c.isPreview ? Fridge(preview:c.previewState,example:true,scenario:c.previewExample):.shared) }
}
let ink=Color(red:0.09,green:0.17,blue:0.2)
let cream=Color(red:1,green:0.94,blue:0.74)
let mint=Color(red:0.56,green:0.94,blue:0.83)
let chill=LinearGradient(colors:[ink,Color(red:0.22,green:0.38,blue:0.43),ink],startPoint:.topLeading,endPoint:.bottomTrailing)
func pen(_ n:CGFloat)->Font{.custom("MarkerFelt-Wide",size:n)}
struct Tape:Shape {
    func path(in r:CGRect)->Path {
        var p=Path()
        p.move(to:.zero)
        let count = max(9, Int(r.height / 1.1))
        let depth = min(5, r.width * 0.045)
        for j in 0...count {
            let tear = abs(sin(Double(j*17)) * cos(Double(j)*0.29))
            p.addLine(to:CGPoint(x:r.width-depth*tear,y:r.height*CGFloat(j)/CGFloat(count)))
        }
        for j in (0...count).reversed() {
            let tear = abs(sin(Double(j*23+5)) * cos(Double(j)*0.39))
            p.addLine(to:CGPoint(x:depth*tear,y:r.height*CGFloat(j)/CGFloat(count)))
        }
        p.closeSubpath()
        return p
    }
}
struct MaskingTape:View {
    var body: some View {
        LinearGradient(colors:[Color(red:0.89,green:0.79,blue:0.59),
                               Color(red:1,green:0.94,blue:0.79),
                               Color(red:0.95,green:0.86,blue:0.68)],
                       startPoint:.topLeading,endPoint:.bottomTrailing)
        .opacity(0.91)
        .overlay {
            Canvas { ctx, size in
                var light = Path(), dark = Path()
                for i in 0..<Int(size.width*2) {
                    let x = CGFloat(i)*0.5
                    let y = abs(sin(x*13.17))*size.height
                    let length = 2 + abs(cos(x*3.8))*size.height*0.17
                    var ridge = Path()
                    ridge.move(to:CGPoint(x:x,y:y-length))
                    ridge.addQuadCurve(to:CGPoint(x:x+0.4,y:y+length),
                                       control:CGPoint(x:x+sin(x*3),y:y))
                    if i%3==0 {dark.addPath(ridge)} else {light.addPath(ridge)}
                }
                ctx.stroke(light,with:.color(.white.opacity(0.19)),lineWidth:0.55)
                ctx.stroke(dark,with:.color(.brown.opacity(0.13)),lineWidth:0.55)
            }
        }
        .clipShape(Tape())
        .shadow(color:.black.opacity(0.18),radius:0.6,y:0.8)
    }
}
struct Tub<Content:View>:View {
    var kind:Int
    var compact = false
    var onDock = false
    @ViewBuilder var content:()->Content
    var body:some View {
        GeometryReader { g in
            let w=g.size.width,h=g.size.height
            let lid=h*(compact ? 0.115:0.15)
            let shape=RoundedRectangle(cornerRadius:min(h*0.2,w*0.12))
            let food=[Color(red:0.85,green:0.29,blue:0.09),Color(red:0.36,green:0.55,blue:0.17),Color.orange]
            ZStack(alignment:.top){
                shape.fill(.cyan.opacity(0.16))
                    .overlay(alignment:.bottom){
                        if kind>=0 {
                            Rectangle().fill(food[kind%3].gradient).frame(height:h*0.72)
                                .overlay {
                                    Canvas { ctx,s in
                                        for i in 0..<Int(w/3) {
                                            let x=CGFloat(i*53).truncatingRemainder(dividingBy:max(1,w))
                                            let y=CGFloat(i*17%43)/43*s.height
                                            ctx.fill(Path(ellipseIn:CGRect(x:x,y:y,width:h*0.09,height:h*0.055)),with:.color(i%3==0 ? ink.opacity(0.36):cream.opacity(0.52)))
                                        }
                                    }
                                }
                        }
                    }
                    .overlay(LinearGradient(colors:[.white.opacity(0.58),.clear,.white.opacity(0.35),.clear,.clear,.white.opacity(0.45),.clear],startPoint:.leading,endPoint:.trailing))
                    .clipShape(shape).overlay(shape.strokeBorder(.white.opacity(0.75),lineWidth:1.4))
                    .padding(.horizontal,w*0.025).padding(.top,lid*0.45).padding(.bottom,h*0.06)
                ForEach([0.048,0.952],id:\.self){x in
                    Capsule().fill(.white.opacity(0.76)).frame(width:max(1,w*0.009),height:h*0.32).position(x:w*x,y:h*0.44)
                }
                if !onDock { Capsule().fill(mint.opacity(0.72)).frame(height:h*0.05).frame(maxHeight:.infinity,alignment:.bottom) }
                RoundedRectangle(cornerRadius:lid*0.36).fill(LinearGradient(colors:[.white,mint,.teal,ink],startPoint:.top,endPoint:.bottom)).frame(height:lid)
                ForEach([0.17,0.83],id:\.self){x in
                    RoundedRectangle(cornerRadius:2).fill(mint.gradient).frame(width:w*0.105,height:lid*0.88).position(x:w*x,y:lid*0.94)
                }
                content().foregroundStyle(ink)
                    .frame(width:w*(compact ? 0.87:0.84),height:h*(compact ? 0.76:0.65))
                    .background(MaskingTape())
                    .rotationEffect(.degrees(-0.85)).offset(y:h*(compact ? 0.15:0.21))
            }
        }
    }
}
struct Face:View {
    let c:TileContext
    @ObservedObject var m:Fridge
    @Environment(\.accessibilityReduceMotion) var reduce
    var body:some View {
        let h=c.size.height,w=c.size.width
        let dish=m.shelf.dishes.first
        let layers = c.tier == .full ? (w>h*1.6 ? 3:2):1
        let visible = Array(m.shelf.dishes.prefix(layers))
        let depth = CGFloat(max(0,visible.count-1))
        let step = layers == 3 ? 0.065:0.07
        let width = w*(1-depth*step)
        let height = h*(1-depth*0.058)
        ZStack(alignment:.bottomLeading) {
            Capsule().fill(mint.opacity(0.72)).frame(width:w,height:h*0.05)
            if visible.isEmpty {
                box(nil,width:w,height:h)
            }
            ForEach(visible) { item in
                let position = CGFloat(visible.firstIndex(where:{$0.id == item.id}) ?? 0)
                box(item,width:width,height:height,rear:position>0)
                    .scaleEffect(1-position*0.045,anchor:.topTrailing)
                    .offset(x:w*step*position,y:-h*0.058*position)
                    .zIndex(3-Double(position))
                    .transition(reduce ? .identity:.asymmetric(insertion:.scale(scale:0.75).combined(with:.opacity),removal:.move(edge:.trailing).combined(with:.opacity)))
            }
        }.frame(width:w,height:h,alignment:.bottomLeading).clipped()
        .animation(reduce ? nil:.easeInOut(duration:0.38),value:dish?.id)
        .brightness(c.isHovered ? 0.1:0).scaleEffect(c.isPressed ? 0.88:1)
        .overlay(RoundedRectangle(cornerRadius:8).strokeBorder(mint,lineWidth:c.isPopupOpen ? 2:0))
    }

    func box(_ dish:Dish?,width w:CGFloat,height h:CGFloat,rear:Bool=false)->some View {
        let compact = c.tier == .compact
        let glyph = c.tier == .glyph
        let status = m.phase == .loading ? "Chilling" : m.phase == .failed ? "Retry" : m.phase == .unsaved ? "Unsaved":"Empty"
        let title = dish?.label(m.today) ?? status
        let urgent = (dish?.left(m.today) ?? 1) <= 0
        let side = w < h*1.5
        let nameSize = compact ? max(10,h*0.23):max(11.5,min(22,h*(side ? 0.19:0.225)))
        let nameScale:CGFloat = side ? 0.85:1
        let valueSize = max(11,h*(glyph ? 0.44:compact ? 0.36:0.32))
        let available = w*(compact ? 0.8:0.76)
        let name = dish?.name ?? "Leftovers"
        let valueWidth = max(available,markerWidth(title,valueSize))
        return Tub(kind:dish?.colorIndex ?? -1,compact:compact,onDock:true){
            if !rear {
                VStack(spacing:compact ? -1:0) {
                    if !glyph {
                        Text(shortName(name,nameSize,available/nameScale)).font(pen(nameSize)).lineLimit(1)
                            .fixedSize().scaleEffect(x:nameScale,y:1).frame(width:available)
                    }
                    Text(title).font(pen(valueSize)).lineLimit(1)
                        .foregroundStyle(urgent ? Color(red:0.68,green:0.08,blue:0.045):ink)
                        .frame(width:valueWidth)
                        .scaleEffect(x:available/valueWidth,y:1)
                        .frame(width:available)
                }.fixedSize()
            }
        }.frame(width:w,height:h)
    }
    func markerWidth(_ text:String,_ size:CGFloat)->CGFloat {
        let font = NSFont(name:"MarkerFelt-Wide",size:size) ?? NSFont.systemFont(ofSize:size)
        return ceil((text as NSString).size(withAttributes:[.font:font]).width)+1
    }
    func shortName(_ name:String,_ size:CGFloat,_ width:CGFloat)->String {
        if markerWidth(name,size)<=width {return name}
        var part = ""
        for letter in name {
            if markerWidth(part+String(letter)+"…",size)>width {break}
            part.append(letter)
        }
        return part.trimmingCharacters(in:.whitespaces)+"…"
    }
}
