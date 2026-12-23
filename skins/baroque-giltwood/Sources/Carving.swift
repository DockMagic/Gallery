import SwiftUI
import Foundation

// Small height fields in carving coordinates. Each stamp is lit once, including
// the mirrored versions, so the light comes from the same window on every edge.
private struct Relief {
    static let resolution = 4
    let width: Int
    let height: Int
    var z: [Double]

    init(_ w: Int, _ h: Int) {
        width = w * Self.resolution
        height = h * Self.resolution
        z = Array(repeating: 0, count: width * height)
    }

    // Sweep a rounded chisel along a cubic. The four widths let a lobe swell
    // and then turn back to a sharp point independently of the bend.
    mutating func sweep(_ x: [Double], _ y: [Double], _ radii: [Double], _ base: Double) {
        let s = Double(Self.resolution)
        for i in 0...90 {
            let t = Double(i) / 90
            let u = 1 - t
            func blend(_ a: [Double]) -> Double {
                let p = u*u*u*a[0] + 3*u*u*t*a[1]
                return p + 3*u*t*t*a[2] + t*t*t*a[3]
            }
            let cx = blend(x)*s, cy = blend(y)*s, r = blend(radii)*s
            if r < 0.1 { continue }
            for j in max(0,Int(cy-r))...min(height-1,Int(cy+r)) {
                let dy = Double(j) - cy
                for k in max(0,Int(cx-r))...min(width-1,Int(cx+r)) {
                    let dx = Double(k) - cx
                    let d = r*r - dy*dy - dx*dx
                    if d > 0 {
                        let a = j*width+k
                        z[a] = max(z[a], base + sqrt(d)/s)
                    }
                }
            }
        }
    }

    mutating func leaf(transposed: Bool) {
        func lobe(_ x: [Double], _ y: [Double], _ r: [Double], _ base: Double) {
            sweep(transposed ? y : x, transposed ? x : y, r, base)
        }
        // Undercut leaf, turned tip, central rib and a pair of split lobes.
        lobe([5,10,14,22], [4,1,7,2.5], [1.2,5,2,0], 0.35)
        lobe([5,11,12,18], [3,0,1,0.4], [1.4,2.7,1.1,0], 0.58)
        lobe([7,12,12,18], [4,3.5,9.2,6], [1,2.6,1.8,0], 0.76)
        lobe([8,11,9,13], [5,5.7,9,9.1], [1.1,2.5,0.9,0], 0.62)
        lobe([6,10,14,21.8], [3.4,0.5,6.9,2.4], [0.8,1.7,1.0,0], 2.03)
        lobe([9,11,14,17], [3,5,7.2,6.3], [0.25,0.9,0.4,0], 1.82)
    }

    static func volute() -> Relief {
        var r = Relief(26,26)
        // Two units of undercut beyond the outer moulding.
        r.leaf(transposed: true)
        r.leaf(transposed: false)
        r.sweep([1,2,2.5,5],[1,1.6,3,5],[0.1,2.3,2.3,1],1.6)
        r.sweep([6,1.8,1.5,6],[13,7,2,2.4],[0,2.4,2.8,1.7],2.7)
        r.sweep([6,11.8,11.6,6.5],[2.4,2.6,10.5,9.6],[1.7,1.9,1.05,1.1],2.7)
        r.sweep([6.5,3.6,4.6,6.5],[9.6,9.2,5.6,6.4],[1.1,0.75,0.7,1.25],2.7)
        return r
    }

    static func moulding() -> Relief {
        var r = Relief(72,8)
        for j in 0..<r.height {
            let v = Double(j) / Double(r.height)
            for k in 0..<r.width {
                let u = Double(k)/Double(r.width)
                let angle = 2 * Double.pi * (8*u + 0.155*(v-0.5) + 0.055*sin(12.566*u))
                let groove = pow(0.5 + 0.5*cos(angle),0.69)
                let h: Double
                if v < 0.22 {
                    h = 0.6 + 1.3*sin(v/0.22 * .pi)
                } else if v < 0.79 {
                    let t = (v-0.22)/0.57
                    h = 0.65 + sin(t * .pi) * (2.15 - 1.87*groove) + 0.4*t
                } else {
                    h = 0.45 + 1.12*sin((v-0.79)/0.21 * .pi)
                }
                r.z[j*r.width+k] = h
            }
        }
        return r
    }

    func lit(_ lx: Double, _ ly: Double, strip: Bool) -> CGImage? {
        var bytes = [UInt8](repeating: 0, count: width*height*4)
        let s = Self.resolution
        func sample(_ x: Int, _ y: Int) -> Double {
            if y < 0 || y >= height { return 0 }
            if strip { return z[y*width+(x+width)%width] }
            return (0..<width).contains(x) ? z[y*width+x] : 0
        }
        // Red bole exposed in the cuts, old gold, burnished gold, lamplight.
        let ramp = [[38.0,12,5],[89,37,9],[151,77,20],[205,135,46],
                    [239,187,87],[255,224,148],[255,249,211]]
        var grain: UInt32 = 131
        for y in 0..<height {
            for x in 0..<width {
                let a = y*width+x, h = z[a]
                guard h > 0 else { continue }
                let dx = (sample(x-1,y)-sample(x+1,y))*Double(s)*0.5
                let dy = (sample(x,y-1)-sample(x,y+1))*Double(s)*0.5
                let len = sqrt(1+dx*dx+dy*dy)
                let light = (dx*lx + dy*ly + 0.54)/len
                let spec = (dx*lx*0.58 + dy*ly*0.58 + 0.872)/len
                let surround = sample(x-s,y)+sample(x+s,y)+sample(x,y-s)+sample(x,y+s)
                let occlusion = min(2.2, max(0, surround*0.25-h)*1.86)
                grain = grain &* 1664525 &+ 1013904223
                let patina = Double(grain >> 24)/450 - 0.31
                let sheen = 2.05 + light*2.63 + 2.6*pow(max(0,spec),24)
                let value = min(5.999,max(0,sheen + patina - occlusion))
                let i = Int(value)
                for c in 0..<3 {
                    let lo = ramp[i][c], hi = ramp[i+1][c]
                    bytes[4*a+c] = UInt8(lo+(hi-lo)*(value-Double(i)))
                }
                bytes[4*a+3] = 255
            }
        }
        guard let data = CGDataProvider(data: Data(bytes) as CFData) else { return nil }
        return CGImage(width: width,height: height,bitsPerComponent: 8,bitsPerPixel: 32,
                       bytesPerRow: width*4,space: CGColorSpaceCreateDeviceRGB(),
                       bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
                       provider: data,decode: nil,shouldInterpolate: true,intent: .defaultIntent)
    }
}

enum Gilding {
    static let corners: [CGImage?] = {
        let relief = Relief.volute()
        return [(-0.44,-0.72),(0.44,-0.72),(0.44,0.72),(-0.44,0.72)].map {
            relief.lit($0.0, $0.1, strip: false)
        }
    }()
    static let runs: [CGImage?] = {
        let relief = Relief.moulding()
        return [(-0.44,-0.72),(-0.72,0.44),(0.44,0.72),(0.72,-0.44)].map {
            relief.lit($0.0, $0.1, strip: true)
        }
    }()
}
