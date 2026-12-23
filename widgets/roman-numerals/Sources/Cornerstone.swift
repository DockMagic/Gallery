import DockMagicKit
import SwiftUI

struct Cornerstone: DockWidget {
    let id = "cornerstone"
    let name = "Cornerstone"
    let symbol = "building.columns"
    var tileWidth: TileWidth { .extraWide }
    var tileChrome: TileChrome { .fullBleed }
    var handlesGlyphTier: Bool { true }
    var previewStates: [PreviewState] { [.empty,.loading,.failed] }
    var previewExamples: [String] { ["Clock","Invalid","Longest"] }
    var popupSizing: PopupSizing {
        let size = CGSize(width:464,height:480)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    func tile(_ c: TileContext) -> some View { StoneTile(c:c) }
    func popup(_ c: PopupContext) -> some View { Lintel(c:c) }
}

let ink = Color(red:0.21,green:0.155,blue:0.11)
let clay = Color(red:0.52,green:0.20,blue:0.105)
let cut = Font.custom("Baskerville-SemiBold",size:24)
extension View {
    func carved() -> some View {
        foregroundStyle(ink).shadow(color:.white.opacity(0.94),radius:0.45,x:0.6,y:1)
            .shadow(color:ink.opacity(0.32),radius:0.55,x:-0.6,y:-0.7)
    }
}
struct Stone: View {
    var body: some View {
        LinearGradient(colors:[Color(red:0.99,green:0.94,blue:0.83),Color(red:0.89,green:0.82,blue:0.70),Color(red:0.79,green:0.70,blue:0.57)],startPoint:.topLeading,endPoint:.bottomTrailing)
            .overlay {
                Canvas { g,s in
                    var seed: UInt64 = 23
                    func rand() -> CGFloat {
                        seed = seed &* 6364136223846793005 &+ 1
                        return CGFloat(seed >> 40)/16777216
                    }
                    for i in 0..<Int(s.width*s.height*0.10) {
                        let r = 0.35 + pow(rand(),6)*2
                        let rect = CGRect(x:rand()*s.width,y:rand()*s.height,width:r*1.3,height:r)
                        g.fill(Path(ellipseIn:rect),with:.color((i%3 == 0 ? Color.white : ink).opacity(rand()*0.19)))
                    }
                }.drawingGroup()
            }
            .overlay(Rectangle().strokeBorder(LinearGradient(colors:[.white,ink.opacity(0.46)],startPoint:.top,endPoint:.bottom),lineWidth:2))
    }
}
struct Temple: View {
    var body: some View {
        Canvas { g,s in
            g.scaleBy(x:s.width/32,y:s.height/24)
            var p = Path()
            p.move(to:CGPoint(x:1,y:7))
            p.addLine(to:CGPoint(x:16,y:1))
            p.addLine(to:CGPoint(x:31,y:7))
            p.closeSubpath()
            g.stroke(p,with:.color(clay),lineWidth:1.7)
            for x in [4,11,18,25] {
                p = Path(CGRect(x:x,y:10,width:3,height:10))
                g.fill(p,with:.color(clay))
            }
            g.fill(Path(CGRect(x:1,y:22,width:30,height:2)),with:.color(clay))
        }.aspectRatio(4/3,contentMode:.fit).shadow(color:.white,radius:0.4,y:1)
    }
}
func example(_ name:String?) -> Journal {
    var j = Journal()
    j.place = "East Gate"
    j.enter("1789")
    _ = j.save(at:Date(timeIntervalSince1970:1772366400))
    j.enter(name == "Clock" ? "IIII" : name == "Invalid" ? "IIV" : name == "Longest" ? "3888" : "MDCCLXXXIX")
    return j
}

struct StoneTile: View {
    let c: TileContext
    @ObservedObject var model = Notebook.shared
    var body: some View {
        let w = c.size.width, h = c.size.height
        let full = c.tier == .full
        let side = c.edge != .bottom
        let bad = c.isPreview ? c.previewState == .failed : !model.issue.isEmpty
        let loading = c.isPreview ? c.previewState == .loading : !model.ready && !bad
        let book = c.isPreview ? example(c.previewExample) : model.book
        let r = Reading(c.isPreview && (c.previewState == .empty || bad || loading) ? "" : book.last)
        let label = r.map { String($0.year) } ?? (bad ? "Error" : loading ? "Wait" : "Year")
        let lines = r?.inscription ?? ""
        let split = side && lines.count > 7
        let mid = (lines.count+1)/2
        let title = split ? String(lines.prefix(mid))+"\n"+String(lines.dropFirst(mid)) : lines
        ZStack {
            Stone()
            if full {
                VStack(spacing:1) {
                    HStack(spacing:4) {
                        Temple().frame(width:h*0.25)
                        Text(r == nil ? "Roman" : label).font(.system(size:h*0.25,weight:.bold,design:.serif))
                            .foregroundStyle(clay)
                    }
                    Text(r == nil ? (bad ? "Error" : loading ? "Loading" : "Years") : title)
                        .font(.custom("Baskerville-SemiBold",size:h*0.39))
                        .multilineTextAlignment(.center).lineLimit(split ? 2 : 1)
                        .minimumScaleFactor(0.30).carved().padding(.horizontal,2)
                }.padding(4)
            } else {
                HStack(spacing:4) {
                    if !side && w > h*2 { Temple().frame(width:h*0.6) }
                    Text(label).font(.system(size:min(h*0.64,w*0.40),weight:.bold,design:.serif))
                        .minimumScaleFactor(0.5).carved()
                }.padding(.horizontal,3)
            }
        }
        .frame(width:w,height:h)
        .brightness(c.isPressed ? -0.16 : c.isHovered ? 0.08 : 0)
        .overlay(RoundedRectangle(cornerRadius:6).strokeBorder(clay,lineWidth:c.isPopupOpen ? 2 : 0))
        .clipShape(RoundedRectangle(cornerRadius:6))
        .tileValue(label)
    }
}
