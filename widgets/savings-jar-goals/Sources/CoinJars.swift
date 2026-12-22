import DockMagicKit
import SwiftUI

struct CoinJars: DockWidget {
    let id = "coin-jars"
    let name = "Coin Jars"
    let symbol = "banknote"
    var tileWidth: TileWidth { .wide }
    var handlesGlyphTier: Bool { true }
    var tileChrome: TileChrome { .fullBleed }
    var popupSizing: PopupSizing {
        let size = CGSize(width: 536, height: 584)
        return PopupSizing(preferred: size, min: size, max: size)
    }
    var previewStates: [PreviewState] { [.empty,.loading,.failed] }
    var previewExamples: [String] { ["Full","Deposit","History","Edit"] }
    func tile(_ c: TileContext) -> some View {
        CoinTile(c: c, store: c.isPreview ? JarStore(state: c.previewState, example: c.previewExample) : .shared)
    }
    func popup(_ c: PopupContext) -> some View {
        CoinPopup(store: c.isPreview ? JarStore(state: c.previewState, example: c.previewExample) : .shared)
    }
}

struct CoinTile: View {
    let c: TileContext
    @ObservedObject var store: JarStore
    var body: some View {
        let jar = store.book.focus
        let w = c.size.width - 4, h = c.size.height - 4
        let smallEmpty = jar == nil && store.ready && h < 42 && w >= 52
        let value = jar?.percent ?? (store.failed ? "Retry" : store.ready ? (smallEmpty ? "Jars" : "New jar") : "Loading")
        let label = jar?.label ?? "Coin Jars"
        let factor: CGFloat = jar == nil ? (store.failed ? 2.85 : smallEmpty ? 2.25 : 4.0) : value.count == 4 ? 2.92 : value.count == 3 ? 2.25 : 1.6
        let reserve = max(factor * (h >= 42 ? 16 : 11),w*0.45)
        let stacked = w < h*1.38 && h >= 42
        let photo = stacked ? min(h*0.55,w-6) : min(h-5,w-reserve-9)
        let hasArt = photo >= 17
        let room = w - (!stacked && hasArt ? photo+9 : 5)
        let labelSize = max(10,min(13,(h*0.21).rounded()))
        let fits = (label as NSString).size(withAttributes:[.font:NSFont.systemFont(ofSize:labelSize,weight:.semibold)]).width < room-2
        let two = !stacked && h >= 42 && room >= 40 && fits && (jar != nil || room > 60)
        let fontSize = min(h*(stacked ? 0.29 : two ? 0.43 : 0.57),(room-1)/factor)
        let shape = RoundedRectangle(cornerRadius: min(h*0.24,14), style: .continuous)
        let layout = stacked ? AnyLayout(VStackLayout(spacing: 1)) : AnyLayout(HStackLayout(spacing: 3))
        return layout {
            if hasArt {
                JarArt(size: photo, jar: jar, drop: store.drop).id(store.drop?.id)
            }
            if !hasArt && jar == nil && room < factor*11 {
                JarArt(size: min(h-4,w-5), jar: nil)
                    .overlay(alignment: .bottomTrailing) {
                        Image(systemName: store.failed ? "exclamationmark.circle.fill" : store.ready ? "plus.circle.fill" : "clock.fill")
                            .font(.system(size: 11)).foregroundStyle(Color.pine).background(Circle().fill(Color.paper))
                    }.frame(maxWidth: .infinity)
            } else {
                VStack(spacing: 0) {
                    if two {
                        Text(label).font(.system(size: labelSize,weight: .semibold)).foregroundStyle(Color.muted)
                    }
                    Text(value).font(.system(size: max(11,fontSize),weight: .bold,design: .rounded))
                        .fixedSize()
                        .scaleEffect(x: fontSize < 11 ? max(0.72,fontSize/11) : 1, y: 1)
                        .frame(width: room)
                        .monospacedDigit().foregroundStyle(jar?.fill == 1 ? Color.pine : Color.ink)
                    if !hasArt && h >= 26, let jar {
                        Meter(fill: jar.fill).frame(height: 3).padding(.top, 2)
                    }
                }.lineLimit(1).frame(maxWidth: .infinity)
            }
        }
        .padding(.leading,!stacked && hasArt ? 2 : 2.5).padding(.trailing,!stacked && hasArt ? 4 : 2.5)
        .frame(width: w,height: h)
        .clipShape(shape)
        .background(shape.fill(c.isPressed ? Color(red: 0.91, green: 0.76, blue: 0.6) : c.isHovered ? Color.paper : Color.linen))
        .overlay(shape.strokeBorder(c.isPopupOpen ? Color.pine : c.isHovered ? Color.clay : Color.clay.opacity(0.32),lineWidth: c.isPopupOpen ? 2.5 : c.isHovered ? 1.5 : 0.75))
        .scaleEffect(c.isPressed ? 0.94 : 1)
        .frame(width: c.size.width,height: c.size.height)
        .tileValue(jar.map { $0.label + " " + $0.percent } ?? value)
    }
}

struct Meter: View {
    let fill: Double
    var body: some View {
        GeometryReader { g in
            Capsule().fill(Color.ink.opacity(0.1))
                .overlay(alignment: .leading) {
                    Capsule().fill(fill == 1 ? Color.pine : Color.clay).frame(width: g.size.width * fill)
                }
        }
    }
}
