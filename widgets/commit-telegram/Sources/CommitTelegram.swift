import DockMagicKit
import SwiftUI

struct CommitTelegram: DockWidget {
    let id = "commit-telegram"
    let name = "Commit Telegram"
    let symbol = "envelope"
    var tileWidth: TileWidth { .extraWide }
    var tileChrome: TileChrome { .fullBleed }
    var handlesGlyphTier: Bool { true }
    var previewStates:[PreviewState] { [.empty,.loading,.failed] }
    var popupSizing: PopupSizing {
        let s = CGSize(width:620,height:640)
        return PopupSizing(preferred:s,min:s,max:s)
    }
    func tile(_ c:TileContext) -> some View { TelegramTile(c:c) }
    func popup(_ c:PopupContext) -> some View { Desk(c:c) }
}

let ink = Color(red:0.09,green:0.19,blue:0.19)
let redInk = Color(red:0.68,green:0.17,blue:0.09)
let cream = Color(red:1,green:0.94,blue:0.76)
let enamel = Color(red:0.08,green:0.31,blue:0.31)
let brass = Color(red:0.92,green:0.65,blue:0.31)
let paper = LinearGradient(colors:[Color(red:0.84,green:0.73,blue:0.52),cream,Color(red:1,green:0.97,blue:0.85),cream],startPoint:.top,endPoint:.bottom)

struct TearEdge: Shape {
    func path(in r:CGRect) -> Path {
        var p = Path()
        p.move(to:.zero)
        p.addLine(to:CGPoint(x:r.width,y:0))
        let n = max(1,Int(r.width/6))
        let tooth:CGFloat = r.height < 38 ? 1.6:3
        for i in (0...n*2).reversed() {
            p.addLine(to:CGPoint(x:r.width*CGFloat(i)/CGFloat(n*2),y:r.height-(i%2==0 ? 0:tooth)))
        }
        p.closeSubpath()
        return p
    }
}
struct Wings: View {
    var body:some View {
        HStack(spacing:2) {
            bars
            Image(systemName:"bolt.fill").resizable().scaledToFit().layoutPriority(1)
            bars.scaleEffect(x:-1,y:1)
        }.foregroundStyle(redInk)
    }
    var bars: some View {
        VStack(alignment:.trailing,spacing:2) {
            Rectangle()
            Rectangle().padding(.leading,4)
            Rectangle().padding(.leading,8)
        }.padding(.vertical,3)
    }
}
struct Roller: View {
    var body: some View {
        HStack(spacing:0) {
            collar
            Rectangle().fill(LinearGradient(colors:[.black, .gray,ink,.black],startPoint:.top,endPoint:.bottom))
            collar
        }.clipShape(Capsule())
    }
    var collar:some View {
        Rectangle().fill(LinearGradient(colors:[brass,cream,brass,.brown],startPoint:.top,endPoint:.bottom)).frame(width:9)
    }
}
struct Perforations: Shape {
    var advance: CGFloat
    var pitch: CGFloat
    var animatableData: CGFloat {
        get { advance }
        set { advance = newValue }
    }
    func path(in r:CGRect) -> Path {
        var p = Path()
        let d = min(4, pitch * 0.36)
        // Index from the moving bottom edge so both margins track the stock.
        let phase = advance.truncatingRemainder(dividingBy:3)
        for i in 0...Int(r.height/pitch)+4 {
            let y = r.height - 4 - (CGFloat(i) - phase)*pitch
            guard y >= 0 && y+d <= r.height-3 else { continue }
            for x in [1.0, r.width-d-1] {
                p.addEllipse(in:CGRect(x:x,y:y,width:d,height:d))
                if i.isMultiple(of:3) {
                    p.addRect(CGRect(x:x,y:y+d+0.6,width:d,height:1))
                }
            }
        }
        return p
    }
}

struct TornTop:Shape {
    let seam:CGFloat
    let depth:CGFloat
    func path(in r:CGRect) -> Path {
        var p = Path()
        let n = max(1,Int(r.width/7))
        p.move(to:CGPoint(x:0,y:seam))
        for i in 1...2*n {
            p.addLine(to:CGPoint(x:r.width*CGFloat(i)/CGFloat(2*n),y:seam+(i.isMultiple(of:2) ? 0:depth)))
        }
        p.addLine(to:CGPoint(x:r.width,y:r.height))
        p.addLine(to:CGPoint(x:0,y:r.height))
        p.closeSubpath()
        return p
    }
}
struct Snap:AnimatableModifier {
    var progress:CGFloat
    let seam:CGFloat
    let travel:CGFloat
    let popup:Bool
    var animatableData:CGFloat {
        get { progress }
        set { progress = newValue }
    }
    func body(content:Content) -> some View {
        let snap = min(1,progress*5)
        let fall = max(0,(progress-0.29)/0.71)
        let distance = max(6,travel*0.14)
        return content
            .clipShape(TornTop(seam:progress > 0 ? seam:0,depth:snap*(popup ? 5:2.5)))
            .rotationEffect(.degrees(Double(snap*(popup ? 2.5:5)+fall*3)),anchor:.top)
            .offset(x:distance*snap*0.3,y:distance*snap+travel*fall*fall*1.3)
            .opacity(Double(1-fall*fall))
    }
}
struct Feed: ViewModifier {
    let draft:Letter
    let tears:Int
    let travel:CGFloat
    let inset:CGFloat
    let seam:CGFloat
    var popup = false
    var overflow:CGFloat = 0
    @Environment(\.accessibilityReduceMotion) var reduced
    @State private var notch:CGFloat = 0
    var transition:AnyTransition {
        if reduced { return .identity }
        return .asymmetric(
            insertion:.move(edge:.top).animation(.easeOut(duration:0.28).delay(0.32)),
            removal:.modifier(active:Snap(progress:1,seam:seam,travel:travel,popup:popup),
                              identity:Snap(progress:0,seam:seam,travel:travel,popup:popup))
                .animation(.linear(duration:0.58)))
    }
    func body(content:Content) -> some View {
        let pitch = popup ? 11 : max(5,min(10,travel*0.14))
        ZStack(alignment:.top) {
            Rectangle().fill(paper).frame(height:seam).padding(.horizontal,inset)
            content.background {
                ZStack(alignment:.top) {
                    TearEdge().fill(paper)
                    Perforations(advance:popup ? overflow/pitch : notch,pitch:pitch)
                        .fill(ink.opacity(0.55))
                    GeometryReader { proxy in
                    Path { path in
                        path.move(to:CGPoint(x:1,y:1))
                        path.addLine(to:CGPoint(x:proxy.size.width-1,y:1))
                    }.stroke(ink.opacity(0.52),style:StrokeStyle(lineWidth:popup ? 1.5:1,dash:popup ? [5,4]:[2,2]))
                        }.frame(height:2).padding(.top,seam)
                }.padding(.horizontal,inset)
            }
            .id(tears)
            .transition(transition)
        }
        .animation(reduced ? nil : .linear(duration:0.58),value:tears)
        .onChange(of:draft) { previous,current in
            guard !popup, !reduced, current != Letter(), current.message.count > previous.message.count else { return }
            withAnimation(.linear(duration:0.15)) { notch += 1 }
        }
    }
}
let example = Letter(kind:"feat",scope:"search",summary:"add filters for archived issues",body:"Keep active issues in the default view. Show archived results only when the filter is selected.",breaking:"Use status instead of the archive flag.")
func face(_ state:PreviewState?,_ preview:Bool,_ model:Office) -> Office.Status {
    if !preview { return model.status }
    if state == .failed { return .failed }
    return state == .loading ? .loading : .ready
}
struct TelegramTile:View {
    let c:TileContext
    @ObservedObject var model = Office.shared
    var body:some View {
        let w = c.size.width, h = c.size.height
        let wide = w > h*1.65
        let tiny = h < 37
        let status = face(c.previewState,c.isPreview,model)
        let count = c.isPreview ? (c.previewState == .empty ? 0:7) : model.book.week(model.now)
        let draft = c.isPreview ? Letter() : model.book.draft
        let label = status == .loading ? "Loading" : status != .ready ? "Retry" : count == 0 ? "Write" : "\(count)"
        let valid = count > 0 && status == .ready
        let title = valid ? (count == 1 ? "commit":"commits") : "Commit"
        let detail = status == .loading ? "Loading" : status != .ready ? "Check storage" : valid ? "this week" : "Telegram"
        let rail = min(10,h*0.13)
        ZStack(alignment:.top) {
            RoundedRectangle(cornerRadius:9).fill((c.isPressed ? ink : c.isHovered ? enamel.opacity(0.88) : enamel).gradient)
                .overlay(RoundedRectangle(cornerRadius:9).strokeBorder(c.isPopupOpen ? brass : .white.opacity(0.3),lineWidth:c.isPopupOpen ? 2:1))
            ZStack(alignment:.top) {
            if wide && h >= 80 && valid {
                HStack(spacing:5) {
                    ForEach(0..<min(count,9),id:\.self) { _ in
                        Circle().fill(redInk.gradient).frame(width:6,height:6)
                    }
                    if count > 9 { Text("+\(count-9)").font(.system(size:10,weight:.bold)).foregroundStyle(ink) }
                }.padding(.top,h*0.81)
            }
            Group {
                if status == .ready && !valid {
                    Text("Write").font(.system(size:max(10,h*0.25),weight:.medium,design:.serif))
                } else if w < 44 {
                    HStack(spacing:1) {
                        if valid {
                            ZStack {
                                Capsule().frame(width:11,height:2)
                                Circle().fill(cream).frame(width:7,height:7).overlay(Circle().strokeBorder(ink,lineWidth:2))
                            }
                        }
                        Text(valid ? label : status == .ready ? "Write" : status == .loading ? "Wait" : "Retry")
                            .font(.system(size:valid ? 13:10,weight:.heavy)).foregroundStyle(redInk)
                    }.padding(.horizontal,4)
                } else if wide {
                    HStack(spacing:w*0.04) {
                        if h >= 38 && count < 100 && status == .ready { Wings().frame(width:w*0.21,height:h*0.34) }
                        Text(valid ? label : "").font(.system(size:h*(valid ? 0.53:0.29),weight:.heavy,design:.serif)).foregroundStyle(redInk)
                        VStack(alignment:.leading,spacing:0) {
                            Text(title).bold()
                            Text(detail)
                        }.font(.system(size:max(10,h*0.19),design:.monospaced))
                    }.padding(.horizontal,10)
                } else {
                    VStack(spacing:0) {
                        if valid {
                            Text(label).font(.system(size:tiny ? 15:h*0.47,weight:.heavy,design:.rounded))
                                .foregroundStyle(redInk).fixedSize(horizontal:false,vertical:true)
                                .frame(height:tiny ? 13:h*0.46).offset(y:1)
                            Text(title).font(.system(size:max(10,h*0.16),weight:.bold)).fontWidth(.condensed)
                                .frame(height:tiny ? 10:13).offset(y:tiny ? -0.5:0)
                            if h >= 62 { Text(detail).font(.system(size:10)).frame(height:11).offset(y:-1) }
                        } else {
                            Text(label).font(.system(size:max(10,h*0.2),weight:.bold))
                            if !tiny { Text("Commit").font(.system(size:10)) }
                        }
                    }.padding(.horizontal,5)
                }
            }.foregroundStyle(ink).lineLimit(1).minimumScaleFactor(0.65)
                .frame(width:w,height:h-rail-3).padding(.top,rail)
            }.frame(width:w,height:h-1).modifier(Feed(draft:draft,tears:model.tears,travel:h,inset:wide ? 7:2,seam:rail+(h < 40 ? 1:3)))
            Roller().frame(height:rail).padding(.horizontal,4).padding(.top,h < 40 ? 1:2)
        }.frame(width:w,height:h).clipShape(RoundedRectangle(cornerRadius:9))
        .brightness(c.isPressed ? -0.15 : c.isHovered ? 0.07:0)
        .tileValue(valid ? "\(count) commits this week" : "Commit Telegram, " + label)
    }
}
