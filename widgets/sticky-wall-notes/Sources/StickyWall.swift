import DockMagicKit
import SwiftUI
import AppKit

struct StickyWall: DockWidget {
    let id = "sticky-wall"
    let name = "Sticky Wall"
    let symbol = "note.text"
    var handlesGlyphTier: Bool { true }
    var tileWidth: TileWidth { .wide }
    var tileChrome: TileChrome { .fullBleed }
    var popupSizing: PopupSizing {
        PopupSizing(preferred: CGSize(width: 720, height: 620), min: CGSize(width: 610, height: 540), max: CGSize(width:720,height:700))
    }
    var previewStates: [PreviewState] { [.empty,.loading,.failed] }
    var previewExamples: [String] { ["Bin","Editing","Search"] }
    func tile(_ c: TileContext) -> some View { WallTile(c:c) }
    func popup(_ c: PopupContext) -> some View { WallPopup(c:c) }
}


struct TileType {
    let size: CGSize
    let count: String
    let label: String
    let full: Bool
    let pad: CGFloat
    let numberSize: CGFloat
    let labelSize: CGFloat
    let showLabel: Bool
    let lineSize: CGFloat
    let line: String

    static func width(_ text: String, _ size: CGFloat, _ weight: NSFont.Weight) -> CGFloat {
        let face = NSFont.systemFont(ofSize:size,weight:weight)
        let font = NSFont(descriptor:face.fontDescriptor.withDesign(.rounded) ?? face.fontDescriptor,size:size) ?? face
        return ceil((text as NSString).size(withAttributes:[.font:font]).width)
    }

    static func fit(_ text: String, width available: CGFloat, font: CGFloat) -> String {
        let words = text.split(whereSeparator: { $0.isWhitespace })
        var line = ""
        for word in words.prefix(5) {
            let next = line.isEmpty ? String(word) : line + " " + word
            if width(next,font,.semibold) > available { break }
            line = next
        }
        if line.isEmpty, let first = words.first {
            for ch in first {
                if width(line+String(ch)+"…",font,.semibold) > available { break }
                line.append(ch)
            }
            if !line.isEmpty { line += "…" }
        }
        return line
    }

    init(size: CGSize, board: Board) {
        self.size = size
        let w = size.width, h = size.height
        let n = board.visible.count
        label = n == 1 ? "note" : "notes"
        full = h >= 47 && w >= 60
        pad = min(10,max(3,h*0.105))
        let available = w-2*pad-6
        let raw = String(n)
        let minimum: CGFloat = full ? 17 : h >= 30 ? 13 : 11
        count = CGFloat(raw.count)*minimum*0.69 <= available ? raw : "99+"
        let digits = CGFloat(count.count)*0.69
        let target = min(h*(full ? 0.39:0.52),available/digits)
        labelSize = full ? min(16,max(10.5,h*0.203)) : 10
        let free = available-Self.width(label,labelSize,.bold)-3
        showLabel = h >= 30 && free >= minimum*digits
        numberSize = max(minimum,min(target,showLabel ? free/digits:target))
        let preferred = max(10.5,min(16,h*0.20,w*0.137))
        let pin = board.pinned
        let words = pin?.text.trimmingCharacters(in:.whitespacesAndNewlines).split(whereSeparator: { $0.isNewline }).first.map(String.init)
        let title = pin == nil ? (n==0 ? "Start here" : board.name) : words ?? "Blank note"
        let room = available-5
        let natural = Self.fit(title,width:room,font:preferred)
        let compact = Self.fit(title,width:room,font:10.5)
        let useCompact = !natural.contains(" ") && compact.contains(" ")
        lineSize = useCompact ? 10.5 : preferred
        line = useCompact ? compact : natural
    }
}

struct WallTile: View {
    let c: TileContext
    @ObservedObject var store = WallStore.shared
    @Environment(\.accessibilityReduceMotion) var reduce
    var body: some View {
        let board = c.isPreview ? (c.previewState == .empty ? Wall().board : Wall.sample.board) : store.wall.board
        let phase: WallPhase = c.isPreview ? (c.previewState == .loading ? .loading : c.previewState == .failed ? .failed : .ready) : store.phase
        let v = TileType(size:c.size,board:board)
        let w = c.size.width, h = c.size.height
        let shape = RoundedRectangle(cornerRadius:min(h,w)*0.20,style:.continuous)
        let state = phase == .loading ? "Loading" : "Retry"
        let pad = v.pad
        ZStack {
            Cork()
            Sheet(paper:board.pinned?.color ?? .lemon,fold:min(8,h*0.13),small:true)
                .padding(.horizontal,pad+1).padding(.vertical,pad)
                .rotationEffect(.degrees(c.isHovered ? 0 : -2.2))
                .shadow(color:.black.opacity(0.38),radius:1.5,y:1.5)
            if phase == .ready {
                VStack(spacing:0) {
                    HStack(alignment:.firstTextBaseline,spacing:2) {
                        Text(v.count).font(.system(size:v.numberSize,weight:.heavy,design:.rounded)).monospacedDigit()
                        if v.showLabel {
                            Text(v.label).font(.system(size:v.labelSize,weight:.bold,design:.rounded))
                        }
                    }
                    if v.full {
                        Text(v.line).font(.system(size:v.lineSize,weight:.semibold,design:.rounded))
                    }
                }.fixedSize()
            } else {
                let stacked = w < 99 && w >= 74 && h >= 55
                let layout = stacked ? AnyLayout(VStackLayout(spacing:2)) : AnyLayout(HStackLayout(spacing:4))
                layout {
                    Image(systemName:phase == .loading ? "hourglass" : "exclamationmark.triangle.fill")
                        .font(.system(size:min(17,h*0.44),weight:.bold))
                    if w >= 99 || stacked { Text(state).font(.system(size:11,weight:.bold)) }
                }
            }
            if w >= 54 && h >= 31 {
                PushPin(size:min(12,h*0.17))
                    .position(x:w-pad*1.8-4,y:pad*1.36)
            }
        }
        .foregroundStyle(Color.ink)
        .frame(width:w,height:h)
        .clipShape(shape)
        .overlay(shape.strokeBorder(c.isPopupOpen ? Color.butter : .white.opacity(c.isHovered ? 0.94 : 0.32),lineWidth:c.isPopupOpen || c.isHovered ? 2 : 0.7))
        .brightness(c.isPressed ? -0.14 : c.isHovered ? 0.07 : 0)
        .scaleEffect(c.isPressed ? 0.93 : 1)
        .animation(reduce ? nil : .easeOut(duration:0.14),value:c.isHovered)
        .tileValue(phase == .ready ? "\(board.visible.count) \(v.label). \(board.pinned?.snippet ?? board.name)" : state)
    }
}
