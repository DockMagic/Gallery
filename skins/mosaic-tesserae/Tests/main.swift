import SwiftUI

for position in [0.0,0.25,0.5,0.75,1] {
    let peak = (position+0.12)*15/1.24
    expect(Mosaic.shine(peak,position:position) > 0.99,"gold sweep reaches each point")
    expect(Mosaic.shine(peak+0.7,position:position) < 0.15,"glint fades")
}
for d in [-8.0,0,5,11] {
    let age = (d+10)/27
    expect(Mosaic.crest(age,distance:d) > 0.99,"outward crest")
    expect(Mosaic.crest(1.35,distance:d) == 0,"returns to blue")
}
for side in [false,true] {
    for n in [1,5,16] {
        func rect(_ u:Double,_ v:Double,_ a:Double,_ b:Double) -> CGRect {
            side ? CGRect(x:v,y:u,width:b,height:a) : CGRect(x:u,y:v,width:a,height:b)
        }
        let start = side ? 18.0 : 8.0
        let span = side ? 56.0 : 136.0
        let w = side ? 58.0 : 50.0
        let end = start+Double(n)*span
        let tiles = (0..<n).map { rect(start+Double($0)*span,4,span-6,w-8) }
        let controls = [rect(end,10,1,w-20),rect(end+12,4,16,18),rect(end+12,26,16,18)] + (side ? [rect(4,23,12,12)] : [])
        let size = rect(0,0,end+42,w).size
        let h = tiles.last!
        let m = Mosaic(size:size,side:side,tiles:tiles,controls:controls,hover:h)
        expect(m.trim.count > 30,"border")
        expect(!m.flowers.isEmpty,"whole flowers")
        for box in m.flowers + m.trim.map({$0.path.boundingRect}) + m.ripple.map({$0.0.path.boundingRect}) {
            expect(!controls.contains(where: {$0.intersects(box)}),"control clearance")
        }
        let ring = m.ripple.filter { abs($0.1)<3 && $0.2 == 1 }.map { $0.0.center }
        expect(ring.contains{$0.x < h.minX+3} && ring.contains{$0.x > h.maxX-3},"both sides")
        expect(ring.contains{$0.y < h.minY+3} && ring.contains{$0.y > h.maxY-3},"top and bottom")
        print(size,m.flowers.count,ring.count)
    }
}

func luminance(_ hex:Int) -> Double {
    func linear(_ channel:Int) -> Double {
        let v = Double(channel & 255)/255
        return v < 0.04045 ? v/12.92 : pow((v+0.055)/1.055,2.4)
    }
    return 0.2126*linear(hex>>16)+0.7152*linear(hex>>8)+0.0722*linear(hex)
}
for text in [0xffffff,0xd5e6ff] {
    for ground in [0x08245c,0x03123a,0x144386,0x08255a] {
        expect((luminance(text)+0.05)/(luminance(ground)+0.05)>4.5,"plate contrast")
    }
}
