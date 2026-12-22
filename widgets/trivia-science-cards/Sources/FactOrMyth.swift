import DockMagicKit
import SwiftUI

let paper = Color(red:0.97,green:0.94,blue:0.85)
let ink = Color(white:0.075)
let tape = Color(red:1,green:0.81,blue:0.05)
let redInk = Color(red:0.78,green:0.13,blue:0.08)
func headline(_ size: CGFloat) -> Font { .custom("AvenirNextCondensed-Heavy",size:size) }

struct Dots: View {
    var body: some View {
        Canvas { ctx, size in
            for row in 0..<Int(size.height/5) {
                for col in 0..<Int(size.width/5) {
                    let r = CGFloat(1 + row % 3) * 0.43
                    let box = CGRect(x:CGFloat(col*5 + 1 + row%2*2)-r,y:CGFloat(row*5+2)-r,width:r*2,height:r*2)
                    ctx.fill(Path(ellipseIn:box),with:.color(ink))
                }
            }
        }.clipped()
    }
}

struct FactOrMyth: DockWidget {
    let id = "fact-or-myth"
    let name = "Fact Or Myth"
    let symbol = "newspaper.fill"
    var handlesGlyphTier: Bool { true }
    var tileWidth: TileWidth { .wide }
    var tileChrome: TileChrome { .fullBleed }
    var popupSizing: PopupSizing {
        let size = CGSize(width:410,height:442)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    var previewStates: [PreviewState] { [.empty,.loading,.failed] }
    var previewExamples: [String] { ["Verdict","Add claim","Long claim"] }
    func tile(_ c: TileContext) -> some View { EditionTile(c:c) }
    func popup(_ c: PopupContext) -> some View { Edition(c:c) }
}

struct EditionTile: View {
    let c: TileContext
    @ObservedObject var store = Press.shared
    var body: some View {
        TimelineView(.periodic(from:.now,by:60)) { tick in
            let sample = c.isPreview
            let busy = sample ? c.previewState == .loading : !store.ready && !store.failed
            let error = sample ? c.previewState == .failed : store.failed && !store.ready
            let first = c.previewState == .empty
            let n = sample ? (first ? 0 : 12) : store.game.today(tick.date)
            let s = sample ? (first ? 0 : 7) : store.game.streak
            let h = c.size.height
            let w = c.size.width
            let tiny = h < 35
            let yellow = c.isHovered || c.isPopupOpen
            Group {
                if busy || error {
                    VStack(spacing:0) {
                        if tiny && busy { Image(systemName:"newspaper.fill").font(.system(size:h*0.53)) }
                        else {
                        if !tiny { Image(systemName:error ? "exclamationmark.triangle.fill" : "newspaper.fill").font(.system(size:h*0.34)) }
                        Text(error ? "Retry" : "Loading").font(headline(max(11,h*0.26)))
                        }
                    }
                } else if tiny && h >= 29 && w < 51 {
                    VStack(spacing:0) {
                        Text("\(n)").font(headline(15)).frame(height:12)
                        Text("Today").font(headline(10)).frame(height:10)
                    }
                } else if tiny {
                    HStack(spacing:2) {
                        Text("\(n)").font(headline(h*0.59))
                        if w >= 51 { Text("Today").font(headline(10)) }
                    }
                } else {
                    HStack(spacing:0) {
                        VStack(spacing:0) {
                            Text("\(n)").font(headline(h*0.57)).frame(height:h*0.50)
                            Text("Today").font(headline(max(10,min(w*0.15,h*0.2))))
                        }.frame(maxWidth:.infinity)
                        VStack(spacing:0) {
                            Text("\(s)").font(headline(h*0.42)).frame(height:h*0.43)
                            Text("Streak").font(headline(max(10,min(w*0.14,h*0.18))))
                        }.frame(maxWidth:.infinity,maxHeight:.infinity)
                         .background(yellow ? paper : tape)
                    }
                }
            }
            .lineLimit(1).minimumScaleFactor(0.6)
            .foregroundStyle(ink)
            .frame(width:w-8,height:h-8)
            .padding(4).background(yellow ? tape : paper)
            .overlay(alignment:.top) { Rectangle().fill(c.isPopupOpen ? redInk : ink).frame(height:c.isPopupOpen ? 4 : 2) }
            .clipShape(RoundedRectangle(cornerRadius:h*0.13))
            .scaleEffect(c.isPressed ? 0.89 : 1)
            .tileValue(error ? "Retry" : busy ? "Loading claims" : "\(n) today, streak \(s)")
        }
    }
}
