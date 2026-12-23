import SwiftUI

expect(Sweep.hoverTime == 3.6 && Sweep.pressTime == 0.4, "Durations in seconds")
for (step, angle) in [-90.0, 0, 90, 180, 270].enumerated() {
    expect(Sweep.angle(Double(step)/4, pressing:false) == angle, "Clockwise quarter \(step)")
}
expect(Sweep.angle(0, pressing:true) == -90 && Sweep.angle(1, pressing:true) == 0, "Press from noon to three")

// Sample the inner edge of the last polished highlight and the moving mask.
for (w,h,side,radius) in [(63,65,false,24.0), (71,53,true,19), (45,45,false,14), (45,45,true,14)] {
    let tile = Cartouche(r:CGRect(x:0,y:0,width:w,height:h),side:side,index:0)
    let center = CGPoint(x:tile.r.midX,y:tile.r.midY)
    for (depth,padding) in [(3.58, 0.325 * tile.unit), (3.18, 0)] {
        let path = tile.outline(depth)
        let clear = (0..<360).allSatisfy { j in
            let angle = Double(j) * Double.pi / 180
            let distance = radius + 8 + padding
            return path.contains(CGPoint(x:center.x+cos(angle)*distance,y:center.y+sin(angle)*distance))
        }
        expect(clear, "Eight points around \(w) by \(h) gauge at depth \(depth), side \(side)")
    }
    expect(tile.screws.allSatisfy { hypot($0.x-center.x,$0.y-center.y) - 5.22*tile.unit >= radius+8 }, "Clear screw seats")
}

for h in [45.0,65.0] {
    for span in 2...5 {
        let w = h * Double(span)
        let tile = Cartouche(r:CGRect(x:0,y:0,width:w,height:h),side:false,index:1)
        let inside = tile.outline(3.91)
        expect([2.0,w-2].allSatisfy { x in
            [0.25,0.5,0.75].allSatisfy { y in inside.contains(CGPoint(x:x,y:h*y)) }
        }, "Four points of pale face at both ends, span \(span), height \(h)")
    }
}
let bottomField = Engine.Field(length: 1388, breadth: 77, side: false,
                               tiles: [CGRect(x: 12, y: 6, width: 1280, height: 65)])
let sideField = Engine.Field(length: 576, breadth: 77, side: true,
                             tiles: [CGRect(x: 3, y: 24, width: 71, height: 503)])
for field in [bottomField, sideField] {
    expect((4...5).contains(field.pitch), "Wave pitch stays within four to five points")
    let middle = field.length / 2
    expect(field.barleyWeight(middle, 3) == 1 && field.barleyWeight(middle, 74) == 1,
           "Barleycorn at both long edges")
    expect(field.barleyWeight(middle, 8) == 0, "Waves inside the barleycorn band")
    expect((3...74).allSatisfy { v in
        field.barleyWeight(field.start - 1, Double(v)) == 1 &&
        field.barleyWeight(field.end + 1, Double(v)) == 1
    }, "Barleycorn across both ends")
    let levels = (0...400).map { field.light(field.length * Double($0) / 400, 5) }
    let crests = (1..<400).filter { i in levels[i] > levels[i-1] && levels[i] >= levels[i+1] }
    expect(crests.count == (field.side ? 2 : 3), "Two or three broad reflections")
    expect((levels.max() ?? 0) - (levels.min() ?? 0) > 80, "Visible light and shade")
}

let bright = Engine.barley(0, 0.4)
let dark = Engine.barley(0, -0.4)
expect(bright > 70 && dark < -60, "Contrasting walls of each grain")
expect(abs(Engine.barley(1.73, 2.5) - bright) < 0.001, "Stagger by half a grain on the next row")
expect(abs(Engine.barley(0, 4.6) - bright) < 0.001, "Alternate rows line up")
expect(Engine.barley(1.65, 0.4) < bright * 0.25, "The grain tapers to a point")
expect(Engine.response(bright) - Engine.response(dark) > 0.8, "Fan catches the polished grain wall")
expect(Engine.response(Engine.cut(0.56, 0)) - Engine.response(Engine.cut(0, 0)) > 0.8,
       "Wave trough stays dark under the fan")
MainActor.assumeIsolated {
    let first = Engine.surface(bottomField)
    let second = Engine.surface(bottomField)
    expect(first?.silver.width == 2776 && first?.silver.height == 154 &&
           first?.silver === second?.silver && first?.response === second?.response, "Reuse both bottom textures")
    let side = Engine.surface(sideField)
    expect(side?.silver.width == 1152 && side?.silver.height == 154, "Side texture")
    for surface in [first, side] {
        expect(surface?.silver.width == surface?.response.width &&
               surface?.silver.height == surface?.response.height, "Light mask matches the silver")
    }
    let shorter = Engine.Field(length: 576, breadth: 77, side: true,
                               tiles: [CGRect(x: 3, y: 24, width: 71, height: 479)])
    expect(Engine.surface(shorter)?.response !== side?.response, "Update end fields when the tile span changes")
}
