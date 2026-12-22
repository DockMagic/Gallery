import DockMagicKit
import SwiftUI

struct OrbitCities: DockWidget {
    let id = "orbit-cities"
    let name = "Orbit Cities"
    let symbol = "globe"
    var handlesGlyphTier: Bool { true }
    var tileWidth: TileWidth { .wide }
    var tileChrome: TileChrome { .fullBleed }
    var popupSizing: PopupSizing {
        let size = CGSize(width: 694, height: 514)
        return PopupSizing(preferred: size, min: size, max: size)
    }
    var previewStates: [PreviewState] { [.empty] }
    var previewExamples: [String] { ["Adding cities","Meeting • midnight","Shared hours","Winter"] }

    func tile(_ c: TileContext) -> some View { OrbitCitiesTile(c: c) }
    func popup(_ c: PopupContext) -> some View { OrbitCitiesPopup(c: c) }
}

func exampleSelection(_ example: String?) -> Selection {
    if example == "Winter" {
        return Selection(["WAS","TOS","SGN","AKL","HNL","KTM","KIR"])
    }
    if example == "Shared hours" {
        return Selection(["SGN","HAN","BKK","PNH","JKT","SIN","TPE","SHA","HKG","KUL","TYO","SEL"])
    }
    return Selection(["SFO","NYC","LON","DEL","TYO"], pin: example == "Meeting • midnight" ? "TYO" : "LON")
}

struct OrbitCitiesTile: View {
    let c: TileContext
    @ObservedObject private var model = Atlas.shared
    @Environment(\.accessibilityReduceMotion) private var reduced

    var body: some View {
        TimelineView(.everyMinute) { tick in
            let sample = c.previewState == .empty ? Selection() : exampleSelection(c.previewExample)
            let selection = c.isPreview ? sample : model.selection
            let date = c.isPreview ? Clock.preview(c.previewExample) : Clock.minute(tick.date)
            let sun = Sun(date)
            let item = selection.pinned.flatMap { City.byID[$0] }.map { Reading($0,date,sun) }
            face(item,sun: sun)
                .tileValue(item.map { "\($0.city.name), \($0.local.time), \($0.day ? "day" : "night")" } ?? "Add a city")
        }
        .task { if !c.isPreview { await model.load() } }
    }

    func face(_ item: Reading?, sun: Sun) -> some View {
        let w = c.size.width
        let h = c.size.height
        let s = min(w,h)
        let expanded = w / h >= 1.8 && c.tier == .full
        let tiny = w < 43
        let r = s * 0.215
        let open = c.isPopupOpen
        let tint: Color = item?.day == false ? .patina : .gold
        let ready = c.isPreview || model.ready
        return ZStack {
            RoundedRectangle(cornerRadius: r)
                .fill(LinearGradient(colors: [c.isHovered ? Color(ink: 0x29526a) : open ? Color(ink: 0x1a494f) : .navy,.midnight], startPoint: .topLeading,endPoint: .bottomTrailing))
            RoundedRectangle(cornerRadius: r)
                .strokeBorder(open ? Color.patina : c.isHovered ? Color.paper : Color.gold.opacity(0.76),lineWidth: open ? 2 : 1)
            if let item {
                HStack(spacing: s * 0.05) {
                    if expanded {
                        miniature(sun).frame(width: s * 0.75,height: s * 0.75)
                    }
                    VStack(spacing: h * 0.012) {
                        HStack(spacing: s * (tiny ? 0.045 : 0.06)) {
                            Image(systemName: item.day ? "sun.max.fill" : "moon.stars.fill")
                            Text(item.id).tracking(tiny ? 0 : s * 0.018)
                        }
                        .font(.system(size: max(8, s * (expanded ? 0.21 : 0.23)),weight: .bold,design: .monospaced))
                        .foregroundColor(tint)
                        Text(item.local.time)
                            .font(.system(size: max(11, s * (expanded ? 0.365 : 0.42)),weight: .semibold, design: .serif))
                            .monospacedDigit().foregroundColor(.paper)
                            .minimumScaleFactor(0.65)
                    }
                    .frame(maxWidth: expanded ? w - s * 1.04 : w - 8)
                }
            } else if c.edge == .bottom && w/h > 1.6 {
                HStack(spacing: 0.08 * s) {
                    miniature(sun).frame(width: 0.62*s,height: 0.62*s)
                    if ready {
                        Text("+ City").font(.system(size: s * 0.34, weight: .semibold, design: .serif))
                    } else {
                        Text(model.error == nil ? "…" : "!").font(.headline)
                    }
                }.foregroundColor(.gold)
            } else {
                let diameter = s * 0.84
                let badge = max(9, s * 0.32)
                miniature(sun)
                    .frame(width: diameter, height: diameter)
                    .overlay(alignment: .bottomTrailing) {
                        Image(systemName: ready ? "plus" : model.error == nil ? "ellipsis" : "exclamationmark")
                            .font(.system(size: badge * 0.62, weight: .heavy))
                            .foregroundColor(.midnight)
                            .frame(width: badge, height: badge)
                            .background(Circle().fill(Color.brass))
                            .overlay(Circle().stroke(Color.midnight, lineWidth: max(1, s * 0.025)))
                            .offset(x: s * 0.065)
                    }
                    .offset(x: -s * 0.0325)
            }
        }
        .frame(width: w, height: h)
        .brightness(c.isPressed ? -0.15 : 0)
        .scaleEffect(c.isPressed ? 0.93 : 1)
        .animation(reduced ? nil : .easeOut(duration: 0.16), value: c.isHovered)
    }

    func miniature(_ sun: Sun) -> some View {
        Canvas { g,size in
            let r = size.width/2
            g.translateBy(x: r, y: r)
            Globe.draw(g, sun: sun, radius: r * 0.8, miniature: true)
            g.stroke(disc(r * 0.82), with: .color(.gold), lineWidth: 1)
            for i in 0..<24 {
                let a = Double(i) * Clock.turn / 24
                g.stroke(line(point(0.88*r,a), point((i % 3 == 0 ? 1 : 0.94)*r,a)), with: .color(.gold),lineWidth: 1)
            }
        }
    }
}
