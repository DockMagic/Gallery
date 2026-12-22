import SwiftUI
expect(Exhibit.fade >= 0.2 && Exhibit.fade <= 0.35, "Brief ease in and out")
let channel = 0.94 * Exhibit.opacity
let luminance = pow((channel + 0.055) / 1.055, 2.4)
expect((luminance + 0.05) / 0.05 > 7, "Black on darkest resting card")
for length in [CGFloat(80), 420, 2000] {
    for edge in 0...2 {
        let side = edge != 0
        let size = side ? CGSize(width: 56, height: length) : CGSize(width: length, height: 48)
        let rail = Exhibit.ledge(size, side: side, right: edge == 2)
        expect(CGRect(origin: .zero, size: size).contains(rail), "Shelf within bounds")
        expectEqual(side ? rail.height : rail.width, length)
        let gap = side ? (edge == 1 ? rail.minX : size.width - rail.maxX) : size.height - rail.maxY
        expectEqual(gap, 2)
        if side {
            let tile = CGRect(x: 2, y: 8, width: 52, height: 52)
            let card = Exhibit.plate(tile, shelf: rail, right: edge == 2)
            expect(tile.contains(card) && card.width >= 49, "Room for text")
            expectEqual(edge == 1 ? card.minX : card.maxX, edge == 1 ? rail.maxX : rail.minX)
        }
    }
}
for width in [CGFloat(16), 50, 220] {
    expect(Exhibit.radius(at: 0, width: width) <= width * 0.07, "Narrow light source")
    expect(Exhibit.radius(at: 0.8, width: width) > width * 0.46, "Light spreads across card")
}
for thickness in [CGFloat(28), 44, 72] {
    let size = CGSize(width: thickness, height: 300)
    let left = Exhibit.ledge(size, side: true, right: false)
    let right = Exhibit.ledge(size, side: true, right: true)
    expect(abs(left.maxX + right.minX - thickness) < 0.001, "Mirrored shelf")
    expect(left.minX > 1 && left.width > 1.8, "Shadow and bevel fit")
    let button = CGRect(x: thickness / 2 - 8, y: 5, width: 16, height: 16)
    expectEqual(Exhibit.plate(button, shelf: left, right: false), button)
    expectEqual(Exhibit.plate(button, shelf: right, right: true), button)
}
