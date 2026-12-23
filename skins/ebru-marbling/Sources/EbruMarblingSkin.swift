import DockMagicKit
import SwiftUI

struct EbruMarblingSkin: DockSkin {
    let id = "ebru-marbling"
    let name = "Ebru Marbling"
    var colors: SkinColors {
        SkinColors(hover: .clear, pressed: .clear, selected: .clear,
                   text: .black, secondaryText: .black, separator: .black)
    }
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 10) }
    func background(_ c: SkinContext) -> some View { Bookbinding(c: c) }
}

struct Bookbinding: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) var reduce
    var side: Bool { c.edge != .bottom }

    var body: some View {
        let wells = [c.addButton,c.settingsButton,c.pinButton].compactMap { $0 }
        let sheet = MarbledSheet(c.size, side: side, wells: wells)
        let moving = c.dockVisible && !reduce && !c.isPreview
        let plates = Paper.layout(c.tiles, side: side)
        ZStack {
            ink(0x172344)
            let hovered = c.pressedIndex ?? c.hoveredIndex
            let regions = c.tiles.indices.map {
                sheet.section($0, tiles: c.tiles, plates: plates, size: c.size)
            }
            Pigment(bands: sheet.bands(from: 0, to: sheet.length), sheet: sheet,
                    frames: c.tiles, regions: regions,
                    strokes: Strokes(hover: hovered, press: c.pressedIndex,
                                     count: c.tiles.count, preview: c.isPreview))
                .animation(moving ? .easeInOut(duration: c.pressedIndex == nil ? 0.35 : 0.2) : nil,
                           value: c.pressedIndex)
                .animation(moving ? .linear(duration: hovered == nil ? 1.1 : 0.9) : nil,
                           value: hovered)
                .id(moving)
            Canvas { g,size in
                for paper in plates { paper.draw(&g) }
                for f in wells {
                    let rad = min(f.width,f.height)*0.5
                    let center = CGPoint(x:f.midX,y:f.midY)
                    let pool = Gradient(stops:[
                        .init(color:ink(0xFFF1C9),location:0),
                        .init(color:ink(0xFFE6AB),location:0.71),
                        .init(color:ink(0xF3BF61),location:0.89),
                        .init(color:ink(0xEC9B2D).opacity(0),location:1)])
                    g.fill(Path(ellipseIn:f),with:
                        .radialGradient(pool,center:center,startRadius:0,endRadius:rad))
                }
                if let line = c.separator {
                    let wash = Path(roundedRect:line.insetBy(dx:1.2 * (side ? 0:-1),
                                                              dy:1.2 * (side ? -1:0)),cornerRadius:1.4)
                    g.fill(wash,with:.color(ink(0xFCE1A4).opacity(0.76)))
                }
                let bounds = CGRect(origin:.zero,size:size)
                let edge = Path(roundedRect:bounds.insetBy(dx:1.45,dy:1.45),cornerRadius:8.55)
                g.stroke(edge,with:.color(ink(0x50270B)),lineWidth:2.9)
                let gold = Gradient(colors:[ink(0xffed9b),ink(0xb97418),ink(0xffdf66),
                                            ink(0xe29523),ink(0xffed9b)])
                g.stroke(edge,with:.linearGradient(gold,startPoint:.zero,
                         endPoint:CGPoint(x:size.width,y:size.height)),lineWidth:1.95)
                g.stroke(edge.offsetBy(dx:-0.42,dy:-0.42),with:.color(ink(0xFFF2B2).opacity(0.8)),lineWidth:0.62)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius:10,style:.circular))
    }
}
