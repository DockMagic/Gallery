import SwiftUI
import DockMagicKit
import AppKit

expect(Shower.tilt(0) == 0 && Shower.tilt(0.48) == 1, "Leaf dips on entry")
expect(Shower.tilt(0.96) < 0 && Shower.tilt(2) == 0, "Leaf overshoots and settles")
expect(Shower.tilt(10) == 0, "Holding the pointer still doesn't repeat the pour")
for i in 0...1 {
    let period = 2.74 + Double(i)*0.53
    let release = period * (0.81 - 0.36 - Double(i)*0.31)
    let a = Shower.droplet(release, i)
    let b = Shower.droplet(release + period*0.04, i)
    let c = Shower.droplet(release + period*0.08, i)
    expect(abs(a.radius-1.53) < 0.001, "Bead is full just before falling")
    expect(b.distance > a.distance && c.distance-b.distance > b.distance-a.distance, "Drip accelerates")
    expect(abs(Shower.droplet(release+period, i).distance-a.distance)<0.001, "Drip repeats")
}

for side in [false,true] {
    for depth: CGFloat in [32,48,56,84] {
        for span: CGFloat in [94,240,854,1620] {
            let size = side ? CGSize(width: depth, height: span) : CGSize(width: span, height: depth)
            let bar = CGRect(origin:.zero, size:size)
            let leaves = Garden(size:size, side:side, controls:[]).leaves
            expect(leaves.allSatisfy { bar.contains($0.tip) }, "Tips fit resized bar")
            let tile = CGRect(x: 3, y: 4, width: side ? depth-6 : min(depth*2.8,span-8), height: side ? min(depth*1.5,span-8) : depth-8)
            let idle = Shower.sprig(tile,size,side,0)
            let tipped = Shower.sprig(tile,size,side,0.5)
            expect(tipped.tip.y > idle.tip.y+2 && tile.contains(tipped.tip), "Leaf tips down inside tile")
            expect(Shower.stream(tile,size,side,0.1).isEmpty && Shower.stream(tile,size,side,1.1).isEmpty, "Finite pour")
            expect(tipped.breadth >= abs(tipped.tip.x-tipped.base.x)*0.08, "Blade has a broad profile")
            let splash = Shower.stream(tile,size,side,0.72)
            expect(splash.boundingRect.height > tile.height*0.25, "Stream visible at splash")
            let path = Shower.stream(tile,size,side,0.59)
            expect(!path.isEmpty && tile.contains(path.boundingRect), "Stream stays on tile")
            expect(abs(path.boundingRect.maxY-(tile.maxY-2))<0.01, "Water hits lower rim")
        }
    }
}

// Sample the static leaf shadows inside the text band.
MainActor.assumeIsolated {
    let table = (0...255).map { component -> Double in
        let channel = Double(component) / 255
        return channel <= 0.04045 ? channel / 12.92 : pow((channel + 0.055) / 1.055, 2.4)
    }
    let samples = [(872, 48, false), (56, 420, true), (180, 42, false),
                   (40, 150, true), (1350, 76, false), (76, 900, true)]
    for (w, h, side) in samples {
        let size = CGSize(width: w, height: h)
        let depth = side ? size.width : size.height
        let length = side ? size.height : size.width
        let margin: CGFloat = side ? 16 : 8
        let span = min((length-2*margin-6)/2, depth*(side ? 1.3 : 2.8))
        let frames = [margin, length-margin-span].map { origin in
            side ? CGRect(x: 2, y: origin, width: depth-4, height: span)
                 : CGRect(x: origin, y: 4, width: span, height: depth-8)
        }
        let garden = Garden(size: size, side: side, controls: [], tiles: frames)
        let view = garden.frame(width: size.width, height: size.height)
        let renderer = ImageRenderer(content: view)
        let bitmap = NSBitmapImageRep(cgImage: renderer.cgImage!)
        var brightest = 0.0
        var brightMargins = [0, 0]
        let bands = frames.map { $0.insetBy(dx: side ? 8 : 6, dy: side ? 10 : 6) }
        for x in 0..<w {
            for y in 0..<h {
                let c = bitmap.colorAt(x: x, y: y)!.usingColorSpace(.sRGB)!
                let red = table[Int((c.redComponent * 255).rounded())]
                let green = table[Int((c.greenComponent * 255).rounded())]
                let blue = table[Int((c.blueComponent * 255).rounded())]
                let luminance = 0.2126*red + 0.7152*green + 0.0722*blue
                let point = CGPoint(x: Double(x)+0.5, y: Double(y)+0.5)
                if bands.contains(where: { $0.contains(point) }) {
                    brightest = max(brightest, luminance)
                } else if luminance > 0.25 {
                    brightMargins[(side ? point.y : point.x) < length*0.5 ? 0 : 1] += 1
                }
            }
        }
        expect(brightMargins.allSatisfy { $0 > 10 }, "Both fronds retain glossy highlights")
        let contrast = 1.05 / (0.05 + brightest)
        print(w, h, "minimum white contrast", contrast)
        expect(contrast >= 4.5, "White on shaded foliage")
    }
}
