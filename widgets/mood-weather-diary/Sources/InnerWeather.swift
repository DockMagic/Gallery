import DockMagicKit
import SwiftUI

struct InnerWeather: DockWidget {
    let id = "inner-weather"
    let name = "Inner Weather"
    let symbol = "cloud.sun"
    var tileWidth: TileWidth { .wide }
    var tileChrome: TileChrome { .fullBleed }
    var handlesGlyphTier: Bool { true }
    var popupSizing: PopupSizing {
        let size = CGSize(width: 640, height: 642)
        return PopupSizing(preferred: size, min: size, max: size)
    }
    var previewStates: [PreviewState] { [.empty, .loading, .failed] }
    var previewExamples: [String] { ["Stormy", "Breezy", "Cloudy", "Rainy"] }

    func tile(_ c: TileContext) -> some View { InnerWeatherTile(c: c) }
    func popup(_ c: PopupContext) -> some View { InnerWeatherPopup(c: c) }
}

let ink = Color(red: 0.10, green: 0.20, blue: 0.29)
let muted = Color(red: 0.29, green: 0.37, blue: 0.42)
let lake = Color(red: 0.06, green: 0.38, blue: 0.42)
let rule = Color(red: 0.33, green: 0.46, blue: 0.50).opacity(0.32)
func script(_ size: CGFloat) -> Font { .custom("BradleyHandITCTT-Bold", size: size) }

struct Cotton: View {
    var body: some View {
        ZStack {
            Color(red: 0.98, green: 0.97, blue: 0.93)
            DMResources.image("cotton.png")?.resizable(resizingMode: .tile)
        }
    }
}

// The feathered front advances unevenly, then the last pigment settles at the edges.
struct Bloom: AnimatableModifier {
    var progress: CGFloat
    var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }
    func body(content: Content) -> some View {
        content.mask {
            if progress >= 1 {
                Color.white
            } else {
                GeometryReader { g in
                    let radius = max(g.size.width, g.size.height) * (0.07 + progress * 0.87)
                    ZStack {
                        ForEach(0..<5, id: \.self) { i in
                            let angle = Double(i)*1.257
                            RadialGradient(colors: [.white,.white.opacity(0.78),.clear],
                                           center: UnitPoint(x: 0.5+cos(angle)*0.18, y: 0.5+sin(angle)*0.2),
                                           startRadius: radius*0.22, endRadius: radius*(i%2 == 0 ? 1 : 0.8))
                        }
                    }
                }
            }
        }
        .saturation(1.35 - 0.35*progress)
        .scaleEffect(0.88 + 0.12*progress)
    }
}

struct Painting: View {
    let name: String
    var bloom: String = ""
    @Environment(\.accessibilityReduceMotion) private var reduce
    var body: some View {
        DMResources.image(name+".png")?.resizable().aspectRatio(100/74, contentMode: .fit)
            .keyframeAnimator(initialValue: CGFloat(1), trigger: bloom) { view, progress in
                view.modifier(Bloom(progress: reduce || bloom.isEmpty ? 1 : progress))
            } keyframes: { _ in
                MoveKeyframe(CGFloat(0))
                CubicKeyframe(CGFloat(0.5), duration: 0.4)
                CubicKeyframe(CGFloat(1), duration: 0.9)
            }
    }
}

func previewStatus(_ state: PreviewState?) -> Journal.Status {
    switch state {
    case .loading: .loading
    case .failed: .unreadable
    default: .ready
    }
}

struct InnerWeatherTile: View {
    let c: TileContext
    @ObservedObject private var journal = Journal.shared
    var body: some View {
        let status = c.isPreview ? previewStatus(c.previewState) : journal.status
        let example = Sky(rawValue: c.previewExample ?? "") ?? .sunny
        let latest = journal.diary.readings.last
        let current = c.isPreview ? (c.previewState == .empty ? nil : example) : latest?.sky
        let sky = status == .ready ? current : nil
        let title = sky?.rawValue ?? (status == .ready ? "Log sky" : status == .loading ? "Loading" : "Retry")
        WeatherFace(size: c.size, glyph: c.tier == .glyph, sky: sky, title: title,
                    bloom: c.isPreview ? "" : latest?.id.uuidString ?? "",
                    hover: c.isHovered, pressed: c.isPressed, open: c.isPopupOpen)
            .tileValue(title)
    }
}

struct WeatherFace: View {
    let size: CGSize
    let glyph: Bool
    let sky: Sky?
    let title: String
    let bloom: String
    let hover: Bool
    let pressed: Bool
    let open: Bool
    @Environment(\.accessibilityReduceMotion) private var reduce
    var body: some View {
        let w = size.width
        let h = size.height
        let inset: CGFloat = min(3, min(w,h)*0.052)
        let horizontal = w >= 1.65*h && w >= 92
        let showWord = !glyph && (horizontal || w >= 47 && h >= 30)
        let corner = RoundedRectangle(cornerRadius: min(w,h)*0.22, style: .continuous)
        let picture = Painting(name: sky?.rawValue ?? "Open", bloom: bloom)
        let compact = !horizontal && (h < 50 || w < 65)
        let fontSize = horizontal ? min(30, (w*0.60-2*inset-7)/(sky == nil ? 3.86 : 3.55)) :
            min(h*0.246, (w-2*inset-7)/3.86)
        let word = Text(title).font(compact
            ? .system(size: max(10,min(13, h*0.35, (w-2*inset-7)/3.6)), weight: .semibold).width(.condensed)
            : script(fontSize))
            .foregroundStyle(ink).lineLimit(1).minimumScaleFactor(0.96)
        ZStack {
            Cotton()
            if !showWord {
                picture.padding(min(w,h)*0.055)
            } else if horizontal {
                HStack(spacing: 0) {
                    picture.frame(width: w*0.4)
                    word.frame(maxWidth: .infinity)
                }.padding(.leading, 2).padding(.trailing, 4)
            } else {
                VStack(spacing: 0) {
                    picture.frame(height: compact ? h*0.4 : h*0.51)
                    word
                }.padding(.horizontal, 3).padding(.bottom, compact ? 1 : 2)
            }
        }
        .frame(width: w-2*inset, height: h-2*inset)
        .clipShape(corner)
        .overlay(corner.strokeBorder(lake.opacity(open ? 1 : hover ? 0.75 : 0.16),
                                     lineWidth: open ? min(2.5,h*0.05) : hover ? 1.2 : 0.7))
        .brightness(pressed ? -0.12 : hover ? 0.045 : 0)
        .scaleEffect(pressed ? 0.93 : hover ? 1.025 : 1)
        .animation(reduce ? nil : .easeOut(duration: 0.22), value: hover)
        .frame(width: w, height: h)
    }
}
