import DockMagicKit
import SwiftUI

// Test actual layer geometry with both tight and roomy control ends.
func sampleDock(_ edge: DockEdge, _ count: Int, _ d: CGFloat) -> SkinContext {
    let bottom = edge == .bottom
    var p: CGFloat = bottom ? 12 : 0.33*d
    var tiles: [CGRect] = []
    for i in 0..<count {
        let span = d*(bottom ? [0.72,2.4,4.6,1.2][i%4] : [0.70,1.4,0.95][i%3])
        let tile = bottom ? CGRect(x:p,y:d*0.09,width:span,height:d*0.82)
                          : CGRect(x:d*0.055,y:p,width:d*0.89,height:span)
        tiles.append(tile)
        p += span + (bottom ? 10 : 4)
    }
    let size = bottom ? CGSize(width:p+1.17*d,height:d) : CGSize(width:d,height:p+0.64*d)
    var c = SkinContext(size:size,edge:edge,tiles:tiles)
    if bottom {
        c.separator = CGRect(x:p+1,y:d*0.16,width:1,height:d*0.68)
        c.addButton = CGRect(x:p+d*0.42,y:0.1*d,width:d*0.36,height:d*0.36)
        c.settingsButton = c.addButton?.offsetBy(dx:0,dy:d*0.44)
    } else {
        c.pinButton = CGRect(x:0.4*d,y:0.06*d,width:d*0.20,height:d*0.20)
        c.separator = CGRect(x:0.16*d,y:p+1,width:0.68*d,height:1)
        c.addButton = CGRect(x:0.18*d,y:p+0.17*d,width:0.28*d,height:0.28*d)
        c.settingsButton = c.addButton?.offsetBy(dx:0.36*d,dy:0)
    }
    return c
}

func verify(_ c:SkinContext) {
    let train = Train(c)
    let bar = CGRect(origin:.zero,size:c.size)
    let reserved = train.controls + [c.separator].compactMap { $0 }
    expect(train.field.count >= 2, "Layered field")
    expect(train.field.contains { train.bottom ? $0.tip.x > c.separator!.midX : $0.root.y > c.separator!.midY }, "End feathers")
    expect(!train.accents.isEmpty, "Bright accents")
    for f in train.accents {
        let box = CGRect(x:f.tip.x-f.width/2,y:f.tip.y,width:f.width,height:f.height)
        expect(bar.contains(box) && !(reserved+c.tiles).contains { $0.intersects(box) }, "Clear of widgets and controls")
        expect(f.height >= 13 && f.width >= 7, "No specks")
    }
    for f in train.field {
        let eye = CGRect(x:-20,y:5,width:40,height:48).applying(f.transform)
        expect(bar.contains(eye), "Whole eyes in the background")
    }
    for tile in c.tiles {
        var last: CGFloat = 0
        for i in 0...10 {
            let plumes = Display.plumes(tile,bar,CGFloat(i)/10)
            let spread = plumes.map { abs($0.tip.x-tile.midX) }.max()!
            expect(spread > last, "Fan opens continuously and reverses to fold")
            last = spread
            expect(plumes.count >= 3 && plumes.count%2 == 1, "Symmetric fan")
            for f in plumes {
                let eye = CGRect(x:-20,y:5,width:40,height:48).applying(f.transform)
                expect(bar.contains(eye) && !reserved.contains { $0.intersects(eye) }, "Hover eye clears controls")
                expect(f.root.y > f.tip.y, "Upright")
            }
        }
        expect(last > tile.width*0.28, "Fan spans tile")
    }
}

for edge in [DockEdge.bottom,.left,.right] {
    for count in [1,2,7,16] {
        for d:CGFloat in [42,60,78,110] { verify(sampleDock(edge,count,d)) }
    }
}
for i in 0..<20 {
    let a = Train.phase(0,i)
    let b = Train.phase(11,i)
    expect(abs(b-a-2*Double.pi)<1e-8, "Seamless cycle")
    expect(abs(Train.phase(1.0/6.0,i)-a)<0.1, "Small steps")
    expect(abs(sin(a)-sin(Train.phase(2.75,i)))+abs(cos(a)-cos(Train.phase(2.75,i))) > 1, "Light moves")
}

// Check the lightest possible resting artwork and hover centers.
func rgb(_ value:Int) -> [Double] {
    [16,8,0].map { Double((value >> $0) & 255)/255.0 }
}
func over(_ value:Int, _ alpha:Double, _ base:[Double]) -> [Double] {
    zip(rgb(value),base).map { $0*alpha + $1*(1-alpha) }
}
func luminance(_ color:[Double]) -> Double {
    let linear = color.map { $0 <= 0.04045 ? $0 / 12.92 : pow(($0+0.055)/1.055,2.4) }
    return 0.2126*linear[0]+0.7152*linear[1]+0.0722*linear[2]
}
let veiled = over(PeacockInk.veil,PeacockInk.fieldOpacity,rgb(0xffffff))
let lit = over(0xfff6b0,0.30,veiled)
let plate = over(PeacockInk.plate,PeacockInk.plateOpacity,lit)
let fan = over(PeacockInk.shade,PeacockInk.fanOpacity,rgb(0xffffff))
for text in [PeacockInk.cream, PeacockInk.gold] {
    for bg in [plate,over(0x109184,0.08,plate),fan,rgb(PeacockInk.hover)] {
        let ratio = (luminance(rgb(text))+0.05)/(luminance(bg)+0.05)
        print("Contrast",ratio)
        expect(ratio >= 4.5,"Cream and gold contrast")
    }
}
