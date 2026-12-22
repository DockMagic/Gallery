import DockMagicKit
import SwiftUI

struct ConveyorChef: DockWidget {
    let id = "conveyor-chef"
    let name = "Conveyor Chef"
    let symbol = "fork.knife"
    var tileWidth: TileWidth { .wide }
    var tileChrome: TileChrome { .fullBleed }
    var handlesGlyphTier: Bool { true }
    var popupSizing: PopupSizing {
        let size = CGSize(width: 500, height: 458)
        return PopupSizing(preferred: size, min: size, max: size)
    }
    var previewStates: [PreviewState] { [.empty, .loading, .failed] }
    var previewExamples: [String] { ["In service", "High scores", "Round over", "Paused", "Served", "Empty table"] }
    func tile(_ c: TileContext) -> some View { ChefTile(c:c) }
    func popup(_ c: PopupContext) -> some View { ChefPopup(c:c) }
}

struct MiniBelt: View {
    let c: TileContext
    var body: some View {
        DMAnimation(c, fps: 12) { t in
            Canvas { g, s in
                let h = s.height
                let step = h * 1.76
                let travel = (t * 7).truncatingRemainder(dividingBy: step*3)
                g.fill(Path(roundedRect:CGRect(x:0,y:h*0.56,width:s.width,height:h*0.44),cornerRadius:h*0.2),with:.color(plum))
                for i in 0...Int(s.width / step)+3 {
                    let x = CGFloat(i)*step - travel
                    guard x >= 0 && x+h*1.3 <= s.width else { continue }
                    g.opacity = min(1, min(x, s.width-x-h*1.3)/(h*0.35))
                    g.fill(Path(roundedRect:CGRect(x:x,y:h*0.52,width:h*1.3,height:h*0.24),cornerRadius:h*0.12),with:.color(.white))
                    g.fill(Path(roundedRect:CGRect(x:x+h*0.21,y:0,width:h*0.88,height:h*0.57),cornerRadius:h*0.22),with:.color(ink([0xffb62d,0x65eacd,0xff8994][i%3])))
                    g.fill(Path(ellipseIn:CGRect(x:x+h*0.31,y:h*0.08,width:h*0.36,height:h*0.15)),with:.color(.white))
                }
            }
        }
    }
}

struct BestFace: View {
    var value: Int
    var open: Bool
    var body: some View {
        Canvas { g,size in
            let w = size.width, h = size.height
            let horizontal = w >= 44 && (w >= 1.55*h || h < 35)
            let inset = max(4,w*0.065)
            let tiny = w < 44
            let room = h - (open ? max(5,0.19*h) + 3 : 0)
            let hat = horizontal ? min(room*0.70, w*0.36, max(11,w-38)) :
                (tiny && open ? 0 : room*0.40)
            let left = horizontal ? inset + hat + 1 : inset
            let mid = (left + w - inset)/2
            let label = horizontal && h >= 46
            let textHeight = horizontal ? room : room - hat
            let center = room/2 + (horizontal ? 0 : hat/2)
            if hat > 0 {
                var icon = g
                icon.translateBy(x:horizontal ? inset + hat/2 : w/2, y:horizontal ? room/2 : hat/2 + (tiny ? 1:3))
                icon.rotate(by:.degrees(-9))
                icon.translateBy(x:-hat/2,y:-hat/2)
                Lacquer(icon,CGSize(width:hat,height:hat)).hat()
            }
            let point = max(11,min(h * (horizontal ? 0.45 : 0.37),textHeight * (label ? 0.51 : 0.76)))
            let number = g.resolve(Text(String(value)).font(roundFont(point,.heavy)).monospacedDigit().foregroundColor(.white))
            let measure = number.measure(in:CGSize(width:500,height:200))
            let fit = min(1,(w-inset-left) / measure.width)
            if label {
                g.draw(Text("Best").font(roundFont(max(10,h*0.21))).foregroundColor(ink(0xffedb1)),
                       at:CGPoint(x:mid,y:center-point*0.54))
            }
            g.translateBy(x:mid,y:center + (label ? h*0.12 : 0))
            g.scaleBy(x:fit,y:max(0.88,fit))
            g.draw(number,at:.zero)
        }
    }
}

struct ChefTile: View {
    let c: TileContext
    @ObservedObject private var model = Kitchen.shared
    var body: some View {
        let w = c.size.width, h = c.size.height
        let wide = w >= h * 1.55
        let open = c.isPopupOpen
        let belt = open ? max(5,h * 0.19) : 0
        let value = c.isPreview ? (c.previewState == .empty ? 0 : 1200) : model.book.best
        let status: Kitchen.Status = c.isPreview ? (c.previewState == .loading ? .loading : c.previewState == .failed ? .failed : .ready) : model.status
        let ready = status != .failed && status != .loading
        let side = min(w * 0.34, (h-belt)*0.67)
        let bg = RoundedRectangle(cornerRadius:min(w,h)*0.25,style:.continuous)
        ZStack {
            bg.fill(LinearGradient(colors:[ink(c.isHovered ? 0xff9067 : 0xff7053),ink(0xed304f),ink(0xb71849)], startPoint:.topLeading,endPoint:.bottomTrailing))
            bg.strokeBorder(ink(open ? 0xffdf82 : 0xffffff).opacity(open ? 1 : c.isHovered ? 0.9 : 0.38),lineWidth:open || c.isHovered ? 1.8:1)
            if ready {
                BestFace(value:value,open:open)
            } else {
                HStack(spacing:2) {
                    Toy(item:nil).frame(width:side,height:side).rotationEffect(.degrees(-9))
                    if wide && h >= 43 {
                        Text(status == .failed ? "Retry" : "Loading").font(roundFont(max(10,h*0.22)))
                    } else {
                        Image(systemName:status == .failed ? "exclamationmark.circle.fill":"clock.fill").font(.system(size:max(10,h*0.27)))
                    }
                }.foregroundStyle(.white).padding(.bottom,belt)
            }
            if open {
                HStack(spacing:1) {
                    if w < 44 && ready { Toy(item:nil).frame(width:8,height:8) }
                    MiniBelt(c:c).frame(height:belt)
                }
                .padding(.horizontal,max(5,w*0.08))
                .padding(.bottom, w < 44 ? 2 : 3)
                .frame(maxHeight:.infinity,alignment:.bottom)
            }
        }
        .scaleEffect(c.isPressed ? 0.91:1)
        .brightness(c.isPressed ? -0.12 : 0)
        .tileValue(ready ? "Best score \(value)" : status == .failed ? "Scores unavailable" : "Loading scores")
    }
}
