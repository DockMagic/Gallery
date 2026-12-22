import Foundation
for width in [32, 42, 50, 90, 240, 1200] {
    for height in [32, 50, 64, 130, 900] {
        let grid = BlockGrid(CGSize(width: width, height: height))
        for j in 0..<grid.rows {
            expect(grid.center(0,j).x - grid.r <= 0, "left coverage")
            expect(grid.center(grid.columns-1,j).x + grid.r >= Double(width), "right coverage")
            if j > 0 {
                let prev = grid.center(0,j-1)
                let next = grid.center(0,j)
                expect(abs(next.x-prev.x) == grid.r, "staggered by half a cube")
                expect(abs(next.y-prev.y-grid.h*1.5) < 0.001, "interlocking rows")
            }
        }
        expect(grid.center(0,0).y <= 0, "top coverage")
        expect(grid.center(0,grid.rows-1).y + grid.h >= Double(height), "bottom coverage")
        expect(grid.r >= 4 && grid.h >= 4, "whole visible faces")
    }
}
expect(BlockGrid.step(0,0) == 0 && BlockGrid.step(1,1) == 1, "settled and raised")
expect(BlockGrid.step(0.5,0) > BlockGrid.step(0.5,1), "stagger")
expect(BlockGrid.wave(0,0) > 0.999 && BlockGrid.wave(14,0) == 0, "crest and rest")
for i in 0...280 {
    let t = Double(i)/10
    let value = BlockGrid.wave(t,120)
    expect(value >= 0 && value <= 1.00001, "wave bounds")
    expect(abs(value - BlockGrid.wave(t+28,120)) < 0.00001, "period")
}
func linear(_ x: Double) -> Double { pow((x + 0.055)/1.055,2.4) }
for color in Wall.ink.flatMap({ $0 }) {
    let channels = [color >> 16, color >> 8 & 255, color & 255]
    let rgb = channels.map { linear(Double($0)/255 * 0.89 + 0.11) }
    let lum = 0.2126*rgb[0] + 0.7152*rgb[1] + 0.0722*rgb[2]
    expect((linear(0.91)+0.05)/(lum+0.05) >= 4.5, "secondary contrast on tinted face")
}
