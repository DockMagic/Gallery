import DockMagicKit
import SwiftUI

struct MatCutter: DockWidget {
    let id = "mat-cutter"
    let name = "Mat Cutter"
    let symbol = "crop"
    var handlesGlyphTier:Bool {true}
    var tileWidth:TileWidth {.extraWide}
    var tileChrome:TileChrome {.fullBleed}
    var previewStates:[PreviewState] {[.empty,.loading,.failed]}
    var previewExamples:[String] {["Thin border"]}
    var popupSizing:PopupSizing {
        let s = CGSize(width:710,height:610)
        return PopupSizing(preferred:s,min:s,max:s)
    }
    func tile(_ c:TileContext)->some View {Face(c:c)}
    func popup(_ c:PopupContext)->some View {Bench(c:c)}
}
let pine = Color(red:0.035,green:0.19,blue:0.18)
let mint = Color(red:0.64,green:0.89,blue:0.78)
let cream = Color(red:1,green:0.94,blue:0.81)
let gold = Color(red:1,green:0.72,blue:0.29)
let coral = Color(red:0.99,green:0.38,blue:0.25)
struct GridMat:View {
    var step:CGFloat = 12
    var body:some View {
        Canvas { g,s in
            for i in 0...Int(max(s.width,s.height)/step) {
                let d = CGFloat(i)*step
                var p = Path()
                p.move(to:CGPoint(x:d,y:0));p.addLine(to:CGPoint(x:d,y:s.height))
                p.move(to:CGPoint(x:0,y:d));p.addLine(to:CGPoint(x:s.width,y:d))
                g.stroke(p,with:.color(mint.opacity(i%5 == 0 ? 0.28:0.13)),lineWidth:0.7)
            }
        }.background(pine.gradient)
    }
}
struct Rule:View {
    var body:some View {
        Canvas {g,s in
            for i in 0..<Int(s.width/3) {
                let x = CGFloat(i)*3+1
                let h = s.height*(i%5 == 0 ? 0.76:0.38)
                let r = CGRect(x:x,y:s.height-h,width:1,height:h)
                g.fill(Path(r),with:.color(.black.opacity(0.8)))
            }
        }.background(LinearGradient(colors:[.gray,.white,Color(white:0.63),Color(white:0.89),.gray],startPoint:.topLeading,endPoint:.bottomTrailing))
        .overlay(alignment:.bottom){Color.black.opacity(0.5).frame(height:1)}
        .shadow(color:.black.opacity(0.55),radius:1,y:1)
    }
}
struct Corners:View {
    var body:some View {
        Canvas {g,s in
            let d = min(s.width,s.height)
            for (i,color) in [coral,gold,Color.cyan].enumerated(){
                let t = CGFloat(i)*d*0.26
                let u = d-t, v = u-d*0.23
                var p = Path()
                p.move(to:CGPoint(x:0,y:u))
                for pt in [(u,u),(u,0),(v,0),(v,v),(0,v)] {p.addLine(to:CGPoint(x:pt.0,y:pt.1))}
                p.closeSubpath()
                g.fill(p,with:.linearGradient(Gradient(colors:[color,color.opacity(0.65),color]),startPoint:.zero,endPoint:CGPoint(x:u,y:u)))
                g.stroke(p,with:.color(.white.opacity(0.7)),lineWidth:0.8)
            }
        }.shadow(color:.black,radius:1,y:1).padding(2)
    }
}
struct Face:View {
    let c:TileContext
    @ObservedObject var store = Store.shared
    var body:some View {
        let preview = c.isPreview
        let book = preview ? (c.previewState == .empty ? Book():Book.sample(c.previewExample == "Thin border")):store.book
        let error = preview ? c.previewState == .failed:store.failed
        let loading = preview ? c.previewState == .loading:(!store.ready && !error)
        let editing = book.draft.fields.prefix(4).contains { !$0.isEmpty }
        let job = error || loading ? Job() : (editing ? book.draft:book.saved.first ?? Job())
        let cut = job.cut
        let warning = !preview && store.writeError ? "Unsaved":!cut.valid || cut.issue.isEmpty ? "":"Thin border"
        let label = error ? "Read error":loading ? "Loading":cut.valid ? (warning.isEmpty ? "Window":warning):editing && !error && !loading ? "Check fit":"New mat"
        let w = c.size.width, h = c.size.height
        let wide = w > 2*h
        let pic = wide ? min(w*(h < 34 ? 0.24:0.31),h*1.2):w
        let tiny = !wide && h < 37
        let big = wide && h >= 50
        let ink = warning.isEmpty && label != "Check fit" ? cream:gold
        let split = tiny && w >= 46 && cut.valid && warning.isEmpty
        let layout = wide || split ? AnyLayout(HStackLayout(spacing:0)):AnyLayout(VStackLayout(spacing:0))
        let compact = cut.window.map { n in
            jShort(job.show(n))
        }.joined(separator:"×") + (job.mm ? "mm":"″")
        layout {
            Scene(job:job).frame(width:split ? 15:pic,height:wide || split ? h:tiny ? max(11,h-12):max(10,h-28))
            VStack(spacing:0) {
                if split {
                    ViewThatFits(in:.horizontal) {
                        VStack(spacing:0) {
                            Text(jShort(job.show(cut.window[0]))+"×")
                            Text(jShort(job.show(cut.window[1]))+(job.mm ? "mm":"″"))
                        }.fixedSize()
                        Text("Mat")
                    }.font(.system(size:10,weight:.bold,design:.rounded))
                } else if tiny {
                    Text(error ? "Error":loading ? "Wait":cut.valid ? (warning.isEmpty ? "Mat":"Thin"):editing ? "Check":"New").font(.system(size:10,weight:.bold))
                } else if cut.valid {
                    if h >= 75 && wide {
                        Text(job.title).font(.system(size:min(16,h*0.19),weight:.medium)).foregroundStyle(mint)
                    }
                    Text(label).font(.system(size:big ? 12:10,weight:.medium)).foregroundStyle(ink)
                    ViewThatFits(in:.horizontal) {
                        Text(cut.size(job)).fixedSize()
                        Text(compact).fixedSize()
                        Text(compact).font(.system(size:10,weight:.bold)).fixedSize()
                        Text("See cut").font(.system(size:10,weight:.bold))
                    }.font(.system(size:big ? min(24,h*0.29):wide ? 12:11,weight:.bold,design:.rounded)).foregroundStyle(.white)
                } else {
                    Text(label).font(.system(size:big ? 13:10,weight:.bold))
                }
            }.foregroundStyle(ink).lineLimit(1).padding(.horizontal,2).frame(maxWidth:.infinity,maxHeight:.infinity)
        }.frame(width:w,height:h).background(pine)
        .overlay(RoundedRectangle(cornerRadius:6).strokeBorder(c.isPressed ? coral:c.isPopupOpen ? gold:c.isHovered ? mint:.clear,lineWidth:2))
        .clipShape(RoundedRectangle(cornerRadius:6))
        .tileValue(label + (cut.valid ? " "+job.title+" "+cut.size(job):""))
        .task {if !preview {await store.load()}}
    }
}

func jShort(_ value:String)->String {
    var s = value
    for (fraction,mark) in [(" 1/2","½"),(" 1/4","¼"),(" 3/4","¾"),(" 1/8","⅛"),(" 3/8","⅜"),(" 5/8","⅝"),(" 7/8","⅞")] {
        if s.hasSuffix(fraction) {s = String(s.dropLast(fraction.count))+mark}
    }
    return s
}
