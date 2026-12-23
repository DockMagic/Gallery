import SwiftUI

struct Tart: Hashable {
    let size: CGSize
    let side: Bool
    let seed: Int
    let isShort: Bool
    func hash(into hasher: inout Hasher) {
        hasher.combine(size.width)
        hasher.combine(size.height)
        hasher.combine(side)
        hasher.combine(seed)
        hasher.combine(isShort)
    }
    var compact: Bool { side ? isShort : size.width < 76 }
    var radius: Double { side ? 9.7 : 8.6 }
    var pitch: Double { side ? 14.6 : 12.9 }
    // Shell thickness on the flats. A thicker shoulder carries the flute
    // round the bend, away from the middle of the short sides.
    var wall: Double { side ? 5.85 : (compact ? 3.0 : 2.05) }
    var cap: Double { compact ? (side ? 1.68 : 2.95) : (side ? 6.7 : 5.8) }

    func bake() -> Bake {
        let rim = Rim(size, radius: radius)
        var gold = Pixels(size), toast = Pixels(size)
        var random = Crumbs(seed: UInt64(seed + 201))
        let count = max(4, round(rim.length/pitch))
        let phase = Double(seed)*3.97
        let rate = 2 * Double.pi / rim.length
        let wallWidth = wall, capWidth = cap
        let shoulder = side ? 7.4 : 6.25
        for row in 0..<gold.h {
            let y = (Double(row)+0.5) * rim.h / Double(gold.h)
            let v = y/rim.h
            for col in 0..<gold.w {
                let x = (Double(col)+0.5) * rim.w / Double(gold.w)
                let i = row*gold.w + col
                let dx = min(x,rim.w-x), dy = min(y,rim.h-y)
                var red = 255.0, green = 239 - 15*v, blue = 147 - 45*v
                let flat = min(dx,dy) > 10
                if !flat {
                    let (d,s,nx,ny) = rim.sample(x,y)
                    let angle = rate*s
                    let broad = sin(angle*round(count*0.31) + phase)
                    let uneven = sin(angle*round(count*0.56) - phase)
                    let t = angle*count + phase + 0.68*broad + 0.26*uneven + (0.08 + 0.085*broad)*d
                    let wave = cos(t)
                    let groove = 1 - sqrt(0.5 + 0.5*wave)
                    let grain = random.next()-0.5
                    let cornerReach = isShort ? 11.5 : 14.0
                    let corners = smooth((cornerReach-dx)/8)*smooth((14-dy)/8)
                    let flatWidth = abs(ny) > 0.5 ? capWidth : wallWidth
                    let thickness = flatWidth + (shoulder-flatWidth)*corners
                    let relief = min(1,thickness/5)
                    let lip = thickness + relief*(0.56*wave + 0.27*broad + 0.21*grain)
                    let outside = 0.25 + ((0.52+0.073*broad)*thickness-0.35)*groove + 0.17*uneven + 0.20*grain
                    let depth = d-outside
                    let alpha = unit(depth*2 + 0.5)
                    if alpha <= 0 { continue }
                    let pool = d-lip
                    let light = -0.46*nx - 0.84*ny
                    if pool < 0 {
                        let f = unit(depth/max(0.1,lip-outside))
                        // Toasted recesses, split crumb, and the high buttery
                        // ridge are all shaded in the same flute coordinates.
                        let crown = 0.52 - 0.14*light + 0.045*sin(t)
                        var value = 0.20 + 0.53*bell((f-crown)/0.39)
                        value += 0.10*light*(1-2*f) + 0.028*wave - 0.13*groove
                        value += 0.075*uneven + 0.05*broad - 0.138*sin(t)
                        value += 0.25*grain + 0.065*sin(4*s+sin(3*y)+x)
                        value -= 0.25*bell((1-f)/0.105)
                        let fleck = random.next()
                        if fleck < 0.075 { value -= 0.30 }
                        if fleck > 0.945 { value += 0.19 }
                        let heat = 0.29 + 0.10*groove + 0.03*broad
                        paint(&gold, i, value, alpha)
                        paint(&toast, i, value-heat, alpha)
                        continue
                    }
                    // The meniscus catches light along the lower inside edge.
                    let shade = (0.62 + 0.24*light)*bell(pool/(1.24*relief))
                    let shine = (0.6 - 0.38*light)*bell((pool-1.38)/0.50)*relief
                    red += -47*shade + 12*shine
                    green += -92*shade + 32*shine
                    blue += -100*shade + 77*shine
                }
                gold.set(i,red,green,blue)
                toast.set(i,red,green,blue)
            }
        }
        return Bake(gold:gold.image(),toast:toast.image())
    }

    private func paint(_ pixels: inout Pixels, _ i: Int, _ v: Double, _ alpha: Double) {
        let r = 137 + 175*v
        let g = 56 + 164*v
        let b = 13 + 62*v + 108*max(0,v-0.68)
        pixels.set(i,r,g,b,alpha)
    }
}
