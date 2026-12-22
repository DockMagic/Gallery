import DockMagicKit
import SwiftUI

struct SigilDuel: DockWidget {
    let id = "sigil-duel"
    let name = "Sigil Duel"
    let symbol = "suit.diamond.fill"
    var handlesGlyphTier: Bool { true }
    var tileChrome: TileChrome { .fullBleed }
    var popupSizing: PopupSizing {
        let size = CGSize(width:496,height:594)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    var previewStates: [PreviewState] { [.empty,.loading,.failed] }
    var previewExamples: [String] { ["Repeat","Victory","Rules","Clash"] }
    func tile(_ c: TileContext) -> some View { StreakTile(c:c) }
    func popup(_ c: PopupContext) -> some View { Table(c:c) }
}

struct StreakTile: View {
    let c: TileContext
    @ObservedObject private var store = DuelStore.shared
    var status: DuelStore.Status {
        if !c.isPreview { return store.status }
        if c.previewState == .loading { return .loading }
        if c.previewState == .failed { return .failed }
        return .ready
    }
    var body: some View {
        let h = c.size.height - 3
        let w = min(c.size.width - 3, h * (h < 33 ? 1.52 : 1.13))
        let glyph = c.tier == .glyph || h < 33
        let label = w >= 42 && h >= 45
        let streak = c.isPreview ? (c.previewState == .empty ? 0 : c.previewExample == "Victory" ? 8 : 7) : store.game.streak
        let number = w < 26 && streak > 9 ? "9+" : w < 40 && streak > 99 ? "99+" : streak > 999 ? "999+" : String(streak)
        let fontSize = max(glyph ? 11 : 13, min(h * (label ? 0.43 : 0.54), (w-10) / (Double(number.count)*0.68)))
        let shape = RoundedRectangle(cornerRadius:min(8,h*0.16))
        ZStack {
            shape.fill(LinearGradient(colors:[Color(ink:c.isHovered ? 0x533767 : 0x35274f),Color(ink:0x15142b)],startPoint:.top,endPoint:.bottom))
            shape.strokeBorder(c.isPopupOpen ? Color.ivory : .foil,lineWidth:c.isPopupOpen ? 2.2 : 1.2)
            if !glyph {
                shape.inset(by:3).strokeBorder(Color.foil.opacity(0.55),lineWidth:0.75)
            }
            Canvas { ctx,size in
                let p = Plate(g:ctx)
                let y = glyph ? 3.1 : h*0.14
                for yy in [y,h-y] {
                    if label && yy > h/2 { continue }
                    p.star(w/2,yy,y*0.46,.ivory)
                    for sign: Double in [-1,1] {
                        p.line(w/2+sign*y*0.78,yy,w/2+sign*w*0.31,yy,.foil,0.8)
                        if !glyph { p.dot(w/2+sign*w*0.34,yy,1,.foil) }
                    }
                }
            }
            Group {
                if status == .ready {
                    Text(number).font(.system(size:fontSize,weight:.bold,design:.serif))
                        .monospacedDigit().lineLimit(1).minimumScaleFactor(max(0.86,10/fontSize))
                        .padding(.horizontal,4)
                        .offset(y:label ? -h*0.06 : 0)
                } else {
                    Image(systemName: status == .failed ? "exclamationmark.triangle" : "hourglass")
                        .font(.system(size:max(10,h * 0.35),weight:.semibold))
                        .offset(y:label ? -h*0.06 : 0)
                }
                if label {
                    Text(status == .loading ? "Wait" : status == .failed ? "Retry" : "Streak")
                        .font(.system(size:max(10,min(w*0.23,h*0.18)),weight:.semibold))
                        .foregroundStyle(Color.foil)
                        .offset(y:h*0.262)
                }
            }
        }
        .foregroundStyle(Color.ivory)
        .frame(width:w,height:h)
        .scaleEffect(c.isPressed ? 0.91 : 1)
        .frame(width:c.size.width,height:c.size.height)
        .tileValue(status == .ready ? "Win streak \(streak)" : status == .failed ? "Cannot load streak" : "Loading streak")
    }
}
