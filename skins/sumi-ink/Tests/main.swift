import SwiftUI

for tile in [CGRect(x:12,y:6,width:328,height:65), CGRect(x:3,y:25,width:40,height:98),
             CGRect(x:3,y:9,width:38,height:38), CGRect(x:3,y:24,width:71,height:69),
             CGRect(x:12,y:6,width:65,height:65), CGRect(x:12,y:6,width:500,height:48)] {
    let dock = CGSize(width:tile.maxX+tile.minX, height:tile.maxY+tile.minY)
    let drop = InkDrop(tile:tile,dock:dock,small:false)
    let target = drop.bounds
    var last = Diffusion(0, pressed:false)
    let start = last.area(tile,within:target)
    expect(start.width == start.height && start.width < 0.4 * min(tile.width,tile.height), "Round initial drop")
    for i in 1...100 {
        let ink = Diffusion(CGFloat(i)/100, pressed:false)
        let a = ink.area(tile,within:target)
        expect(abs(a.midX-tile.midX) < 0.001 && abs(a.midY-tile.midY) < 0.001, "Stays centered")
        expect(ink.density <= last.density && ink.reach >= last.reach, "Spreads then pales")
        last = ink
    }
    expect(abs(last.density-0.45) < 0.001, "Light wash remains")
    let rim = drop.layers[0].offsetBy(dx:target.minX,dy:target.minY)
    expect(rim.boundingRect.contains(tile.insetBy(dx:-2,dy:-2)), "Ink extends in all four directions")
    expect(rim.contains(CGPoint(x:tile.midX,y:tile.midY)), "Drop has a solid core")
    let canvas = CGRect(origin:.zero,size:target.size).insetBy(dx:-0.001,dy:-0.001)
    for path in drop.layers+[drop.pools] {
        expect(canvas.contains(path.boundingRect), "No clipped ink at \(tile) in \(path.boundingRect)")
    }
    var covered = 0
    for i in 0..<20 {
        for j in 0..<20 {
            let q = CGPoint(x:target.minX+target.width*(CGFloat(i)+0.5)/20,
                            y:target.minY+target.height*(CGFloat(j)+0.5)/20)
            if rim.contains(q) { covered += 1 }
        }
    }
    print("Blot coverage",tile.size,Double(covered)/400)
    expect((205...348).contains(covered),"Generous irregular silhouette with open corners")
    let button = InkDrop(tile:tile,dock:dock,small:true)
    expect(button.bounds.width <= tile.width+3, "Compact button ink")
}
expect(Diffusion(0.55/Diffusion.duration,pressed:false).reach == 1, "Spread finishes in just over half a second")
expect(Diffusion(0.2/Diffusion.duration,pressed:false).density == 1, "Drop starts black")
expect(Diffusion(1,pressed:true).density == 1, "Press deepens ink")
expect(abs(Landscape.drift(0,1)-Landscape.drift(12,1)) > 0.5, "Mist moves")
for t in 0..<100 {
    let v = Double(t)/6
    expect(abs(Landscape.drift(v,2)-Landscape.drift(v+1.0/6,2)) <= 0.031, "Slow continuous motion")
}

func verify(_ s: CGSize, side: Bool, tile: CGRect, d: CGRect, pin: CGRect?, buttons: [CGRect]) {
    let art = Details(size:s,side:side,tiles:[tile],divider:d,pin:pin,buttons:buttons)
    let band = InkDrop.band(for:[tile], side:side)
    let bloom = InkDrop(tile:tile,dock:s,small:false,tileBand:band)
    expect(bloom.bounds.contains(tile.insetBy(dx:-1,dy:-1)), "Room around the tile")
    expect(!bloom.bounds.intersects(d), "Ink avoids the divider")
    if let pin { expect(!bloom.bounds.intersects(pin), "Ink avoids the pin") }
    let pieces = [art.pine,art.seal,art.boat].compactMap { $0 }
    let bounds = CGRect(origin:.zero,size:s)
    let frames = [tile,d]+buttons+[pin].compactMap { $0 }
    expect(art.pine != nil && art.seal != nil,"Pine and seal at \(s)")
    for (i,p) in pieces.enumerated() {
        expect(bounds.contains(p), "Complete detail")
        expect(!frames.contains { $0.intersects(p) }, "Clear controls")
        expect(!pieces.prefix(i).contains { $0.intersects(p) }, "Separate details")
    }
    if !side, let branch = art.pine {
        let right = buttons.map(\.maxX).max() ?? d.maxX
        expect(branch.minX >= right+s.height*0.05, "Pine beyond controls with a clear margin")
        if let boat = art.boat {
            expect(boat.minY > tile.maxY && boat.maxX < d.minX-s.height*0.3, "Boat has its own water")
            expect(boat.width >= 18, "Visible hull")
        }
    }
    if min(s.width,s.height) > 50 { expect(art.boat != nil, "Skiff fits the water") }
}
for n: CGFloat in [1,0.72,0.58] {
    let scale = CGAffineTransform(scaleX:n,y:n)
    for length: CGFloat in [174,576,1388,2500] {
        let x = length-96
        verify(CGSize(width:length*n,height:77*n),side:false,
               tile:CGRect(x:12,y:6,width:x-12,height:65).applying(scale),
               d:CGRect(x:x+14,y:16,width:1,height:45).applying(scale),pin:nil,
               buttons:[6,41].map { CGRect(x:x+42,y:CGFloat($0),width:30,height:30).applying(scale) })
        verify(CGSize(width:77*n,height:length*n),side:true,
               tile:CGRect(x:3,y:24,width:71,height:length-74).applying(scale),
               d:CGRect(x:15,y:length-42,width:47,height:1).applying(scale),
               pin:CGRect(x:30,y:4,width:16,height:16).applying(scale),
               buttons:[14,41].map { CGRect(x:CGFloat($0),y:length-31,width:22,height:22).applying(scale) })
    }
}

// Include both overlapping edge washes over the strongest possible ink.
let sheet = Pigment.veil.resolve(in:EnvironmentValues())
let retained = pow(1-Diffusion(1,pressed:true).edgeOpacity,2)
func channel(_ x: Float) -> Double {
    pow((Double(x)*Pigment.glaze*retained+0.055)/1.055,2.4)
}
let light = 0.2126*channel(sheet.red)+0.7152*channel(sheet.green)+0.0722*channel(sheet.blue)
print("Contrast on full black ink with paper glaze", (light+0.05)/0.05)
expect((light+0.05)/0.05 > 4.5, "Hover text contrast")
