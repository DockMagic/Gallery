import DockMagicKit
import SwiftUI
import AppKit

struct WeekReview: DockWidget {
    let id = "week-review"
    let name = "Week Review"
    let symbol = "book.closed"
    var handlesGlyphTier: Bool { true }
    var tileChrome: TileChrome { .fullBleed }
    var tileWidth: TileWidth { .extraWide }
    var popupSizing: PopupSizing {
        PopupSizing(preferred: CGSize(width: 524, height: 492),
                    min: CGSize(width: 476, height: 460), max: CGSize(width: 608, height: 570))
    }
    var previewStates: [PreviewState] { [.empty, .loading, .failed] }
    var previewExamples: [String] { ["Issues", "Problems", "Lessons", "Energy", "Priorities", "Reader", "Empty archive"] }
    func tile(_ c: TileContext) -> some View { ReviewTile(c: c) }
    func popup(_ c: PopupContext) -> some View { ReviewPopup(c: c) }
}

struct ReviewTile: View {
    let c: TileContext
    @ObservedObject private var store = ReviewStore.shared
    @Environment(\.accessibilityReduceMotion) var reduce
    var body: some View {
        let width = c.size.width, height = c.size.height
        let wide = width >= height*1.7
        let compact = height < (wide ? 51 : 63) || width < 70
        let tiny = c.tier == .glyph && !wide
        let loading = c.isPreview ? c.previewState == .loading : !store.ready && !store.loadError
        let failed = c.isPreview ? c.previewState == .failed : store.loadError || store.saveError
        let focus = store.book.priority(store.current)
        let goal = c.isPreview ? (c.previewState == .empty ? "" : "Ship draft") : focus.value
        let empty = goal.isEmpty || failed || loading
        let title = failed ? "Retry" : loading ? (wide ? "Opening" : "Wait") : empty ? (!wide && compact ? "Start" : "Review") : goal
        let label = failed ? "Notes" : loading ? "Journal" : empty ? "This week" : c.isPreview ? "Next week" : focus.when
        let hot = c.isPopupOpen || c.isPressed
        let accent = hot ? paper : tomato
        let radius = min(height, width)*0.16
        let inset = wide ? max(5,height*0.15) : max(4,width*0.08)
        Group {
            if tiny {
                Image(systemName: failed ? "exclamationmark.circle" : loading ? "book.closed.fill" : empty ? "book.pages" : "flag.fill")
                    .font(.system(size: max(13, height*0.56), weight: .medium)).foregroundStyle(accent)
            } else if compact {
                let showIcon = wide && width >= 115
                let room = width - 2*inset - (showIcon ? height*0.45+6 : 0) - 4
                HStack(spacing: 5) {
                    if showIcon {
                        Image(systemName: empty ? "book.closed.fill" : "flag.fill").foregroundStyle(accent)
                            .font(.system(size: height*0.31))
                    }
                    TileWords(value: title, width: room, maxSize: wide ? height*0.44 : min(17,height*0.44), lines: 1)
                }.foregroundStyle(showIcon ? (hot ? paper : ink) : accent)
            } else {
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 4) {
                        if wide { Image(systemName: empty ? "book.closed.fill" : "flag.fill") }
                        Text(label).lineLimit(1)
                    }.font(.system(size: max(11, min(width*0.134,height*0.185)), weight: .bold)).foregroundStyle(accent)
                    TileWords(value: title, width: width-2*inset-5,
                              maxSize: wide ? height*0.40 : min((height-26)/2.3,width*0.235), lines: wide ? 1 : 2)
                }.frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .foregroundStyle(hot ? paper : ink)
        .padding(.horizontal, inset)
        .padding(.vertical, 4)
        .frame(width: width-2, height: height-2)
        .background(hot ? tomato : paper, in: RoundedRectangle(cornerRadius: radius))
        .overlay(RoundedRectangle(cornerRadius: radius).strokeBorder(tomato, lineWidth: c.isHovered && !hot ? 2 : 0))
        .scaleEffect(c.isPressed ? 0.92 : 1)
        .frame(width: width, height: height)
        .animation(reduce ? nil : .easeOut(duration: 0.16), value: [c.isHovered,c.isPressed,c.isPopupOpen])
        .help(empty ? "Week Review" : label + ": " + goal)
        .tileValue(empty ? title : label + ": " + goal)
        .task { if !c.isPreview { await store.load() } }
    }
}

// Keep the natural opening words at a readable size. The full priority remains
// available to accessibility and in the review.
struct TileWords: View {
    let value: String
    let width: CGFloat
    let maxSize: CGFloat
    let lines: Int
    func fitted() -> (String, CGFloat) {
        let minimum = min(maxSize, max(lines == 1 ? (maxSize >= 20 ? 17 : 13) : 16, floor(maxSize*0.72)))
        let words = value.prefix(160).split(whereSeparator: { $0.isWhitespace }).map(String.init)
        for size in stride(from: floor(maxSize), through: floor(minimum), by: -1) {
            let font = NSFont(name: "Georgia-Bold", size: size) ?? NSFont.boldSystemFont(ofSize: size)
            func fits(_ t: String) -> Bool { (t as NSString).size(withAttributes: [.font: font]).width <= width }
            var parts = [String]()
            for word in words {
                if let last = parts.last, fits(last+" "+word) {
                    parts[parts.count-1] += " "+word
                } else if parts.count < lines && fits(word) {
                    parts.append(word)
                } else {
                    if size > floor(minimum) { break }
                    if parts.isEmpty {
                        var prefix = ""
                        for ch in word {
                            if !fits(prefix+String(ch)+"…") { break }
                            prefix.append(ch)
                        }
                        return (prefix.isEmpty ? "1" : prefix+"…", size)
                    }
                    return (parts.joined(separator: "\n"), size)
                }
            }
            if parts.joined(separator: " ") == words.joined(separator: " ") {
                return (parts.joined(separator: "\n"), size)
            }
        }
        return (value, minimum)
    }
    var body: some View {
        let result = fitted()
        Text(result.0).font(headline(result.1)).lineLimit(lines).fixedSize()
    }
}
