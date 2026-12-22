import Foundation
import SwiftUI

for side in [false, true] {
    for length in [96.0, 420, 872, 1800] {
        for depth in [32.0, 48, 72] {
            let size = CGSize(width: side ? depth : length, height: side ? length : depth)
            let glass = Glass(size: size, side: side)
            expect(abs(glass.pitch * Double(glass.ribs) - size.width) < 0.001, "flutes cover width")
            expect(glass.count >= 3, "three hues")
            let tile = CGRect(x: 0,y: 0,width: depth,height: depth)
            let lens = glass.lens(tile).boundingRect
            expect(lens.width >= depth*0.75 && lens.height >= depth*0.75, "whole tile")
            for i in 0..<glass.count {
                let first = glass.blob(i,0)
                let later = glass.blob(i,6)
                expect(first.midX != later.midX && first.midY != later.midY && first.size != later.size, "drift and breathe")
                let bent = glass.refract(first,first.midX+glass.pitch/2)
                expect(bent.width > first.width && bent.midY != first.midY, "stretch and bend")
                for t in stride(from: 0.0, through: 60, by: 0.5) {
                    let r = glass.blob(i,t)
                    expect(glass.bounds.contains(CGPoint(x:r.midX,y:r.midY)), "visible center")
                    let next = glass.blob(i,t+1/6.0)
                    expect(hypot(next.midX-r.midX,next.midY-r.midY) < 2, "slow drift")
                    if i == glass.count-1 {
                        expect(side ? r.maxY >= length : r.maxX >= length, "colour reaches controls")
                    }
                }
            }
        }
    }
}
let colors = Glass.hues.map { $0.resolve(in: EnvironmentValues()) }
expect(colors[0].red > colors[0].green && colors[1].green > colors[1].blue && colors[2].blue > colors[2].red, "peach mint lilac")
