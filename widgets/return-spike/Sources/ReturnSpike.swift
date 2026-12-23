import SwiftUI
import DockMagicKit

let ink = Color(red:0.12,green:0.18,blue:0.17)
let paper = Color(red:1,green:0.953,blue:0.817)
let red = Color(red:0.72,green:0.19,blue:0.095)
let gold = Color(red:1,green:0.76,blue:0.36)
let pine = Color(red:0.035,green:0.205,blue:0.19)
let brass = LinearGradient(colors:[Color.brown,gold,.white,gold,.brown,ink,gold],startPoint:.leading,endPoint:.trailing)
struct Ticket:Shape {
    func path(in r:CGRect)->Path {
        var p = Path()
        let n = max(3,Int(r.width/7))
        let dx = r.width/CGFloat(n)
        p.move(to:.zero)
        p.addLine(to:CGPoint(x:r.width,y:0))
        for i in (0..<n).reversed(){
            let x = CGFloat(i)*dx
            p.addLine(to:CGPoint(x:x+dx,y:r.height))
            p.addLine(to:CGPoint(x:x+dx/2,y:r.height-3))
        }
        p.addLine(to:CGPoint(x:0,y:r.height))
        p.closeSubpath()
        return p
    }
}
struct Spike:View {
    let count:Int
    var lift = false
    var urgent = false
    var event = SlipMotion()
    @Environment(\.accessibilityReduceMotion) var reduce
    var body:some View {
        GeometryReader { g in
            let w = g.size.width, h = g.size.height
            let big = h > 135
            let limit = big ? 7 : 4
            let n = min(limit,count)
            let step = h * (big ? 0.038 : 0.046)
            let y = h*0.63 - CGFloat(max(0,n-1))*step
            ZStack {
                Ellipse().fill(brass).frame(width:w*0.8,height:h*0.23).position(x:w/2,y:h*0.845)
                Ellipse().fill(LinearGradient(colors:[gold,.brown,ink],startPoint:.top,endPoint:.bottom)).overlay(Ellipse().strokeBorder(gold,lineWidth:big ? 3:1)).frame(width:w*0.8,height:h*0.21).position(x:w/2,y:h*0.8)
                RoundedRectangle(cornerRadius:w*0.05).fill(brass).frame(width:w*0.21,height:h*0.22).position(x:w/2,y:h*0.68)
                ForEach(0..<n,id:\.self){ i in
                    let top = i == n-1
                    Ticket().fill(LinearGradient(colors:[top ? .white:paper,paper,top ? paper:gold],startPoint:.topLeading,endPoint:.bottomTrailing))
                        .overlay {
                            if top {
                                VStack(spacing:h*0.025){
                                    Rectangle().fill(urgent ? red:pine).frame(height:max(2,h*0.036))
                                    Spacer()
                                    if h > 78 {
                                        HStack(spacing:2){
                                            ForEach(0..<(big ? 24:16),id:\.self){ j in
                                                Rectangle().fill(ink).frame(width:j%3 == 0 ? 3:1)
                                            }
                                        }.frame(height:big ? 14:9)
                                    } else {Rectangle().fill(ink.opacity(0.7)).frame(height:1)}
                                }.padding(.horizontal,w*0.1).padding(.vertical,h*0.047)
                            }
                        }
                        .frame(width:w*0.82,height:h*0.36)
                        .shadow(color:.black.opacity(0.48),radius:big ? 2:0.6,y:big ? 3:1)
                        .rotationEffect(.degrees(top ? -6 : i%2 == 0 ? 10 : -12))
                        .position(x:w/2,y:h*0.63-CGFloat(i)*step)
                }
                if n > 0 {
                    Ellipse().fill(ink).frame(width:w*0.18,height:h*0.06).position(x:w/2,y:y)
                }
                FlyingSlip(event:event,landing:y/max(1,h))
                Path { p in
                    let r = max(1.6,w*0.045)
                    p.move(to:CGPoint(x:w/2,y:h*0.025))
                    p.addLine(to:CGPoint(x:w/2+r,y:h*0.21))
                    p.addLine(to:CGPoint(x:w/2+r,y:n == 0 ? h*0.72:y))
                    p.addLine(to:CGPoint(x:w/2-r,y:n == 0 ? h*0.72:y))
                    p.addLine(to:CGPoint(x:w/2-r,y:h*0.21))
                    p.closeSubpath()
                }.fill(brass)
                if count > limit {
                    Text("+\(count-limit)").font(.system(size:big ? 16:10,weight:.bold)).foregroundStyle(ink).padding(.horizontal,2).background(gold,in:Capsule()).position(x:w*0.55,y:h*0.81)
                }
            }
            .rotationEffect(.degrees(lift && !reduce ? -16:0),anchor:.center)
            .animation(reduce ? nil:.easeInOut(duration:0.28),value:lift)
        }.aspectRatio(0.85,contentMode:.fit)
    }
}
struct ReturnSpike:DockWidget {
    let id = "return-spike", name = "Return Spike", symbol = "receipt"
    var tileWidth:TileWidth {.extraWide}
    var tileChrome:TileChrome {.fullBleed}
    var handlesGlyphTier:Bool {true}
    var popupSizing:PopupSizing {
        let s = CGSize(width:560,height:526)
        return PopupSizing(preferred:s,min:s,max:s)
    }
    var previewStates:[PreviewState] {[.empty,.loading,.failed]}
    var previewExamples:[String] {["New slip"]}
    func tile(_ c:TileContext)->some View {Face(c:c)}
    func popup(_ c:PopupContext)->some View {Counter(c:c)}
}
func state(_ preview:Bool,_ p:PreviewState?,_ live:String)->String {
    preview ? (p == .failed ? "Read error" : p == .loading ? "Loading":"") : live
}
struct Face:View {
    let c:TileContext
    @ObservedObject var m = Store.shared
    var body:some View {
        let b = c.isPreview ? (c.previewState == .empty ? Book():Book.demo(m.now)):m.book
        let rows = b.sorted(m.now).filter{$0.next(m.now) != nil}
        let first = rows.first
        let due = first?.next(m.now)
        let status = state(c.isPreview,c.previewState,m.status)
        let valid = status.isEmpty && due != nil
        let label = status.isEmpty ? (b.slips.isEmpty ? "Add slip":"All clear"):status
        let h = c.size.height, w = c.size.width
        let side = c.edge != .bottom
        let full = c.tier == .full
        let value = valid ? due?.left(m.now) ?? "" : label
        let item = valid ? first?.item ?? "" : "Returns"
        let soon = valid && due?.urgent(m.now) == true
        let pic = Group {
            if full && !side {
                Spike(count:valid ? rows.count:0,lift:c.isHovered,urgent:soon,event:m.motion)
            } else {
                LittleSpike(count:valid ? rows.count:0,urgent:soon,event:m.motion,lift:c.isHovered)
            }
        }
        let tiny = side && w < 42
        let title = Text(tiny && !valid ? "Slips":item).fontWidth(side && !full ? .compressed:.standard).tracking(tiny ? -0.4:0).font(.system(size:full ? min(19,h*0.225):10,weight:.semibold)).foregroundStyle(paper).minimumScaleFactor(0.86)
        let number = Text(tiny && !valid ? (status == "Read error" ? "Retry":label):value).fontWidth(side && !full ? .compressed:.standard).font(.system(size:valid ? (full ? min(32,h*0.36):max(11,h*0.34)):full ? 14:10,weight:.heavy,design:tiny ? .default:.rounded)).foregroundStyle(gold).minimumScaleFactor(0.7)
        Group {
            if side && !full {
                HStack(spacing:1){
                    pic.frame(width:tiny ? 9.5:w*0.30,height:h*0.88)
                    VStack(spacing:0){
                        title.frame(height:tiny ? 10:nil)
                        number.tracking(tiny ? -0.55:0).frame(height:tiny ? 11:nil)
                    }.frame(maxWidth:.infinity)
                }
            } else if side {
                VStack(spacing:0){
                    HStack(spacing:1){
                        pic.frame(width:w*0.32,height:h*0.41)
                        Text(valid ? due?.kind ?? "":"Returns").font(.system(size:10,weight:.bold)).minimumScaleFactor(0.85)
                    }
                    title
                    number
                }
            } else {
                HStack(spacing:full ? 6:2){
                    pic.frame(width:min(w*0.33,h*0.78),height:h*0.91)
                    VStack(alignment:.leading,spacing:0){
                        if full && valid {Text((due?.kind ?? "").uppercased()).tracking(1.5).font(.system(size:10,weight:.bold))}
                        title
                        number
                        if w > 225, valid, let due {Text(stamp(due.date)).font(.system(size:14,weight:.medium,design:.monospaced))}
                    }.frame(maxWidth:.infinity,alignment:.leading)
                }
            }
        }.lineLimit(1).foregroundStyle(paper).padding(.horizontal,side ? (w < 40 ? 1:3):5)
        .frame(width:w,height:h)
        .background(pine.gradient,in:RoundedRectangle(cornerRadius:min(12,h*0.22)))
        .overlay(RoundedRectangle(cornerRadius:min(12,h*0.22)).strokeBorder(c.isPopupOpen ? AnyShapeStyle(brass):AnyShapeStyle(c.isHovered ? gold:paper.opacity(0.25)),lineWidth:c.isPopupOpen ? 2.5:c.isHovered ? 2:1))
        .scaleEffect(c.isPressed ? 0.92:1)
        .tileValue("\(item) \(valid ? due?.kind ?? "" : "") \(value)")
        .onAppear{if !c.isPreview {m.tick()}}
    }
}
