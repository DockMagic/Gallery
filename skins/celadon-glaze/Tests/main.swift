import Foundation
for i in 0...600 {
    let time = Double(i)/6
    let value = Porcelain.shine(time)
    expect((0.399...0.921).contains(value), "bounded gloss")
    expect(abs(value - Porcelain.shine(time+10)) < 0.00001, "ten second cycle")
}
expect(Porcelain.shine(2.5)-Porcelain.shine(7.5) > 0.5, "visible breath")
for thickness in [36,48,56,80,104] {
    for length in [100,240,1600] {
        for size in [CGSize(width:thickness,height:length),CGSize(width:length,height:thickness)] {
            let pitch = Porcelain.wavePitch(size)
            let count = size.width/pitch
            expect(count >= 1.99 && abs(count-count.rounded()) < 0.001, "whole crests")
            expect(pitch >= 18, "visible waves")
        }
    }
}
func luminance(_ rgb:Int) -> Double {
    let channels = [rgb >> 16,(rgb >> 8)&255,rgb&255].map { Double($0)/255 }
    return zip(channels,[0.2126,0.7152,0.0722]).reduce(0) { sum, pair in
        let v = pair.0
        return sum + pair.1 * (v <= 0.04045 ? v/12.92 : pow((v+0.055)/1.055,2.4))
    }
}
for ink in [0x062f25,0x154536] {
    for surface in [0x65c29e,0x84d6ae,0xa6d5bf] {
        expect((luminance(surface)+0.05)/(luminance(ink)+0.05) >= 4.5, "legible ink")
    }
}
