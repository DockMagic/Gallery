import SwiftUI
import DockMagicKit

struct SnippetDrawers: DockWidget {
    let id = "snippet-drawers"
    let name = "Snippet Drawers"
    let symbol = "archivebox.fill"
    var tileWidth: TileWidth { .extraWide }
    var tileChrome: TileChrome { .fullBleed }
    var handlesGlyphTier: Bool { true }
    var previewStates: [PreviewState] { [.empty, .loading, .failed] }
    var previewExamples: [String] { ["Edit drawer", "No matches", "Copying"] }
    var popupSizing: PopupSizing {
        let size = CGSize(width: 572, height: 484)
        return PopupSizing(preferred: size, min: CGSize(width: 398, height: 426), max: size)
    }
    func tile(_ c: TileContext) -> some View { CabinetTile(c: c) }
    func popup(_ c: PopupContext) -> some View { CabinetPopup(c: c) }
}

struct Presentation {
    var book: Cabinet
    var phase: CabinetPhase
    init(_ store: DrawerStore, _ preview: Bool, _ state: PreviewState?, _ example: String?) {
        if preview {
            phase = state == .loading ? .loading : state == .failed ? .failed : .ready
            book = phase == .ready && state != .empty ? .example : Cabinet()
            if example == "Copying" { book.last = book.star }
            if example == "Edit drawer" { book.draft = book.items.first }
        } else {
            phase = store.phase
            book = store.book
        }
    }
    func label(brief: Bool) -> String {
        switch phase {
        case .failed: return "Retry"
        case .loading: return brief ? "Wait" : "Loading"
        case .ready:
            return book.recent?.title ?? book.favourite?.title ?? (brief ? "Add" : "Add one")
        }
    }
}

struct MiniDrawer: View {
    var starred = false
    var success = false
    var trigger: UUID?
    var preview = false
    var body: some View {
        GeometryReader { geo in
            let h = geo.size.height, w = geo.size.width
            DrawerFront(seed: 4).overlay {
                if (starred || success) && h >= 8.5 {
                    Image(systemName: success ? "checkmark" : "star.fill")
                        .font(.system(size: max(10, min(w, h) * 0.40), weight: .bold))
                        .foregroundStyle(wash(0xffecaa,0xe9ad4f))
                        .shadow(color: .black, radius: 1, y: 1)
                } else {
                    Pull().frame(width: min(w * 0.76, h * 1.8), height: min(h * 0.58, w * 0.3))
                }
            }
        }
        .modifier(CopyMotion(trigger: trigger, preview: preview, miniature: true))
    }
}

struct CabinetTile: View {
    let c: TileContext
    @ObservedObject private var store = DrawerStore.shared
    @Environment(\.accessibilityReduceMotion) private var reduce
    var body: some View {
        let display = Presentation(store, c.isPreview, c.previewState, c.previewExample)
        let w = c.size.width, h = c.size.height
        let tiny = c.tier == .glyph
        let wide = w > h * 1.75 && w >= 72
        let margin: CGFloat = h < 36 ? 1 : 2.5
        let inside = h - 2 * margin - 3
        let action = max(20, inside * 0.416)
        let failed = !c.isPreview && store.feedback == "Copy failed"
        let label = failed ? "Retry" : display.label(brief: w < 135)
        let copied = !tiny && !c.isPreview && store.feedback == "Copied"
        let rim = RoundedRectangle(cornerRadius: max(4, min(9,h * 0.12)))
        let fontSize = max(tiny ? 11 : c.tier == .full ? 17 : 13, min(h * (wide ? 0.41 : 0.29), w * 0.31))
        let badge = Tag(title: label, size: fontSize, small: !wide || h < 55 || w < 200)
        let face = DrawerFront().overlay {
            badge.padding(.horizontal, max(1, w * 0.035))
                .padding(.vertical, max(1, h * 0.04))
        }
        let quick = MiniDrawer(starred: !tiny && display.book.favourite != nil,
                               success: copied && (reduce || store.copied?.source != .tile),
                               trigger: tiny || c.isPreview ? nil : store.copied?.trigger(.tile, drawer: display.book.favourite?.id),
                               preview: !tiny && c.isPreview && c.previewExample == "Copying")
        Group {
            if wide {
                HStack(spacing: 1.5) {
                    face
                    VStack(spacing: 1) {
                        quickAction(quick, display.book.favourite)
                            .frame(height: inside - action > 12 ? action : inside)
                        if inside - action > 12 { MiniDrawer() }
                    }.frame(width: max(22, w * 0.27))
                }
            } else if tiny || inside < 36 {
                VStack(spacing: 1) {
                    if tiny {
                        RoundedRectangle(cornerRadius: 3).fill(wash(0x83411e,0x50230f)).overlay {
                            Inscription(title: label, size: 11, printed: true)
                                .foregroundStyle(Color.cream).padding(.horizontal, 0.5)
                        }
                    } else {
                        HStack(spacing: 1) { quick; MiniDrawer() }
                        badge.frame(height: max(15, inside * 0.56))
                    }
                }
                .overlay(alignment: .topLeading) {
                    if !tiny, let item = display.book.favourite {
                        Color.clear.frame(width: max(20, (w - 2 * margin - 4) / 2), height: 20)
                            .tileAction("favourite", label: "Copy favourite, " + item.title)
                    }
                }
            } else {
                VStack(spacing: 1) {
                    HStack(spacing: 1) {
                        quickAction(quick, display.book.favourite)
                        MiniDrawer()
                    }.frame(height: min(action, inside - 15))
                    if inside > 51 { face } else { badge }
                }
            }
        }
        .padding(1.5)
        .background(Color.recess, in: rim)
        .overlay(rim.strokeBorder(c.isPopupOpen ? Color.gold : Color(wood: 0xb97a49), lineWidth: c.isPopupOpen ? 2 : 0.8))
        .brightness(c.isPressed ? -0.14 : c.isHovered ? 0.11 : 0)
        .scaleEffect(c.isPressed ? 0.945 : 1)
        .padding(margin)
        .frame(width: w, height: h)
        .animation(reduce ? nil : .easeOut(duration: 0.16), value: c.isHovered)
        .animation(reduce ? nil : .easeOut(duration: 0.12), value: c.isPressed)
        .animation(reduce ? nil : .easeInOut(duration: 0.2), value: copied)
        .tileValue(display.label(brief: false))
    }

    @ViewBuilder func quickAction(_ view: MiniDrawer, _ favourite: Drawer?) -> some View {
        if let favourite, c.tier != .glyph {
            view.tileAction("favourite", label: "Copy favourite, " + favourite.title)
        } else { view }
    }
}
