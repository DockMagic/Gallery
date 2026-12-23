import SwiftUI
import DockMagicKit

let ink = Color(red:0.055, green:0.16, blue:0.17)
let paper = Color(red:1, green:0.93, blue:0.79)
let gold = Color(red:0.99, green:0.76, blue:0.43)
let mint = Color(red:0.5,green:0.89,blue:0.77)
struct FinishLine: DockWidget {
    let id = "finish-line"
    let name = "Finish Line"
    let symbol = "book.closed"
    var tileWidth: TileWidth { .extraWide }
    var tileChrome: TileChrome { .fullBleed }
    var handlesGlyphTier: Bool { true }
    var popupSizing: PopupSizing {
        let s = CGSize(width:440,height:608)
        return PopupSizing(preferred:s,min:s,max:s)
    }
    var previewStates:[PreviewState] { [.empty,.loading,.failed] }
    var previewExamples:[String] { ["Add book","Rest day","Done for today"] }
    func tile(_ c:TileContext) -> some View {
        Face(c:c)
    }
    func popup(_ c:PopupContext) -> some View {
        Reader(c:c)
    }
}
struct Silk: Shape {
    func path(in r:CGRect) -> Path {
        Path { p in
            p.move(to:.zero)
            p.addLine(to:CGPoint(x:r.width,y:0))
            p.addLine(to:CGPoint(x:r.width,y:r.height))
            p.addLine(to:CGPoint(x:r.midX,y:r.height*0.8))
            p.addLine(to:CGPoint(x:0,y:r.height))
            p.closeSubpath()
        }
    }
}
enum PageTexture {
    static func rows(_ height:CGFloat) -> Int {
        guard height.isFinite, height > 0 else { return 0 }
        return max(5,Int(min(96,height/1.4)))
    }
}

struct Leaves: View {
    var body: some View {
        Canvas { ctx, size in draw(&ctx,size) }
    }
    func draw(_ ctx: inout GraphicsContext,_ size: CGSize) {
            let w = size.width, h = size.height
            let rows = PageTexture.rows(h)
            guard rows > 0, w.isFinite, w > 0 else { return }
            let step = h/CGFloat(rows)
            for i in 0..<rows {
                let y = CGFloat(i)*step
                let jitter = CGFloat(i*7%11)*0.002
                let edge: CGFloat = w*(0.99 - 0.025*sin(CGFloat.pi*y/h) - jitter)
                let rect = CGRect(x:0,y:y,width:edge,height:step+0.3)
                let colors: [Color] = [Color.brown,gold,paper,paper,.white,paper,gold,.brown]
                ctx.fill(Path(rect),with:.linearGradient(Gradient(colors:colors),startPoint:CGPoint(x:0,y:y),endPoint:CGPoint(x:edge,y:y)))
                let length = edge * (0.68 + CGFloat(i*5%9)*0.04)
                ctx.fill(Path(CGRect(x:edge-length,y:y,width:length,height:0.5)),with:.color(.brown.opacity(0.25+Double(i%4)*0.13)))
            }
            ctx.fill(Path(CGRect(origin:.zero,size:size)),with:.linearGradient(Gradient(colors:[.black.opacity(0.4),.clear,.clear,.black.opacity(0.3)]),startPoint:.zero,endPoint:CGPoint(x:0,y:h)))
    }
}
struct Bookmark: View {
    var body: some View {
        Silk().fill(LinearGradient(colors:[.init(red:0.48,green:0.01,blue:0.05),.red,.init(red:1,green:0.48,blue:0.37),.red,.init(red:0.65,green:0.01,blue:0.07)],startPoint:.leading,endPoint:.trailing))
            .overlay(Silk().fill(LinearGradient(colors:[.black.opacity(0.75),.clear,.clear,.black.opacity(0.23),.clear],startPoint:.top,endPoint:.bottom)))
    }
}
struct BindingCloth: View {
    var body: some View {
        Canvas { ctx, size in
            let w = size.width, h = size.height
            guard w.isFinite, h.isFinite, w > 0, h > 0 else { return }
            let joint = w * 0.205
            let corner = h * 0.095
            // One cloth silhouette wraps both boards around the back.
            var cover = Path()
            cover.move(to:CGPoint(x:w,y:0))
            cover.addLine(to:CGPoint(x:corner,y:0))
            cover.addQuadCurve(to:CGPoint(x:0,y:corner),control:.zero)
            cover.addLine(to:CGPoint(x:0,y:h-corner))
            cover.addQuadCurve(to:CGPoint(x:corner,y:h),control:CGPoint(x:0,y:h))
            cover.addLine(to:CGPoint(x:w,y:h))
            cover.addLine(to:CGPoint(x:w,y:h*0.89))
            cover.addLine(to:CGPoint(x:joint,y:h*0.89))
            cover.addLine(to:CGPoint(x:joint,y:h*0.11))
            cover.addLine(to:CGPoint(x:w,y:h*0.11))
            cover.closeSubpath()
            ctx.clip(to:cover)
            let cloth = Color(red:0.07,green:0.39,blue:0.335)
            let dye = Gradient(stops:[
                .init(color:ink,location:0),
                .init(color:cloth,location:0.027),
                .init(color:cloth,location:0.178),
                .init(color:ink,location:0.201),
                .init(color:cloth,location:0.22),
                .init(color:cloth,location:1)
            ])
            ctx.fill(cover,with:.linearGradient(dye,startPoint:.zero,endPoint:CGPoint(x:w,y:0)))
            func strip(_ x:CGFloat,_ y:CGFloat,_ width:CGFloat,_ depth:CGFloat,_ color:Color) {
                ctx.fill(Path(CGRect(x:x,y:y,width:width,height:depth)),with:.color(color))
            }
            for row in 0..<min(100,Int(min(h,100))) {
                strip(0,CGFloat(row),w,0.45,row.isMultiple(of:2) ? .white.opacity(0.08) : .black.opacity(0.12))
            }
            strip(0,0,w,max(0.7,h*0.022),mint.opacity(0.75))
            strip(0,h*0.966,w,h*0.034,.black.opacity(0.48))
            strip(joint,h*0.89,w,1,mint.opacity(0.7))
            strip(joint,h*0.085,w,h*0.025,.black.opacity(0.4))
            let line = max(0.65,h*0.014)
            for y in [0.16,0.84] as [CGFloat] {
                strip(0,h*y,joint,line,gold)
                if h > 32 { strip(0,h*y+line*2.4,joint,line*0.6,gold.opacity(0.78)) }
            }
            let panel = CGRect(x:joint*0.13,y:h*0.29,width:joint*0.74,height:h*0.40)
            let label = Path(roundedRect:panel,cornerRadius:h*0.019)
            ctx.fill(label,with:.color(Color(red:0.27,green:0.10,blue:0.105)))
            ctx.stroke(label,with:.color(gold),lineWidth:line*0.8)
            for (i,ratio) in [0.57,0.73,0.4].enumerated() {
                let length = panel.width*ratio
                strip(panel.midX-length/2,panel.midY+CGFloat(i-1)*h*0.077,length,line,gold)
            }
        }
    }
}

struct Volume: View {
    var fraction:Double
    @Environment(\.accessibilityReduceMotion) var reduce
    var body:some View {
        GeometryReader { g in
            let w = g.size.width, h = g.size.height
            let x = w*(0.26+0.60*fraction)
            let ribbon = w*0.104
            ZStack(alignment:.topLeading) {
                Leaves().frame(width:w*0.755,height:h*0.65).offset(x:w*0.19,y:h*0.08)
                Rectangle().fill(Color(red:0.19,green:0.105,blue:0.045).opacity(0.57))
                    .frame(width:x-w*0.19,height:h*0.65).offset(x:w*0.19,y:h*0.08)
                LinearGradient(colors:[.clear,.black.opacity(0.64),.black.opacity(0.52),.clear],startPoint:.leading,endPoint:.trailing)
                    .frame(width:ribbon*1.85,height:h*0.65).offset(x:x-ribbon*0.88,y:h*0.08)
                BindingCloth().frame(width:w,height:h*0.81)
                Bookmark().frame(width:ribbon,height:h*0.91)
                    .shadow(color:.black.opacity(0.45),radius:h*0.018,x:h*0.02,y:0)
                    .offset(x:x-ribbon/2,y:h*0.09)
            }.animation(reduce ? nil : .easeInOut(duration:0.38),value:fraction)
        }.accessibilityHidden(true)
    }
}
struct Margin: View {
    let fraction:Double
    @Environment(\.accessibilityReduceMotion) var reduce
    var body:some View {
        GeometryReader { g in
            let h = g.size.height
            let y = max(0,h-6)*fraction
            ZStack(alignment:.topLeading) {
                Capsule().fill(paper).frame(width:3,height:h)
                Capsule().fill(.brown).frame(width:3,height:y+2)
                Bookmark().frame(width:6,height:7).rotationEffect(.degrees(-90)).offset(y:y)
            }.animation(reduce ? nil : .easeInOut(duration:0.38),value:fraction)
        }.frame(width:7).padding(.vertical,2)
    }
}
func sample(_ state:PreviewState,_ mode:String?,_ d:Int) -> Shelf {
    var s = Shelf.example(d)
    if mode == "Add book" { s.draft = Draft(title:"A Quiet Coast",total:"320",page:"24",due:d+14,rest:[d+1]) }
    if mode == "Done for today" { s.books[0].log[d] = 200 }
    if mode == "Rest day" { s.books[0].rest = [d] }
    return state == .empty ? Shelf() : s
}
func message(_ state:PreviewState) -> String {
    state == .failed ? "Read error" : state == .loading ? "Loading" : ""
}
struct Face:View {
    let c:TileContext
    @ObservedObject var store = Library.shared
    var body:some View {
        let d = store.today
        let s = c.isPreview ? sample(c.previewState,c.previewExample,d) : store.shelf
        let error = c.isPreview ? message(c.previewState) : store.state
        let b = error.isEmpty ? s.books.first(where:{ !$0.done }) : nil
        let n = b?.owed(d)
        let label = !error.isEmpty ? error : b?.goal(d) ?? (s.books.isEmpty ? "Add book" : "All read")
        let progress = Double(b?.page ?? 0)/Double(b?.total ?? 1)
        let status = b?.status(d) ?? (error.isEmpty ? "Finish Line" : "Books")
        let w = c.size.width, h = c.size.height
        let side = c.edge != .bottom
        let full = c.tier == .full
        let growth = min(1,max(0,(h-54)/66))
        let art = Volume(fraction:progress)
        let complete = label == "Done for today"
        let value = Text(complete && !full ? "Done today" : label)
            .font(complete ? .system(size:min(21,h*0.29),weight:.bold).width(.condensed) : .system(size:min(32,h*0.36),weight:.bold,design:.serif))
            .minimumScaleFactor(0.42)
        let pace = Text(status).font(.system(size:min(20,max(10,h*0.18)),weight:.semibold)).foregroundStyle(status == "Behind" ? gold : mint)
        ZStack {
            RoundedRectangle(cornerRadius:h*0.18).fill(LinearGradient(colors:[Color(red:0.1,green:0.26,blue:0.26),ink],startPoint:.topLeading,endPoint:.bottomTrailing))
            if full && side {
                VStack(spacing:0) {
                    art.frame(width:h*0.79,height:h*0.38)
                    value.frame(height:h*0.30)
                    pace
                }.padding(.horizontal,4)
            } else if full {
                HStack(spacing:5+growth*7) {
                    art.frame(width:w*(0.39+0.12*growth),height:h*(0.78+0.11*growth))
                    VStack(alignment:.leading,spacing:1) {
                        value
                        pace
                    }.frame(maxWidth:.infinity,alignment:.leading)
                }.padding(.horizontal,7)
            } else if side {
                HStack(spacing:0) {
                Margin(fraction:progress)
                VStack(spacing:0) {
                    if let n, n>0 {
                        Text(String(n)).font(.system(size:max(11,min(h*0.46,w*0.39)),weight:.bold,design:.serif)).minimumScaleFactor(0.8)
                        Text(n==1 ? "page":"pages").font(.system(size:10,weight:.medium))
                        if h >= 48 { pace }
                    } else {
                        Text(complete ? (w < 44 ? "Done" : "Done today") : w < 44 && (label.count > 6 && !label.contains(" ") || !error.isEmpty) ? (error.isEmpty ? "Past due" : error == "Loading" ? "Wait" : "Error") : label).font(.system(size:min(13,w*0.285),weight:.bold)).lineLimit(2).multilineTextAlignment(.center).minimumScaleFactor(0.88)
                    }
                }.frame(maxWidth:.infinity)
                }.padding(.horizontal,1)
            } else {
                HStack(spacing:3) {
                art.frame(width:w*0.34,height:h*0.64)
                VStack(spacing:0) {
                    value
                    if c.tier == .compact { pace }
                }.frame(maxWidth:.infinity)
                }.padding(.horizontal,4)
            }
        }.foregroundStyle(paper).lineLimit(1)
        .overlay(RoundedRectangle(cornerRadius:h*0.18).strokeBorder(c.isPopupOpen ? gold : c.isHovered ? mint : paper.opacity(0.15),lineWidth:c.isPopupOpen ? 2 : 1))
        .brightness(c.isPressed ? -0.15 : c.isHovered ? 0.05 : 0)
        .frame(width:w,height:h).tileValue(label+" "+status)
        .onAppear { store.load(preview:c.isPreview) }
    }
}
