import SwiftUI
import DockMagicKit

func luminance(_ color: Color, over background: Color = .black) -> Double {
    let fg = color.resolve(in: EnvironmentValues())
    let bg = background.resolve(in: EnvironmentValues())
    func linear(_ x: Float, _ y: Float) -> Double {
        let v = Double(x * fg.opacity + y * (1 - fg.opacity))
        return v <= 0.04045 ? v / 12.92 : pow((v + 0.055)/1.055,2.4)
    }
    return 0.2126 * linear(fg.red,bg.red) + 0.7152 * linear(fg.green,bg.green) + 0.0722 * linear(fg.blue,bg.blue)
}

for color in [Atlas.ivory, Atlas.gold] {
    for tint in [Color.clear,Atlas.hover,Atlas.pressed] {
        // Use the brightest region of the blue wash, including the state tint.
        let base = Color(red:0.073,green:0.206,blue:0.4)
        let ratio = (luminance(color)+0.05)/(luminance(tint,over:base)+0.05)
        print("Text contrast",ratio)
        expect(ratio > 4.5, "Chart text contrast including pressed state")
    }
}
for i in 0..<6 {
    let tilt = (0...800).map { Chart.tilt(i,Double($0)/8) }
    expect(tilt.allSatisfy { abs($0) >= 14 && abs($0) <= 46 }, "Dish clears pedestal")
    expect(zip(tilt,tilt.dropFirst()).allSatisfy { abs($0-$1) <= 0.501 }, "Half degree/frame limit")
    expect(abs(Chart.tilt(i,8*Double.pi)-tilt[0]) < 1e-8, "Dish returns after one cycle")
}
let samples = (-500..<4000).map { Chart.amplitude($0) }
expect(samples.allSatisfy { abs($0) <= 1 }, "Signal stays in edge band")
expect(samples.max()! > 0.8 && samples.min()! < -0.8,"Signal has peaks and troughs")
expect((0...500).allSatisfy { (0..<1.0).contains(Atlas.sample($0)) }, "Bounded star positions")

for edge in [DockEdge.bottom, .left, .right] {
    for n in [1,2,6,20] {
        for depth in [34.0,48,77,104] {
            let bottom = edge == .bottom
            let gap = bottom ? 10.0 : 6.0
            let pad = bottom ? 6.0 : 3.0
            func native(_ x: Double, _ y: Double, _ w: Double, _ h: Double) -> CGRect {
                bottom ? CGRect(x:x,y:y,width:w,height:h) : CGRect(x:edge == .left ? depth-y-h : y,y:x,width:h,height:w)
            }
            var frames: [CGRect] = []
            var x = bottom ? 12.0 : 24.0
            for j in 0..<n {
                let span = depth*Double(j%3+1)
                frames.append(native(x,pad,span,depth-2*pad))
                x += span + gap
            }
            let size = bottom ? CGSize(width:x+54,height:depth) : CGSize(width:depth,height:x+54)
            var c = SkinContext(size:size,edge:edge,tiles:frames,hoveredIndex:n-1,pressedIndex:nil)
            c.addButton = native(x+22,6,16,16)
            c.pinButton = bottom ? nil : native(4,depth/2-8,16,16)
            c.separator = native(x,pad+2,1,depth-2*pad-4)
            let chart = Chart(c)
            let area = CGRect(x:0,y:0,width:chart.length,height:chart.depth)
            expect(chart.length == x+54 && chart.depth == depth, "Normalized dimensions")
            expect(chart.dishes.count <= 2, "Sparse array")
            if bottom { expect(!chart.dishes.isEmpty, "Room in bottom end cap") }
            for box in chart.dishes {
                expect(area.contains(box), "Dish within chart")
                expect(box.width >= 10 && box.width == box.height,"Legible dish")
                expect(box.maxX <= x - 10 || box.minX >= x + 11, "Divider clearance")
                for control in chart.obstacles.dropFirst(n).dropLast() {
                    expect(!control.insetBy(dx:-5,dy:-5).intersects(box), "Control clearance")
                }
                expect(!chart.obstacles.contains { $0.intersects(box) }, "Dish clears tiles and controls")
            }
            for i in chart.tiles.indices {
                let figure = chart.figure(i)
                let p = figure.stars
                let r = chart.tiles[i]
                expect(p.count == 8 && Set(figure.radii).count >= 4, "Eight stars with mixed magnitudes")
                expect(figure.ticks.count == 2, "Two small ticks")
                expect(p.contains { $0.y < r.minY || $0.y > r.maxY }, "Margin stars")
                expect(p.contains { ($0.x < r.minX || $0.x > r.maxX) && $0.y > r.minY && $0.y < r.maxY },
                       "Gap stars")
                let spreadX = p.map(\.x).max()! - p.map(\.x).min()!
                let spreadY = p.map(\.y).max()! - p.map(\.y).min()!
                expect(spreadX < 30 && spreadY < 38, "Compact regardless of tile width")
                var degree = Array(repeating: 0, count: p.count)
                var reached = Set([0])
                for _ in p.indices {
                    for (a,b) in figure.links where reached.contains(a) || reached.contains(b) {
                        reached.insert(a)
                        reached.insert(b)
                    }
                }
                expect(reached.count == p.count && figure.links.count == p.count - 1, "One connected open figure")
                for (a,b) in figure.links {
                    degree[a] += 1
                    degree[b] += 1
                    let dx = abs(p[a].x-p[b].x), dy = abs(p[a].y-p[b].y)
                    expect(hypot(dx,dy) < 13, "Short segment")
                    expect(dx > 0.7 && dy > 0.7, "No straight edge bars")
                    // Each complete link must fit in a clear rectangle outside the Widget.
                    let frame = CGRect(x:min(p[a].x,p[b].x), y:min(p[a].y,p[b].y), width:dx,height:dy)
                    expect(!chart.obstacles.contains { $0.intersects(frame) }, "Link clears every Widget")
                    expect(!chart.dishes.contains { $0.intersects(frame) }, "Link clears dishes")
                }
                expect(degree.contains(3), "Forked constellation")
                expect(p == chart.figure(i).stars,"Fixed star positions")
                expect(p.allSatisfy { area.contains($0) },"Constellation contained")
                for star in p {
                    expect(!chart.obstacles.contains { $0.contains(star) }, "Star outside content")
                    expect(!chart.dishes.contains { $0.contains(star) }, "Star clear of dishes")
                }
            }
        }
    }
}

for start in [0.0, 0.374999, 99.75, 3600, 86400, 1000000000] {
    let initial = Chart.phase(start)
    for frame in 1...80 {
        let phase = Chart.phase(start + Double(frame)/8)
        let advance = Double(phase.first - initial.first) * Chart.step + phase.offset - initial.offset
        expect(abs(advance - Double(frame)*0.55) < 0.00001,"Steady scroll across sample boundaries")
        expect(phase.offset >= 0 && phase.offset < Chart.step,"Leading sample covers edge")
    }
}

// A divider between two open spaces, including a hairline divider and a short one.
let constrained = [CGRect(x: 4, y: 6, width: 56, height: 55),
                   CGRect(x: 100, y: 6, width: 56, height: 55)]
for width in [0.0, 1.0, 5.0] {
    let divider = CGRect(x: 80, y: 24, width: width, height: 17)
    let crowded = Chart.sites(length: 160, depth: 67, tiles: constrained, controls: [], divider: divider)
    expect(crowded.isEmpty, "Skip both sides of divider")
}
expect(Chart.sites(length: 160, depth: 67, tiles: constrained, controls: [],
                   divider: nil).count == 1, "Wide unobstructed gap can host one dish")
let narrow = [CGRect(x: 4, y: 3, width: 70, height: 65), CGRect(x: 84, y: 3, width: 72, height: 65)]
expect(Chart.sites(length: 160, depth: 71, tiles: narrow, controls: [],
                   divider: nil).isEmpty, "Skip specks in tight gaps")
