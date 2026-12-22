import DockMagicKit
import SwiftUI

struct GradientPour: DockWidget {
    let id = "gradient-pour"
    let name = "Gradient Pour"
    let symbol = "drop.fill"
    var tileWidth: TileWidth { .wide }
    var tileChrome: TileChrome { .fullBleed }
    var handlesGlyphTier: Bool { true }
    var popupSizing: PopupSizing {
        PopupSizing(preferred: CGSize(width: 570, height: 570), min: CGSize(width: 510, height: 496), max: CGSize(width: 720, height: 700))
    }
    var previewStates: [PreviewState] { [.empty, .loading, .failed] }
    var previewExamples: [String] { ["Linear", "Radial", "PNG size", "Edit colour"] }
    func tile(_ c: TileContext) -> some View { PourTile(c: c) }
    func popup(_ c: PopupContext) -> some View { Workshop(c: c) }
}

extension Mix {
    static func example(_ name: String?) -> Self {
        var mix = start
        switch name {
        case "Linear":
            mix.style = .linear
            mix.drops = [Drop(0x18248f,0.07,0.40), Drop(0x3e93ff,0.46,0.63), Drop(0x73ffda,0.90,0.3)]
        case "Radial":
            mix.style = .radial
            mix.drops = [Drop(0xfff79c,0.39,0.53), Drop(0xff7954,0.22,0.33), Drop(0xfa3087,0.82,0.78), Drop(0x6724be,0.94,0.15)]
        default: break
        }
        return mix
    }
}

struct Bead: View {
    let rgb: Int
    let size: CGFloat
    var body: some View {
        let paint = rgb.ink
        ZStack {
            Circle().fill(paint)
            Circle().fill(RadialGradient(stops: [
                .init(color: .white.opacity(0.27), location: 0),
                .init(color: .white.opacity(0), location: 0.4),
                .init(color: .black.opacity(0.22), location: 0.78),
                .init(color: .black.opacity(0.05), location: 1)
            ], center: UnitPoint(x: 0.38, y: 0.34), startRadius: 0, endRadius: size * 0.65))
            Circle().trim(from: 0.09, to: 0.38)
                .stroke(.white.opacity(0.52), style: StrokeStyle(lineWidth: size * 0.058, lineCap: .round))
                .padding(size * 0.09).blur(radius: size * 0.042)
            Ellipse().fill(LinearGradient(colors: [.white,.white.opacity(0.28)], startPoint: .top, endPoint: .bottom))
                .frame(width: size * 0.44, height: size * 0.21).rotationEffect(.degrees(-27))
                .offset(x: -size * 0.13, y: -size * 0.24)
            Circle().fill(.white.opacity(0.88)).frame(width: size * 0.09)
                .offset(x: size * 0.18, y: -size * 0.31)
            Circle().strokeBorder(.black.opacity(0.09), lineWidth: 0.7)
        }
        .frame(width: size, height: size)
        .compositingGroup()
        .shadow(color: .black.opacity(0.25), radius: size * 0.075, x: size * 0.015, y: size * 0.07)
    }
}

struct PourTile: View {
    let c: TileContext
    @ObservedObject var studio = Studio.shared
    var body: some View {
        let mix = c.isPreview ? Mix.example(c.previewExample) : studio.book.mix
        let s = min(c.size.width,c.size.height)
        let shape = RoundedRectangle(cornerRadius: s * 0.22, style: .continuous)
        ZStack {
            // The soft wash needs only a small bitmap. Keep the beads and rim at full resolution.
            DMAnimation(c, fps: 6) { seconds in
                let paint = c.isPreview ? mix : mix.drifting(seconds)
                let width = Int(min(256, ceil(c.size.width * 2)))
                let height = Int(min(144, ceil(c.size.height * 2)))
                if let image = paint.bitmap(width, height) {
                    Image(decorative: image, scale: 1).resizable().interpolation(.medium)
                } else {
                    Wash(mix: paint)
                }
            }
            if c.isHovered { Color.white.opacity(0.12) }
            if c.isPressed { Color.black.opacity(0.22) }
            Bead(rgb: mix.drops.last!.rgb, size: s * (c.tier == .glyph ? 0.43 : 0.36))
                .position(x: c.size.width - s * 0.35, y: c.size.height - s * 0.34)
            if c.tier != .glyph {
                Bead(rgb: mix.drops[0].rgb, size: s * 0.17)
                    .position(x: c.size.width - s * 0.66, y: c.size.height - s * 0.25)
            }
        }
        .frame(width: c.size.width, height: c.size.height)
        .clipShape(shape)
        .overlay(shape.strokeBorder(.white.opacity(c.isPopupOpen ? 1 : c.isHovered ? 0.92 : 0.56),
                                    lineWidth: c.isPopupOpen ? 2.5 : c.isHovered ? 1.6 : 0.8))
        .scaleEffect(c.isPressed ? 0.94 : 1)
        .tileValue("\(mix.style.rawValue) gradient, \(mix.drops.count) colours")
        .task { if !c.isPreview { await studio.load() } }
    }
}
