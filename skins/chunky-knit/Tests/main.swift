import SwiftUI

// Exercise both one-tile and long Docks, at several tile sizes.
func fixture(_ side: Bool, _ count: Int, _ thickness: CGFloat) -> Pattern {
    var tiles = [CGRect]()
    var buttons = [CGRect]()
    var pos: CGFloat = side ? 24 : 12
    for i in 0..<count {
        let length = CGFloat(1+i%3) * (thickness-6)
        tiles.append(side ? CGRect(x:3,y:pos,width:thickness-6,height:length)
                          : CGRect(x:pos,y:6,width:length,height:thickness-12))
        pos += length + (side ? 5 : 10)
    }
    if side {
        let pin = CGRect(x:thickness/2-8,y:4,width:16,height:16)
        let line = CGRect(x:8,y:pos+2,width:thickness-16,height:1)
        let b = min(22,(thickness-16)/2)
        buttons = [CGRect(x:thickness/2-b-2,y:pos+12,width:b,height:b),
                   CGRect(x:thickness/2+2,y:pos+12,width:b,height:b)]
        return Pattern(size:CGSize(width:thickness,height:pos+12+b+9),side:true,
                       tiles:tiles,buttons:buttons,pin:pin,divider:line)
    }
    let line = CGRect(x:pos+3,y:10,width:1,height:thickness-20)
    let b = (thickness-16)/2
    buttons = [CGRect(x:pos+28,y:6,width:b,height:b),CGRect(x:pos+28,y:b+10,width:b,height:b)]
    return Pattern(size:CGSize(width:pos+28+b+24,height:thickness),side:false,
                   tiles:tiles,buttons:buttons,pin:nil,divider:line)
}

func check(_ layout: Pattern) {
    let slots = layout.tiles+layout.buttons+[layout.pin,layout.divider].compactMap{$0}
    let bounds = CGRect(origin:.zero,size:layout.size)
    let braids = layout.braids()
    expect(braids.count >= layout.tiles.count+1,"both cable ends and all gaps")
    expect(braids.allSatisfy { braid in
        bounds.contains(braid) && slots.allSatisfy { $0.intersection(braid).isEmpty }
    },"whole cables away from controls and tiles")
    expect(layout.hem >= 5 && slots.allSatisfy { $0.maxY <= bounds.maxY-layout.hem },"clear cuff")
    var clear = true
    for frame in 0..<64 {
        let path = Strand.path(layout,time:Double(frame)/8)
        let thread = path.strokedPath(StrokeStyle(lineWidth:3,lineCap:.round,lineJoin:.round))
        if path.isEmpty || !bounds.contains(thread.boundingRect) { clear = false }
        for r in slots where thread.boundingRect.intersects(r) {
            if !thread.intersection(Path(r)).cgPath.isEmpty { clear = false }
        }
    }
    expect(clear,"yarn stays in bounds and away from controls over a complete cycle")
}

for side in [false,true] {
    for count in [1,2,11] {
        for thickness: CGFloat in [44,77,104] {
            check(fixture(side,count,thickness))
        }
    }
}
let rest = Puff.scale(0), hover = Puff.scale(1), pressed = Puff.scale(1.35)
expect(rest == CGSize(width:1,height:1),"normal stitch proportions")
expect(hover.width > 1.2 && hover.height < 0.85,"visible squish on hover")
expect(pressed.width > hover.width && pressed.height < hover.height && pressed.height > 0.5,"deeper press")
let phases = (0...64).map { Strand.wave(7,time:Double($0)/8) }
expect(abs(phases.first!-phases.last!) < 0.0001,"eight second period")
expect(phases.max()!-phases.min()! > 1,"visible movement")
expect(zip(phases,phases.dropFirst()).allSatisfy { abs($0-$1) <= 0.1 },"calm frame steps")

func linear(_ s:Double) -> Double {
    s <= 0.04045 ? s/12.92 : pow((s+0.055)/1.055,2.4)
}
func luminance(_ r:Double, _ g:Double, _ b:Double) -> Double {
    0.2126*linear(r)+0.7152*linear(g)+0.0722*linear(b)
}
func luminance(_ color:Color) -> Double {
    let c = color.resolve(in:EnvironmentValues())
    return luminance(Double(c.red),Double(c.green),Double(c.blue))
}
let data = Wool.knit.dataProvider!.data! as Data
for ink in [Berry.cocoa,Berry.chestnut] {
    let dark = luminance(ink)
    // Average each 4x4 group of fibres (approximately a point of knit).
    var worst = 100.0
    for y in stride(from:0,to:Wool.knit.height,by:4) {
        for x in stride(from:0,to:Wool.knit.width,by:4) {
            var rgb = [0.0,0.0,0.0]
            for j in 0..<4 {
                for i in 0..<4 {
                    let idx = ((y+j)*Wool.knit.width+x+i)*4
                    for k in 0..<3 { rgb[k] += Double(data[idx+k])/(16*255) }
                }
            }
            let plain = luminance(rgb[0]*0.45+0.55,rgb[1]*0.45+0.53,rgb[2]*0.45+0.48)
            let press = luminance(rgb[0]*0.4+0.6,rgb[1]*0.4+0.426,rgb[2]*0.4+0.36)
            worst = min(worst,(min(plain,press)+0.05)/(dark+0.05))
        }
    }
    print("Estimated minimum plain and pressed contrast",worst)
    expect(worst >= 4.5,"brown text contrast")
}
