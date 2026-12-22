import SwiftUI
import DockMagicKit
import AppKit
func sampleBar(_ edge: DockEdge, _ depth: CGFloat, _ n: Int, _ hot: Int?, _ pressed: Int? = nil) -> SkinContext {
    let side = edge != .bottom
    var pos: CGFloat = side ? 18 : 8
    var tiles = [CGRect]()
    func rect(_ u: CGFloat, _ v: CGFloat, _ width: CGFloat, _ height: CGFloat) -> CGRect {
        side ? CGRect(x:v,y:u,width:height,height:width) : CGRect(x:u,y:v,width:width,height:height)
    }
    for i in 0..<n {
        let l = (depth-6) * [1,1.5,2.45,1.1][i%4]
        tiles.append(rect(pos,side ? 2.5:4,l,depth-(side ? 5:8)))
        pos += l + (side ? 3:6)
    }
    let length = pos + (side ? 34:55)
    let size = rect(0,0,length,depth).size
    var c = SkinContext(size:size,edge:edge,tiles:tiles,hoveredIndex:hot,pressedIndex:pressed)
    let d = min(side ? 16:19, (depth-6)/2)
    c.addButton = rect(length-d-(side ? 7:15),depth/2-d-1,d,d)
    c.settingsButton = rect(length-d-(side ? 7:15),depth/2+1,d,d)
    c.separator = rect(pos+(side ? 2:2),10,1,depth-20)
    if side { c.pinButton = CGRect(x:depth/2-6,y:3,width:12,height:12) }
    return c
}

for n in 1...4 {
    var peaks = Array(repeating: 0.0, count: n)
    var overlap = false
    for frame in 0...Int(2.9 * Double(n) * 16) {
        let t = Double(frame) / 8
        let light = (0..<n).map { Bubble.pulse(t, $0, n) }
        overlap = overlap || light.filter { $0 > 0 }.count > 1
        peaks = zip(peaks, light).map { max($0, $1) }
    }
    expect(!overlap && peaks.allSatisfy { $0 > 0.99 }, "Distinct, complete twinkles, count \(n)")
}
for length: CGFloat in [80, 250, 1040, 2800] {
    let period = max(13,length / 34)
    let sweep = (0...2000).map { Bubble.sweep(Double($0)/8,length:length) }
    let motion = zip(sweep,sweep.dropFirst()).map { ($1-$0+length).truncatingRemainder(dividingBy:length) }
    expect(motion.allSatisfy { $0 > 0 && $0 <= 4.251 }, "Slow forward sweep at \(length)")
    expect(abs(Bubble.sweep(period,length:length)-sweep[0]) < 0.001,"Seamless cycle")
}

for edge in [DockEdge.bottom, .left, .right] {
    let side = edge != .bottom
    for depth: CGFloat in [32,36,40,48,56,64,82,100] {
        for n in [1,2,3,7,18,28] {
            let c = sampleBar(edge,depth,n,0)
            let bounds = CGRect(origin:.zero,size:c.size)
            let controls = [c.separator,c.pinButton,c.settingsButton,c.addButton].compactMap { $0 }
            let stars = Glint.positions(size:c.size,side:side,tiles:c.tiles,controls:controls)
            let label = "\(edge) \(depth) pt, \(n) tiles"
            expect(stars.count >= 2 && stars.count <= 4,"Sparkle count \(label), got \(stars.count)")
            for star in stars {
                expect(bounds.contains(star.frame) && star.frame.width >= 5.5 && star.frame.height >= 7,"Whole sparkle")
                expect(!(c.tiles + controls).contains { $0.intersects(star.frame) },"Clear decorations \(label)")
            }
            for (index,tile) in c.tiles.enumerated() {
                let cold = Bubble.plate(tile,0,side:side,button:false)
                let hot = Bubble.plate(tile,1,side:side,button:false)
                expect(hot.contains(tile) && hot.width > cold.width && hot.height > cold.height,"Full hover \(label)")
                let outside = hot.insetBy(dx:-1.175,dy:-1.175)
                expect(bounds.contains(outside) && !controls.contains { $0.intersects(outside) },"Clear controls \(label)")
                expect(!c.tiles.enumerated().contains { $0.offset != index && $0.element.intersects(outside) },"Clear neighbors")
            }
        }
    }
}

// Sample the rendered pill, including its sides where the smallest labels sit.
func luminance(_ rgb: Int) -> Double {
    func component(_ n: Int) -> Double {
        let v = Double(n & 255)/255
        return v <= 0.04045 ? v/12.92 : pow((v+0.055)/1.055,2.4)
    }
    return 0.2126*component(rgb >> 16)+0.7152*component(rgb >> 8)+0.0722*component(rgb)
}
@MainActor func contrastTests() {
    for edge in [DockEdge.bottom, .left, .right] {
        for depth: CGFloat in [32,40,48,56,64,82,100] {
            for state in 0...2 {
                let c = sampleBar(edge,depth,4,state == 0 ? nil:2,state == 2 ? 2:nil)
                let renderer = ImageRenderer(content: BubbleBar(c:c))
                guard let cg = renderer.cgImage else { expect(false,"Rendered bar"); continue }
                let bitmap = NSBitmapImageRep(cgImage:cg)
                var minimum = 1.0
                for tile in c.tiles {
                    for x in stride(from:Int(tile.minX)+5,through:Int(tile.maxX)-5,by:2) {
                        for y in stride(from:Int(tile.minY)+8,through:Int(tile.maxY)-8,by:2) {
                            guard let pixel = bitmap.colorAt(x:x,y:y)?.usingColorSpace(.sRGB) else {
                                expect(false,"Read sample"); continue
                            }
                            let rgb = (Int(pixel.redComponent*255)<<16) + (Int(pixel.greenComponent*255)<<8) + Int(pixel.blueComponent*255)
                            minimum = min(minimum,luminance(rgb))
                        }
                    }
                }
                let ratios = [Bubble.primary,Bubble.secondary].map { (minimum+0.05)/(luminance($0)+0.05) }
                print(edge,depth,state,ratios.min()!)
                expect(ratios.min()! >= 4.5,"Navy contrast \(edge) state \(state)")
            }
        }
    }
}
MainActor.assumeIsolated { contrastTests() }
