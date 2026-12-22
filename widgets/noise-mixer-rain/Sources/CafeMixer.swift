import DockMagicKit
import SwiftUI

struct CafeMixer: DockWidget {
    let id = "cafe-mixer"
    let name = "Cafe Mixer"
    let symbol = "slider.vertical.3"
    var tileWidth: TileWidth { .wide }
    var tileChrome: TileChrome { .fullBleed }
    var handlesGlyphTier: Bool { true }
    var previewStates: [PreviewState] { [.empty] }
    var previewExamples: [String] { ["Ocean", "Save mix", "Long name"] }
    var popupSizing: PopupSizing {
        let size = CGSize(width: 500, height: 524)
        return PopupSizing(preferred: size, min: size, max: size)
    }
    func tile(_ c: TileContext) -> some View { CafeMixerTile(c: c) }
    func popup(_ c: PopupContext) -> some View { Console(c: c) }
}

struct Bars: View {
    let meters: MeterReading
    let levels: [Int]
    let on: Bool
    var body: some View {
        Canvas { ctx, s in
            let width = s.width / 5
            let count = max(3,Int(s.height/2.6))
            let dy = s.height / Double(count)
            for i in 0..<5 {
                let amount = on ? meters.value(i) : Double(levels[i])/100
                for j in 0..<count {
                    let active = Double(j) < Double(count)*amount
                    let color = j >= count-1 ? Color(0xff6027) : Color(0xffbd54)
                    let rect = CGRect(x: width*(Double(i)+0.1),y: s.height - dy*Double(j+1),width: width*0.8,height: dy*0.74)
                    ctx.fill(Path(roundedRect: rect,cornerRadius: 0.45),with: .color(active ? color.opacity(on ? 1 : 0.64) : Color(0x513622)))
                }
            }
        }
    }
}

struct CafeMixerTile: View {
    let c: TileContext
    @ObservedObject private var model = Mixer.shared
    var on: Bool { c.isPreview ? c.previewState != .empty : model.playing }
    var levels: [Int] { c.isPreview ? MixSettings().levels : model.settings.levels }
    var body: some View {
        let w = c.size.width, h = c.size.height
        let u = min(w,h)
        let glyph = c.tier == .glyph
        let large = h >= 46 && w/h >= 1.55
        let rim = u * 0.09
        let radius = u*0.18
        let button = max(20,min(w*0.38,h*0.65))
        ZStack {
            Walnut()
            RoundedRectangle(cornerRadius: radius*0.63).fill(Color(0x211e1a))
                .overlay(RoundedRectangle(cornerRadius: radius*0.63).strokeBorder(.black.opacity(0.7),lineWidth: 1))
                .padding(rim)
            HStack(spacing: glyph ? 0 : u*0.073) {
                if !glyph {
                    Transport(playing: on, size: button)
                        .frame(width: button,height: max(20,h*0.72))
                        .tileAction("transport", label: on ? "Pause mix" : "Play mix")
                }
                if on && !c.isPreview {
                    DMAnimation(c, fps: 9) { _ in
                        display(model.meters,large: large)
                    }
                } else {
                    display(on ? (c.previewExample == "Ocean" ? .ocean : .sample) : .init(),large: large)
                }
            }.padding(.horizontal,rim+u*0.072).padding(.vertical,rim+u*0.088)
        }
        .frame(width: w,height: h)
        .clipShape(RoundedRectangle(cornerRadius: radius))
        .overlay(RoundedRectangle(cornerRadius: radius)
            .strokeBorder(c.isPopupOpen ? Color.amber : .white.opacity(c.isHovered ? 0.84 : 0.24),lineWidth: c.isPopupOpen ? 2 : 1))
        .brightness(c.isPressed ? -0.16 : c.isHovered ? 0.08 : 0)
        .scaleEffect(c.isPressed ? 0.91 : 0.96)
        .tileValue(on ? "Playing" : "Paused")
        .task { if !c.isPreview { await model.load() } }
    }
    func display(_ meters: MeterReading, large: Bool) -> some View {
        VStack(spacing: 3) {
            if large {
                HStack(spacing: 2) {
                    ForEach(5...6,id: \.self) { i in
                        Dial(side: "").overlay(Needle(value: meters.value(i))).clipShape(RoundedRectangle(cornerRadius: 2))
                    }
                }.frame(height: c.size.height*0.36)
            }
            Bars(meters: meters,levels: levels,on: on)
        }
    }
}
