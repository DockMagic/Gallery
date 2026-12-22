import SwiftUI
import DockMagicKit

struct CoinAquarium: DockWidget {
    let id = "coin-aquarium"
    let name = "Coin Aquarium"
    let symbol = "fish.fill"
    var tileWidth: TileWidth { .extraWide }
    var tileChrome: TileChrome { .fullBleed }
    var handlesGlyphTier: Bool { true }
    var refreshInterval: TimeInterval? { 300 }
    var popupSizing: PopupSizing {
        let size = CGSize(width:540,height:464)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    var previewStates: [PreviewState] { [.empty,.loading,.failed] }
    var previewExamples: [String] { ["Edit fish","Alert"] }
    func tile(_ c: TileContext) -> some View { CoinAquariumTile(c:c) }
    func popup(_ c: PopupContext) -> some View { CoinAquariumPopup(c:c) }
}

struct CoinAquariumTile: View {
    let c: TileContext
    @ObservedObject private var model = AquariumModel.shared
    var body: some View {
        let tank = c.isPreview ? Tank.preview(c.previewState,example:c.previewExample) : model.tank
        face(tank,size:c.size)
            .task { if !c.isPreview { await model.load() } }
    }

    func face(_ tank: Tank, size: CGSize) -> some View {
        let quote = tank.quotes[tank.favorite]
        let fish = tank.style(tank.favorite)
        let w = size.width
        let h = size.height
        let wide = w > 1.8*h
        let glyph = !wide && (h < 30 || w < 46)
        let full = h >= 49
        let ready = c.isPreview || model.ready
        let failed = !tank.reason.isEmpty || (!c.isPreview && !model.issue.isEmpty)
        let state = failed ? "Paused" : tank.ids.isEmpty ? "Add fish" : "Loading"
        let hit = tank.ids.contains { tank.watch($0).reached != nil }
        let stale = failed || quote?.stale(.now) == true
        let badge = (!wide && (hit || (stale && quote != nil))) || (glyph && quote == nil)
        let title = hit ? "Alert" : stale ? "Saved" : Coin.find(tank.favorite)?.ticker ?? ""
        let rim = RoundedRectangle(cornerRadius:min(w,h)*0.23,style:.continuous)
        let artW = wide ? min(w*0.38,h*1.25) : w
        let artH = wide || glyph ? h : (full ? h*0.55 : h*0.47)
        let value = quote.map { Money.price($0.value,tank.currency,tile:true) } ?? state
        let font = wide ? min(29,max(13,h*0.375)) : min(23,max(13,h*0.31))
        return ZStack {
            Color.ink
            DMAnimation(c,fps:8) { time in
                ZStack {
                    LinearGradient(colors:[Color(0x7dfcf1),Color(0x008ed1)],startPoint:.top,endPoint:.bottom)
                    Bubbles(time:time,tiny:true)
                    Swimmer(index:fish,time:time)
                        .frame(width:min(artW*(badge ? 0.59 : 0.94),artH*1.35),height:artH*0.94)
                        .offset(x:badge ? -artW*0.16 : 0,y:Swim.offset(quote?.change,time:time,lane:0).height*artH/1100)
                    if badge {
                        Image(systemName:hit ? "bell.fill" : stale ? "exclamationmark.circle.fill" : tank.ids.isEmpty ? "plus.circle.fill" : "clock.fill")
                            .font(.round(11)).foregroundStyle(.white).padding(1).background(Color.ink,in:Circle())
                            .frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.trailing).padding(.trailing,2)
                    }
                }
            }
            .frame(width:artW,height:artH)
            .position(x:artW/2,y:artH/2)
            if !glyph {
                VStack(spacing:0) {
                    if wide && h >= 39 && quote != nil {
                        ViewThatFits(in:.horizontal) {
                            HStack(spacing:5) {
                                Text(title)
                                if !stale && !hit, let p = quote?.change {
                                    Text(Money.change(p)).foregroundStyle(p >= 0 ? Color(0x8affcc) : Color(0xffbdaa))
                                }
                            }.fixedSize()
                            Text(title)
                        }.font(.round(max(10,min(15,h*0.215)))).foregroundStyle(.white)
                    }
                    ViewThatFits(in:.horizontal) {
                        Text(value).font(.round(font)).fixedSize()
                        Text(value).font(.round(max(13,font*0.86)).width(.condensed)).fixedSize()
                        if let q = quote {
                            Text(Money.short(q.value,tank.currency,precise:true)).font(.round(font).width(.condensed)).fixedSize()
                            Text(value).font(.round(max(11,font*0.74)).width(.compressed)).fixedSize()
                            Text(Money.short(q.value,tank.currency)).font(.round(max(11,font*0.86)).width(.compressed)).fixedSize()
                            Text(Money.short(q.value,tank.currency)).font(.round(10).width(.compressed)).fixedSize()
                            Text(Money.smallest(q.value,tank.currency)).font(.round(10).width(.compressed)).allowsTightening(true)
                        } else {
                            Text(state).font(.round(11).width(.condensed)).fixedSize()
                            Text(failed ? "Later" : tank.ids.isEmpty ? "Add" : "Wait").font(.round(11))
                        }
                    }
                    .monospacedDigit().foregroundStyle(stale && quote != nil ? Color(0xffdd97) : .white)
                }
                .frame(width:wide ? w-artW-8 : w-8,height:wide ? h-4 : h-artH-2)
                .position(x:wide ? (w+artW)/2 : w/2,y:wide ? h/2 : (h+artH)/2-1)
            }
        }
        .frame(width:w,height:h)
        .clipShape(rim)
        .overlay(rim.strokeBorder(c.isPopupOpen ? Color(0xffdf65) : Color.white.opacity(c.isHovered ? 1 : 0.25),lineWidth:c.isPopupOpen || c.isHovered ? 2 : 0.7))
        .brightness(c.isPressed ? -0.12 : c.isHovered ? 0.06 : 0)
        .scaleEffect(c.isPressed ? 0.93 : 0.98)
        .tileValue(ready ? title+" "+value : "Loading")
    }
}
