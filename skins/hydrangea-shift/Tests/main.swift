import SwiftUI

func checkGarden(_ size: CGSize, side: Bool, frames: [CGRect], controls: [CGRect]) {
    let g = Garden(size: size, side: side, tiles: frames, controls: controls)
    for index in frames.indices {
        let flowers = g.rim(index)+g.join(index)+g.join(index+1)
        expect(!flowers.isEmpty, "Frame has florets")
        expect(flowers.contains { $0.bloom(0.59) > 0.9 }, "Preview has rose petals")
        expect(flowers.contains { $0.bloom(0.59) < 0.2 }, "Preview retains blue tips")
        for f in flowers {
            let x = side ? f.point.y : f.point.x
            let y = side ? f.point.x : f.point.y
            let reach = f.radius*1.09
            expect(reach <= min(x,g.length-x,y,g.breadth-y), "Petals and shadows stay in bar")
            for plot in g.plots {
                expect(plot.clearance(x,y) + 0.0001 >= reach, "Inside margin clear")
            }
            expect(f.bloom(0) == 0 && f.bloom(1) >= 0.999, "Blue to rose")
            expect(abs(f.bloom((f.delay*1.2+0.2)/1.6)-0.5)<0.00001, "Lilac after two tenths")
        }
    }
}
for side in [true,false] {
    for unit: Double in [45,54,65,82] {
        let breadth = unit + (side ? 22 : 12)
        var offset: Double = side ? 26 : 13
        let widths = side ? [unit*1.8,unit*1.28,unit,unit,unit*1.5] : [unit,unit*2,unit*3,unit*5,unit]
        var frames: [CGRect] = []
        for width in widths {
            let box = CGRect(x:offset,y:side ? 3 : 6,width:width,height:side ? unit+16 : unit)
            frames.append(side ? Garden.turn(box) : box)
            offset += width + (side ? 5 : 10)
        }
        let button = CGRect(x:offset+15,y:8,width:20,height:20)
        let size = side ? CGSize(width:breadth,height:offset+45) : CGSize(width:offset+45,height:breadth)
        checkGarden(size,side:side,frames:frames,controls:[side ? Garden.turn(button) : button])
    }
}
func luminance(_ pigment: Pigment) -> Double {
    func linear(_ channel: Double) -> Double {
        channel < 0.04045 ? channel/12.92 : pow((channel+0.055)/1.055,2.4)
    }
    return 0.2126*linear(pigment.r)+0.7152*linear(pigment.g)+0.0722*linear(pigment.b)
}
for ink in [0x0c193d,0x293760] {
    expect((luminance(Pigment(0xf1f4ff))+0.05)/(luminance(Pigment(ink))+0.05) > 9,"Navy contrast")
}

let sampleFlower = Floret(point: .zero, radius: 8, angle: 0.35, variation: 0.74, shade: 0.42, delay: 0)
for i in 0..<4 {
    let open = sampleFlower.petalTransform(i,cup: 0)
    let pressed = sampleFlower.petalTransform(i,cup: 1)
    let ratio = hypot(pressed.a,pressed.b)/hypot(open.a,open.b)
    expect(abs(ratio-0.75)<0.000001, "Press shortens each petal by a quarter")
    let turn = atan2(pressed.b,pressed.a)-atan2(open.b,open.a)
    expect(abs(sin(turn)-sin(0.32))<0.000001, "Petals turn as they close")
    for step in 0...20 {
        let pose = sampleFlower.petalTransform(i,cup: Double(step)/20)
        expect(hypot(pose.a,pose.b) <= 1.000001 && hypot(pose.c,pose.d) <= 1.000001, "Press never enlarges a petal")
    }
}
