import DockMagicKit
import SwiftUI

struct TempoLadder: DockWidget {
    let id = "tempo-ladder"
    let name = "Tempo Ladder"
    let symbol = "metronome"
    var handlesGlyphTier: Bool { true }
    var tileWidth: TileWidth { .extraWide }
    var tileChrome: TileChrome { .fullBleed }
    var popupSizing: PopupSizing {
        let size = CGSize(width: 404, height: 570)
        return PopupSizing(preferred: size, min: size, max: size)
    }
    var previewStates: [PreviewState] { [.empty, .loading, .failed] }
    var previewExamples: [String] { ["At goal", "Fast tempo", "Edit", "Newly saved", "Playing", "Unsaved"] }
    func tile(_ c: TileContext) -> some View { LadderTile(c: c) }
    func popup(_ c: PopupContext) -> some View { LadderPopup(c: c) }
}

extension Studio {
    func shown(preview: Bool, state: PreviewState?, example: String?) -> (Notebook, Phase) {
        if !preview { return (book, phase) }
        if state == .failed { return (Notebook(), .unreadable) }
        if state == .loading { return (Notebook(), .loading) }
        return (Self.example(example, empty: state == .empty), example == "Unsaved" ? .unsaved : .ready)
    }
}

struct LadderTile: View {
    let c: TileContext
    @ObservedObject var studio = Studio.shared
    var w: CGFloat { c.size.width }
    var h: CGFloat { c.size.height }
    var bottom: Bool { c.edge == .bottom }
    var full: Bool { c.tier == .full }
    var tiny: Bool { c.tier == .glyph }

    func digits(_ p: Passage, size: CGFloat, unit: Bool) -> some View {
        let narrow = (bottom && h < 40) || (!bottom && !full && !tiny)
        let three = p.tempo >= 100
        let fontSize = !bottom && narrow && three ? max(13, (w - 29) / 1.88) : size
        return HStack(alignment: .firstTextBaseline, spacing: narrow ? 2 : 3) {
            Text(String(p.tempo))
                .font(.system(size: min(size, fontSize), weight: .bold, design: narrow && three ? .default : .serif))
                .fontWidth(narrow && three ? .condensed : .standard)
                .monospacedDigit()
            if unit {
                Text("BPM").font(.system(size: max(10, size * 0.36), weight: .bold))
                    .fontWidth(narrow ? .compressed : .standard)
                    .fixedSize()
            }
        }
    }

    @ViewBuilder func content(_ p: Passage?, phase: Phase) -> some View {
        let failed = phase == .unreadable
        let status = failed ? "Read error" : phase == .loading ? "Loading" : "Add passage"
        let short = failed ? "Error" : phase == .loading ? "Load" : "New"
        let art = Instrument(tempo: p?.tempo ?? 60, playing: studio.playing && !c.isPreview,
                             tile: c, previewSwing: c.isPreview ? -0.76 : 0)
        if bottom {
            HStack(spacing: h * 0.09) {
                art.frame(width: h * (tiny ? 0.67 : 0.78), height: h * 0.95)
                if let p {
                    VStack(alignment: .leading, spacing: 0) {
                        digits(p, size: h * (tiny ? 0.46 : 0.50), unit: true)
                        Text(phase == .unsaved ? "Unsaved" : "Goal \(p.settings.goal)")
                            .font(.system(size: max(10, h * 0.22), weight: .semibold))
                            .foregroundStyle(Color.gold)
                    }
                } else {
                    VStack(alignment: .leading, spacing: 1) {
                        if h >= 43 {
                            Text("Tempo Ladder").font(.system(size: h * 0.23, weight: .bold, design: .serif))
                        }
                        Text(status).font(.system(size: max(10, h * 0.22), weight: .semibold)).foregroundStyle(Color.gold)
                            .fontWidth(h < 43 ? .condensed : .standard)
                    }
                }
            }
        } else if let p {
            VStack(spacing: 0) {
                if full { art.frame(height: h * 0.42) }
                digits(p, size: h * (tiny ? 0.49 : full ? 0.27 : 0.45), unit: !tiny)
                Text(tiny ? "BPM" : phase == .unsaved ? "Unsaved" : "Goal \(p.settings.goal)")
                    .font(.system(size: max(10, h * 0.16), weight: .semibold)).foregroundStyle(Color.gold)
            }
        } else {
            VStack(spacing: 0) {
                if !tiny { art.frame(height: h * (full ? 0.64 : 0.50)) }
                if phase == .loading && tiny {
                    Image(systemName: "hourglass")
                } else {
                    Text(tiny || (w < 66 && failed) ? short : w < 66 && phase == .ready ? "Set up" : status)
                        .font(.system(size: max(10, h * 0.17), weight: .semibold))
                        .fontWidth(.condensed)
                }
            }
        }
    }

    var body: some View {
        let (book, phase) = studio.shown(preview: c.isPreview, state: c.previewState, example: c.previewExample)
        let shape = RoundedRectangle(cornerRadius: min(w,h)*0.22, style: .continuous)
        let value = book.current.map { "\($0.tempo) BPM, goal \($0.settings.goal)" } ??
            (phase == .loading ? "Loading" : phase == .unreadable ? "Read error" : "Add passage")
        ZStack {
            shape.fill(LinearGradient(colors: [Color(0x58321F), Color(0x301E17), Color(0x1E1513)], startPoint: .topLeading, endPoint: .bottomTrailing))
            shape.fill(Color.gold.opacity(c.isPressed ? 0.26 : c.isHovered ? 0.13 : 0))
            shape.strokeBorder(Color.gold.opacity(c.isPopupOpen ? 1 : c.isHovered ? 0.8 : 0.43), lineWidth: c.isPopupOpen ? 2 : 0.85)
            content(book.current, phase: phase)
                .foregroundStyle(Color.ivory).lineLimit(1).minimumScaleFactor(0.87)
                .padding(.horizontal, 4)
        }
        .frame(width: w,height: h)
        .scaleEffect(c.isPressed ? 0.94 : 1)
        .tileValue(value)
    }
}
