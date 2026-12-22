import SwiftUI

let colors = HexShieldSkin().colors
let env = EnvironmentValues()
func contrast(_ ink: Color, over fill: Color) -> Double {
    let plate = Ice.plate.resolve(in: env)
    let tint = fill.resolve(in: env)
    let text = ink.resolve(in: env)
    func linear(_ value: Float) -> Double {
        let v = Double(value)
        return v <= 0.04045 ? v/12.92 : pow((v+0.055)/1.055, 2.4)
    }
    func blend(_ fg: Float, _ bg: Float) -> Float { fg*tint.opacity + bg*(1-tint.opacity) }
    let r = linear(blend(tint.red, plate.red))
    let g = linear(blend(tint.green, plate.green))
    let b = linear(blend(tint.blue, plate.blue))
    let dark = 0.2126*r + 0.7152*g + 0.0722*b
    let light = 0.2126*linear(text.red) + 0.7152*linear(text.green) + 0.0722*linear(text.blue)
    return (light+0.05)/(dark+0.05)
}
expectEqual(colors.text, Color.white, "White primary text")
expectEqual(colors.secondaryText, Ice.tint, "Ice secondary text")
expectEqual(Ice.plate.resolve(in: env).opacity, 1, "Opaque plate")
for fill in [Color.clear, colors.hover!, colors.pressed!, colors.selected!] {
    let ratios = [colors.text!, colors.secondaryText!].map { contrast($0, over: fill) }
    print("Contrast", fill, ratios)
    expect(ratios.allSatisfy { $0 > 7 }, "High contrast on all states")
}

let motion = ShieldMotion.self
expect(motion.lifetime <= 1, "Fade by one second")
for reach: CGFloat in [100, 200, 380] {
    var previousPeak = -1
    for fraction in [0.1, 0.25, 0.5, 0.75, 1.0] {
        let wave = (0...105).map { motion.ripple(age: Double($0)/100, distance: reach*fraction, reach: reach) }
        let peak = wave.indices.max { wave[$0] < wave[$1] }!
        expect(peak > previousPeak, "Ring peaks travel outward")
        expect(wave[peak] > 0.65 && wave.allSatisfy { (0...1).contains($0) }, "Bounded visible front")
        expect(wave[peak+20] > wave[peak+13] && wave[peak+20] < wave[peak], "Distinct, fainter echo")
        expect(wave[94...].allSatisfy { $0 == 0 }, "No lingering light")
        previousPeak = peak
    }
}

for (length, depth) in [(68.0,32.0),(116,56),(430,56),(872,48),(1800,72),(2560,96)] {
    let size = CGSize(width: length, height: depth)
    let bottom = ShieldGrid(size: size, side: false, plates: [])
    let side = ShieldGrid(size: CGSize(width: depth, height: length), side: true, plates: [])
    expectEqual(bottom.cells.count, side.cells.count, "Same grid in all orientations")
    expect(zip(bottom.cells, side.cells).allSatisfy { a, b in
        a.center.x == b.center.y && a.center.y == b.center.x && a.intensity == b.intensity
    }, "Transposed lighting and geometry")
    let hex = bottom.cells[0].outline.boundingRect
    expect(abs(hex.width/hex.height - sqrt(3)/2) < 0.0001, "Regular hexagons")
    expect(bottom.cells.allSatisfy { (0...7).contains($0.intensity) }, "Valid intensity")
    expectEqual(ShieldGrid.endLight(0,length: length), ShieldGrid.endLight(length,length: length), "Symmetric ends")
    expectEqual(ShieldGrid.endLight(length/2,length: length), 0, "Quiet middle")
    let plate = CGRect(x: 5, y: 3, width: min(length-10,220), height: depth-6)
    let grid = ShieldGrid(size: size, side: false, plates: [plate])
    expect(grid.cells.count < bottom.cells.count, "Skip hidden cells")
    let reach = motion.range(depth: depth, tile: plate)
    expect(reach > hypot(plate.width,plate.height)/2, "Wave reaches past the corners")
    expect(shieldPath(plate, cut: 6).contains(CGPoint(x: plate.midX,y: plate.midY)), "Plate covers content")
    let positions = (0...1400).compactMap { motion.shimmer(Double($0)/100, length: length, depth: depth) }
    expect(positions.count == 381, "One 3.8 second pass and start of next every 14 seconds")
    expect(positions.first! < 0 && positions[379] > length, "Shimmer clears both ends")
    expect(positions.dropLast().sorted() == Array(positions.dropLast()), "Steady forward motion")
    expect(abs(positions[190]-length/2) < 0.001, "Centered at half time")
}
