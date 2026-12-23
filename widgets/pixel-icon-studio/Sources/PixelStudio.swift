import DockMagicKit
import SwiftUI

struct PixelStudio: DockWidget {
    let id = "pixel-studio"
    let name = "Pixel Studio"
    let symbol = "pencil.and.scribble"
    var tileChrome: TileChrome { .fullBleed }
    var handlesGlyphTier: Bool { true }
    var popupSizing: PopupSizing {
        let size = CGSize(width: 592, height: 576)
        return PopupSizing(preferred: size, min: size, max: size)
    }
    var previewStates: [PreviewState] { [.empty, .loading, .failed] }
    var previewExamples: [String] { ["Gallery", "Edit color", "Frames"] }
    func tile(_ c: TileContext) -> some View { StudioTile(c: c) }
    func popup(_ c: PopupContext) -> some View { Workbench(c: c) }
}

extension Sheet {
    static func sprite(_ lines: [String]) -> [UInt8] {
        lines.flatMap { row in row.map { UInt8($0.hexDigitValue ?? 0) } }
    }
    static let pencil = sprite([
        "................",
        "..........66....",
        "...8.....6ff6...",
        "..848...4366.6..",
        "...8...78336....",
        "......78753.....",
        ".....78756......",
        "....78756.......",
        "...78756....b...",
        "..48756....b4b..",
        "..f456......b...",
        ".4ff6...........",
        ".33f............",
        ".3.....6666666..",
        "................",
        "................"
    ])
    static let kitten: Sheet = {
        let face = sprite([
            "................",
            "................",
            "..77........77..",
            "..787......787..",
            "..7f87777778f7..",
            "..7f77677677f7..",
            ".78777677677776.",
            ".87777777777776.",
            ".77417777741776.",
            ".77117744711776.",
            ".7ff74455447ff6.",
            ".67444144144466.",
            "..664441144466..",
            "....66666666....",
            "................",
            "................"
        ])
        var cat = Sheet()
        cat.name = "Marmalade"
        cat.frames = (0..<8).map { step in
            var cells = face
            if step == 5 {
                for x in [3,4,10,11] {
                    cells[128+x] = 7
                    cells[144+x] = 1
                }
            }
            if step == 2 || step == 3 {
                cells.removeFirst(16)
                cells += Array(repeating: 0, count: 16)
            }
            for (x,y,phase) in [(1,2,0),(14,13,4)] {
                let i = y * 16 + x
                let tick = (phase + step) % 8
                if tick < 6 { cells[i] = tick < 3 ? 4 : 8 }
                if tick == 1 || tick == 2 {
                    for d in [-16,-1,1,16] { cells[i+d] = 8 }
                }
            }
            return cells
        }
        return cat
    }()
}

let ink = Color(rgb: 0x25283A)
let screen = Color(rgb: 0x292E44)
let cream = Color(rgb: 0xFFF9ED)
let orange = Color(rgb: 0xFF7946)
let mint = Color(rgb: 0x5EE0BE)

struct Pixels: View {
    let cells: [UInt8]
    let palette: [Int]
    var ghost: [UInt8]? = nil
    var grid = false
    var checker = false
    var body: some View {
        Canvas { ctx, size in
            let unit = min(size.width, size.height) / 16
            func rect(_ i: Int) -> CGRect {
                CGRect(x: CGFloat(i%16)*unit, y: CGFloat(i/16)*unit, width: unit, height: unit)
            }
            let style = FillStyle(antialiased: false)
            if checker {
                var squares = Path()
                for i in 0..<256 where (i/16 + i%16).isMultiple(of: 2) { squares.addRect(rect(i)) }
                ctx.fill(squares, with: .color(.white.opacity(0.043)), style: style)
            }
            func render(_ frame: [UInt8], _ alpha: Double) {
                var paths = [UInt8:Path]()
                for (i, value) in frame.enumerated() where value != 0 {
                    paths[value, default: Path()].addRect(rect(i))
                }
                for (value, path) in paths {
                    ctx.fill(path, with: .color(Color(rgb: palette[Int(value)]).opacity(alpha)), style: style)
                }
            }
            if let ghost { render(ghost, 0.22) }
            render(cells, 1)
            if grid {
                var lines = Path()
                for i in 1..<16 {
                    let p = CGFloat(i)*unit
                    lines.addRect(CGRect(x: 0, y: p, width: size.width, height: 0.75))
                    lines.addRect(CGRect(x: p, y: 0, width: 0.75, height: size.height))
                }
                ctx.fill(lines, with: .color(.black.opacity(0.23)), style: style)
            }
        }
    }
}

struct StudioTile: View {
    let c: TileContext
    @ObservedObject private var model: Studio
    init(c: TileContext) {
        self.c = c
        _model = ObservedObject(wrappedValue: c.isPreview ? Studio(preview: true) : Studio.shared)
    }
    var body: some View {
        let d = min(c.size.width, c.size.height)
        let width = max(0, min(c.size.width - 3, d * 1.18))
        let height = max(0, min(c.size.height - 3, d * 1.16))
        let edge = min(width,height)
        let side = floor(edge * (d < 36 ? 0.83 : 0.79))
        let rim = c.isPressed ? orange : c.isPopupOpen ? mint : c.isHovered ? Color(rgb: 0xFFCA5C) : cream
        let sample = c.isPreview && c.previewState != .empty && c.previewState != .loading && c.previewState != .failed
        let sheet = c.isPreview ? (sample ? Sheet.kitten : Sheet()) : model.album.active
        let isEmpty = sheet.empty
        let paused = c.isPreview || !c.dockVisible || !sheet.animated
        ZStack {
            RoundedRectangle(cornerRadius: edge*0.23)
                .fill(LinearGradient(colors: [rim,rim, rim.opacity(0.76)], startPoint: .top, endPoint: .bottom))
                .background(ink, in: RoundedRectangle(cornerRadius: edge*0.23))
                .overlay(RoundedRectangle(cornerRadius: edge*0.23).strokeBorder(ink.opacity(0.8), lineWidth: 0.8))
            RoundedRectangle(cornerRadius: edge*0.15)
                .fill(screen).overlay(RoundedRectangle(cornerRadius: edge*0.15).strokeBorder(ink, lineWidth: 1.3))
                .frame(width: edge*0.87,height: edge*0.87)
            Group {
                if paused {
                    Pixels(cells: isEmpty ? Sheet.pencil : sheet.still, palette: isEmpty ? Sheet().colors : sheet.colors)
                } else {
                    DMAnimation(c, fps: Double(sheet.fps)) { seconds in
                        Pixels(cells: sheet.frames[sheet.index(at: seconds)], palette: sheet.colors)
                    }.id(sheet.fps)
                }
            }
            .frame(width: side,height: side)
            .scaleEffect(c.isPressed ? 0.88 : 1)
            if height > width + 5 {
                Capsule().fill(ink.opacity(0.65)).frame(width: edge*0.31, height: edge*0.043)
                    .offset(y: height*0.433)
            } else if width > height + 5 {
                Capsule().fill(ink.opacity(0.65)).frame(width: edge*0.043, height: edge*0.31)
                    .offset(x: width*0.433)
            }
        }
        .frame(width: width,height: height)
        .scaleEffect(c.isPressed ? 0.93 : 1)
        .frame(width: c.size.width, height: c.size.height)
        .tileValue(isEmpty ? "Open to draw" : sheet.name)
        .onAppear { model.start() }
    }
}
