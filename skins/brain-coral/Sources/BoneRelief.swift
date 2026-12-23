import SwiftUI

// Compute the dry relief once per layout. The deepest cut wins where
// branches meet, so two channels merge without a seam or a dark spot.
struct BoneRelief {
    let width, height: Int
    let resolution: CGFloat
    let unit: CGFloat
    var cuts: [Float]

    init(_ reef: Reef) {
        resolution = min(2.25, 2.2/reef.scale, 5000/max(1,reef.length))
        width = max(1,Int(ceil(reef.length*resolution)))
        height = max(1,Int(ceil(reef.depth*resolution)))
        unit = reef.scale*resolution
        cuts = Array(repeating:0,count:width*height)
        carve(reef.grooves, radius:4.55, depth:1)
        carve(reef.forks, radius:4.25, depth:0.92)
        carve(reef.outline, radius:3.3, depth:0.62)
    }

    mutating func carve(_ path: Path, radius: CGFloat, depth: Float) {
        let extent = max(1,Int(ceil(radius*unit)))
        // Subpixel offsets place the valleys on the same curves as the dye.
        var tips = [[Float]]()
        for v in 0...3 {
            for u in 0...3 {
                var tip: [Float] = []
                for j in -extent...extent {
                    for i in -extent...extent {
                        let r = hypot(CGFloat(i)-CGFloat(u)/4,CGFloat(j)-CGFloat(v)/4)/(radius*unit)
                        let t = Float(max(0,1-r))
                        tip.append(depth*t*t*(2.65-1.65*t))
                    }
                }
                tips.append(tip)
            }
        }
        let stride = extent*2+1
        func stamp(_ x: CGFloat,_ y: CGFloat) {
            let sx = Int((x*4-2).rounded()), sy = Int((y*4-2).rounded())
            let ix = (sx >> 2) - extent, iy = (sy >> 2) - extent
            let tip = tips[(sy & 3)*4 + (sx & 3)]
            let left = max(0,ix), right = min(width,ix+stride)
            let top = max(0,iy), bottom = min(height,iy+stride)
            guard left < right, top < bottom else { return }
            for row in top..<bottom {
                let start = row*width
                let offset = (row-iy)*stride-ix
                for col in left..<right {
                    let d = tip[offset+col]
                    if d > cuts[start+col] { cuts[start+col] = d }
                }
            }
        }
        var last: CGPoint?
        path.forEach { element in
            switch element {
            case .move(let p): last = p
            case .line(let p):
                if let a = last {
                    let dx = (p.x-a.x)*resolution, dy = (p.y-a.y)*resolution
                    let count = max(1, Int(ceil(hypot(dx,dy)/1.6)))
                    for k in 0..<count {
                        let t = CGFloat(k)/CGFloat(count)
                        stamp(a.x*resolution+t*dx,a.y*resolution+t*dy)
                    }
                }
                last = p
            default: break
            }
        }
    }

    func image(side: Bool) -> CGImage? {
        var rgba = [UInt8](repeating:255,count:width*height*4)
        let lx: Float = side ? 0.82 : 0.48
        let ly: Float = side ? 0.48 : 0.82
        let steepness = Float(unit)*1.32
        for y in 0..<height {
            let v = Float(2*y)/Float(height)-1
            let dome = v*(v*15+6)
            let start = y*width
            for x in 0..<width {
                let i = start+x
                let d = cuts[i]
                let gx = (cuts[start+max(x-1,0)]-cuts[start+min(x+1,width-1)])*steepness
                let gy = (cuts[max(i-width,0)]-cuts[min(i+width,cuts.count-1)])*steepness
                let n = (0.93+gx*lx+gy*ly)/sqrt(1+gx*gx+gy*gy)
                let core = d*d*d
                let ambient = 1-d
                let highlight = max(0,n-0.89)*ambient
                let light = (n-0.84)*63 + highlight*67 - dome
                let warm = d*0.51+core*0.49
                let r = 245 + light - warm*121
                let g = 228 + light + 14*highlight - warm*149
                let b = 199 + light + 41*highlight - warm*159
                rgba[i*4] = UInt8(clamping:Int(r))
                rgba[i*4+1] = UInt8(clamping:Int(g))
                rgba[i*4+2] = UInt8(clamping:Int(b))
            }
        }
        guard let provider = CGDataProvider(data:Data(rgba) as CFData) else { return nil }
        return CGImage(width:width,height:height,bitsPerComponent:8,bitsPerPixel:32,bytesPerRow:width*4,
                       space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGBitmapInfo(rawValue:CGImageAlphaInfo.noneSkipLast.rawValue),
                       provider:provider,decode:nil,shouldInterpolate:true,intent:.defaultIntent)
    }
}
