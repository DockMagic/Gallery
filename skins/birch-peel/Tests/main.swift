import Foundation

for side in [false, true] {
    for width: CGFloat in [32,45,90,225] {
        for height: CGFloat in [32,42,50,72] {
            let tile = CGRect(x:10,y:3,width:width,height:height)
            let margin = min(side ? 4.7 : 3.6,height*0.094)
            let full = Peel(tile,margin,1,0)
            expect(full.reach >= 19, "Visible travel")
            expect(Peel(tile,margin,1,1).reach < full.reach - 3, "Press retracts curl")
            for frame in 0...50 {
                for pressure: CGFloat in [0,0.5,1] {
                    let peel = Peel(tile,margin,CGFloat(frame)/50,pressure)
                    expect(peel.outer >= 1 && peel.outer + peel.breadth <= tile.minY + margin + 0.001, "Rim excludes paper")
                    for station in 0...32 {
                        let t = CGFloat(station)/32
                        let shadow = peel.crest(t) + peel.diameter*(0.5 + 2*sin(.pi*t)/3)
                        expect(shadow <= width-2, "Shadow fits along edge")
                        expect(peel.crest(t)-peel.diameter*0.5 >= peel.rim(t), "Fold stays on exposed bark")
                    }
                }
            }
        }
    }
}

import SwiftUI
import DockMagicKit

// Render without a proposed size, as a host measuring the skin would.
MainActor.assumeIsolated {
    let tiles = (0..<19).map {
        CGRect(x:3,y:10+CGFloat($0)*52,width:62.81579,height:46.81579)
    }
    let tall = CGSize(width:68.81579,height:1050)
    let wide = CGSize(width:tall.height,height:tall.width)
    let horizontal = tiles.map { CGRect(x:$0.minY,y:$0.minX,width:$0.height,height:$0.width) }
    for c in [SkinContext(size:tall,edge:.right,tiles:tiles),
              SkinContext(size:tall,edge:.left,tiles:tiles),
              SkinContext(size:wide,edge:.bottom,tiles:horizontal),
              SkinContext(size:wide,edge:.bottom)] {
        expect(!c.isPreview && c.dockVisible, "Live context")
        let renderer = ImageRenderer(content: BirchPeelSkin().background(c))
        guard let image = renderer.cgImage else {
            expect(false,"Skin produced no image")
            continue
        }
        expect(image.width == Int(c.size.width.rounded()) && image.height == Int(c.size.height.rounded()),"Full Dock dimensions")
        var pixels = [UInt8](repeating:0,count:32*32*4)
        pixels.withUnsafeMutableBytes { buffer in
            let bitmap = CGContext(data:buffer.baseAddress,width:32,height:32,bitsPerComponent:8,bytesPerRow:128,
                                   space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue)
            bitmap?.draw(image,in:CGRect(x:0,y:0,width:32,height:32))
        }
        // Sample the interior, excluding the irregular transparent perimeter.
        let visible = stride(from:0,to:pixels.count,by:4).filter { i in
            (2..<30).contains(i/128) && (2..<30).contains(i/4 % 32) && pixels[i+3] > 200 && pixels[i] > 160
        }
        expect(visible.count > 28*28*95/100,"Light bark covers the Dock even before tiles arrive")
        print(c.edge,image.width,image.height,visible.count)
    }
}
