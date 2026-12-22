import DockMagicKit
import SwiftUI

struct StarChartArraySkin: DockSkin {
    let id = "star-chart-array"
    let name = "Star Chart Array"

    var colors: SkinColors {
        SkinColors(palette: .midnight, hover: Atlas.hover,
                   pressed: Atlas.pressed, selected: Atlas.blue.opacity(0.12),
                   text: Atlas.ivory, secondaryText: Atlas.gold, separator: Atlas.gold.opacity(0.48))
    }

    func background(_ c: SkinContext) -> some View { Observatory(c: c) }
}

enum Atlas {
    static let ivory = Color(red: 1, green: 0.97, blue: 0.89)
    static let gold = Color(red: 0.99, green: 0.86, blue: 0.63)
    static let hover = gold.opacity(0.10)
    static let pressed = gold.opacity(0.15)
    static let blue = Color(red: 0.53, green: 0.79, blue: 1)
    static let ink = Color(red: 0.018, green: 0.047, blue: 0.138)
    static let dusk = Color(red: 0.055, green: 0.133, blue: 0.277)

    // Each plotted object keeps its position when the bar grows.
    static func sample(_ n: Int) -> Double {
        var x = UInt64(truncatingIfNeeded: n) &+ 0x9e3779b97f4a7c15
        x = (x ^ (x >> 30)) &* 0xbf58476d1ce4e5b9
        x = (x ^ (x >> 27)) &* 0x94d049bb133111eb
        return Double((x ^ (x >> 31)) >> 11) / 9007199254740992
    }
}

// Chart coordinates run along the Dock, then from its inside edge to the screen edge.
struct Chart: Equatable {
    let length, depth: Double
    let tiles, obstacles: [CGRect]
    let dishes: [CGRect]

    init(_ c: SkinContext) {
        let bottom = c.edge == .bottom
        let left = c.edge == .left
        let width = c.size.width
        func project(_ r: CGRect) -> CGRect {
            if bottom { return r }
            return CGRect(x: r.minY, y: left ? width - r.maxX : r.minX,
                          width: r.height, height: r.width)
        }
        length = bottom ? width : c.size.height
        depth = bottom ? c.size.height : width
        tiles = c.tiles.map(project)
        obstacles = (c.occupied + [c.separator].compactMap { $0 }).map(project)
        let controls = [c.addButton, c.settingsButton, c.pinButton].compactMap { $0 }.map(project)
        dishes = Chart.sites(length: length, depth: depth, tiles: tiles, controls: controls,
                             divider: c.separator.map(project))
    }

    static func sites(length: Double, depth: Double, tiles: [CGRect],
                      controls: [CGRect], divider: CGRect?) -> [CGRect] {
        // Reserve the whole divider column, even if the line is short or has zero width.
        let keepOut = controls.map { $0.insetBy(dx: -5, dy: -5) } + tiles.map { $0.insetBy(dx: -1, dy: -1) }
        let ordered = tiles.sorted { $0.minX < $1.minX }
        var sites: [CGRect] = []

        func place(in space: CGRect, y: Double) {
            guard space.width >= 10, sites.count < 2 else { return }
            let limit = min(21, depth * 0.34, space.width)
            for size in stride(from: limit, through: 10, by: -0.5) {
                let box = CGRect(x: space.midX - size / 2, y: y - size / 2, width: size, height: size)
                if let d = divider, box.minX < d.maxX + 10 && box.maxX > d.minX - 10 { continue }
                if box.minY < 3 || box.maxY > depth - 3 { continue }
                if keepOut.contains(where: { $0.intersects(box) }) { continue }
                if sites.contains(where: { abs($0.midX - box.midX) < max(55, depth) }) { continue }
                sites.append(box)
                break
            }
        }

        // Try the two end caps first. On side Docks there can be room beside the pin.
        let parts = tiles + controls
        guard let first = parts.map(\.minX).min(), let last = parts.map(\.maxX).max() else { return [] }
        if first >= 12 {
            place(in: CGRect(x: 1, y: 0, width: first - 2, height: depth), y: depth * 0.55)
        }
        if length - last >= 16 {
            place(in: CGRect(x: last + 5, y: 0, width: length - last - 6, height: depth), y: depth * 0.47)
        }
        if let start = ordered.first, start.minX >= 12 {
            let head = CGRect(x: 1, y: 0, width: start.minX - 2, height: depth)
            place(in: head, y: depth * 0.20)
            place(in: head, y: depth * 0.80)
        }
        for (a,b) in zip(ordered,ordered.dropFirst()) where b.minX - a.maxX >= 18 {
            place(in: CGRect(x: a.maxX + 4, y: 0, width: b.minX - a.maxX - 8, height: depth),
                  y: depth * 0.52)
        }
        return sites
    }

    func orient(_ g: inout GraphicsContext, _ edge: DockEdge) {
        if edge == .left {
            g.translateBy(x:depth, y:0)
            g.rotate(by:.degrees(90))
        } else if edge == .right {
            g.rotate(by:.degrees(90))
            g.scaleBy(x:1,y:-1)
        }
    }
}

struct ChartPaper: View, Equatable {
    let chart: Chart
    let edge: DockEdge

    var body: some View {
        Canvas { g, _ in
            chart.orient(&g,edge)
            chart.sky(&g)
        }
    }
}

struct Observatory: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) var reduceMotion

    var body: some View {
        let chart = Chart(c)
        let focus = c.pressedIndex ?? c.hoveredIndex
        ZStack {
            ChartPaper(chart: chart, edge: c.edge).equatable()
            DMAnimation(c, fps: 8) { t in
                Canvas { g, _ in
                    chart.orient(&g,c.edge)
                    chart.signal(&g, time:t)
                    for (index, site) in chart.dishes.enumerated() {
                        chart.antenna(g, site:site, index:index, time:t, c:c)
                    }
                }
            }
            if let i = focus, chart.tiles.indices.contains(i) {
                Canvas { g, _ in
                    chart.orient(&g,c.edge)
                    chart.constellation(&g, i)
                }
                .id(i)
                .transition(.asymmetric(insertion: .identity, removal: .opacity))
            }
        }
        .animation(reduceMotion ? nil : .easeOut(duration: 0.64), value: focus)
        .clipped()
    }
}
