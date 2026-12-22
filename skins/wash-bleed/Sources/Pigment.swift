import SwiftUI
import Foundation

// Smooth value noise at several scales gives the wet front a branching edge.
// Coordinates are in the paper plane, so the grain stays fixed as paint moves.
struct Grain {
    static func hash(_ i: Int, _ j: Int) -> Double {
        var h = UInt32(truncatingIfNeeded: i &* 374761393 &+ j &* 668265263)
        h = (h ^ (h >> 13)) &* 1274126177
        return Double(h ^ (h >> 16)) * (2 / 4294967295.0) - 1
    }

    static func noise(_ x: Double, _ y: Double) -> Double {
        let i = Int(floor(x)), j = Int(floor(y))
        let a = x - Double(i), b = y - Double(j)
        let u = a*a*(3-2*a), v = b*b*(3-2*b)
        let p = hash(i,j)*(1-u) + hash(i+1,j)*u
        let q = hash(i,j+1)*(1-u) + hash(i+1,j+1)*u
        return p + (q-p)*v
    }

    static func clamp(_ x: Double) -> Double { min(1, max(0, x)) }

    static func bitmap(_ width: Int, _ height: Int, pixel: (Int,Int) -> (Double,Double,Double,Double)) -> CGImage {
        var bytes = [UInt8]()
        bytes.reserveCapacity(width*height*4)
        for j in 0..<height {
            for i in 0..<width {
                let (r,g,b,a) = pixel(i,j)
                let alpha = clamp(a) * 255
                bytes.append(UInt8(clamp(r)*alpha))
                bytes.append(UInt8(clamp(g)*alpha))
                bytes.append(UInt8(clamp(b)*alpha))
                bytes.append(UInt8(alpha))
            }
        }
        let provider = CGDataProvider(data: Data(bytes) as CFData)!
        let space = CGColorSpace(name: CGColorSpace.sRGB)!
        let mode = CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue)
        return CGImage(width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32,
                       bytesPerRow: width*4, space: space, bitmapInfo: mode, provider: provider,
                       decode: nil, shouldInterpolate: true, intent: .defaultIntent)!
    }

    static let paper = bitmap(256,256) { i,j in
        let x = Double(i), y = Double(j)
        let fibre = noise(x*0.23,y*0.35) - noise(x*0.23+0.31,y*0.35+0.52)
        let tooth = 0.985 + 0.056*fibre + 0.041*hash(i,j) + 0.014*noise(x/14,y/14)
        return (tooth+0.012,tooth,tooth-0.024,1)
    }
}

enum Pigment: Int, CaseIterable {
    case cerulean, rose, ochre

    var ink: (Double,Double,Double) {
        switch self {
        case .cerulean: return (0.0,0.55,0.82)
        case .rose: return (0.92,0.19,0.37)
        case .ochre: return (0.95,0.60,0.04)
        }
    }

    // Each plate is made once. The two drop plates share the same contour,
    // letting pigment migrate from the wet centre to the dried tide mark.
    static let washes = allCases.map { $0.paint() }
    static let wet = Pigment.cerulean.paint(drop: true)
    static let dried = Pigment.cerulean.paint(drop: true, dry: true)

    func paint(drop: Bool = false, dry: Bool = false) -> CGImage {
        let width = drop ? 440 : 336, height = 192
        let (r,g,b) = ink
        let seed = drop ? 74.0 : Double(rawValue)*21.1
        return Grain.bitmap(width,height) { i,j in
            let x = (Double(i)+0.5)*2/Double(width)-1
            let y = (Double(j)+0.5)*2/Double(height)-1
            let u = 8*x + seed, v = 5*y + 9
            let tooth = Grain.hash(i,j)
            let pool = Grain.noise(u*0.44,v*0.41)
            let cloud = Grain.noise(u,v)
            let flow = Grain.noise(u*2.2+cloud,v*2.2+pool)
            let flake = Grain.noise(u*5.8+flow,v*5.8+cloud)
            let eddy = 0.48*pool + 0.32*cloud + 0.19*flow + 0.096*flake + 0.043*tooth
            let warp = y + (drop ? 0.044 : 0.12)*pool
            let shape: Double
            if drop {
                let lobe = x + 0.48
                let shoulder = x - 0.51
                let centre = x*x*1.14 + warp*warp
                let left = lobe*lobe*3.3 + (warp+0.10)*(warp+0.10)*1.36
                let right = shoulder*shoulder*3.6 + (warp-0.08)*(warp-0.08)*1.42
                shape = sqrt(min(centre,left,right)) - 0.868 + 0.13*eddy
            } else {
                shape = sqrt(x*x + warp*warp) - 0.738 + 0.29*eddy
            }
            let border = Grain.clamp((1-max(abs(x),abs(y)))*(drop ? 23 : 8))
            let soft = Grain.clamp(0.5-shape/(0.084+0.076*cloud))
            let line = max(0,1-abs(shape+0.017)/(0.051+0.02*flow))
            let backrun = max(0,1-abs(shape+0.155+0.105*cloud)/0.048)
            let stain = 0.54*pool - 0.41*cloud + 0.21*flow + 0.15*flake + 0.094*tooth
            let density: Double
            let dark: Double
            if drop {
                let inner = dry ? 0.32 : 0.49
                density = soft*(inner + 0.085*stain + max(0,shape+0.36)*0.43)
                    + (dry ? 0.50 : 0.32)*line + 0.06*backrun
                dark = (dry ? 0.055 : 0.025)*line
            } else {
                density = soft*(0.43 + stain*0.51 + shape*0.15) + 0.34*line
                    + 0.11*backrun + 0.10*Grain.clamp(0.6-(shape+0.05*flow)*6)
                dark = 0.29*line + 0.13*backrun + 0.06*flow
            }
            let light = 1-dark
            if drop {
                return (0.055, (0.621+0.022*pool)*light, (0.94+0.031*cloud)*light, border*density)
            }
            return (r*light, (g+0.047*pool)*light, (b+0.042*cloud)*light, border*density)
        }
    }
}
