import SwiftUI
import CoreGraphics

// Small reusable swatches. Lay down lengths of round yarn in relief, then
// light the surface once. Height decides which strand passes over the other.
private struct Relief {
    let w: Int
    let h: Int
    var surface: [Float]
    var grain: [Float]

    init(_ width: Int, _ height: Int) {
        w = width
        h = height
        surface = Array(repeating: -32, count: w*h)
        grain = Array(repeating: 0, count: w*h)
    }

    mutating func yarn(_ x: Double, _ y: Double, _ z: Double, _ radius: Double,
                       _ tangent: Double, _ along: Double) {
        let x0 = max(0, Int(x-radius)), x1 = min(w-1, Int(x+radius))
        let y0 = max(0, Int(y-radius)), y1 = min(h-1, Int(y+radius))
        guard x1 >= x0, y1 >= y0 else { return }
        let nx = cos(tangent), ny = -sin(tangent)
        for j in y0...y1 {
            let dy = Double(j)-y
            for i in x0...x1 {
                let dx = Double(i)-x
                let q = radius*radius-dx*dx-dy*dy
                if q < 0 { continue }
                let k = j*w+i
                let height = Float(z+sqrt(q))
                if height <= surface[k] { continue }
                surface[k] = height
                let fiber = nx*dx+ny*dy + 0.23*along
                grain[k] = Float(4.2*sin(fiber*0.96) + 3*sin(fiber*2.46 + sin(along*0.25)))
            }
        }
    }

    func light(_ depth: Float, _ lift: Float = 0) -> CGImage {
        var bytes = [UInt8]()
        bytes.reserveCapacity(w*h*4)
        var seed: UInt32 = 79
        for j in 0..<h {
            for i in 0..<w {
                let k = j*w+i
                let left = surface[j*w+(i+w-1)%w]
                let up = surface[(j+h-1)%h*w+i]
                let dx = surface[j*w+(i+1)%w]-left
                let dy = surface[(j+1)%h*w+i]-up
                let lit = (dx*0.51+dy*0.77+1.55)/sqrt(dx*dx+dy*dy+4)
                seed = seed &* 1664525 &+ 1013904223
                let fuzz = Float(seed >> 24)*0.075-9.5
                let shade = min(1,max(0,(surface[k]+lift)/depth))
                let l = 146 + 77*shade + 38*lit + grain[k] + fuzz
                bytes.append(UInt8(clamping: Int(l+11)))
                bytes.append(UInt8(clamping: Int(l-12+shade*11)))
                bytes.append(UInt8(clamping: Int(l-42+shade*27)))
                bytes.append(255)
            }
        }
        let provider = CGDataProvider(data: Data(bytes) as CFData)!
        return CGImage(width:w, height:h, bitsPerComponent:8, bitsPerPixel:32,
                       bytesPerRow:w*4, space:CGColorSpaceCreateDeviceRGB(),
                       bitmapInfo:CGBitmapInfo(rawValue:CGImageAlphaInfo.noneSkipLast.rawValue),
                       provider:provider, decode:nil, shouldInterpolate:true, intent:.defaultIntent)!
    }

    static func stockinette() -> CGImage {
        var map = Relief(192, 144)
        for j in -1...4 {
            for i in 0..<4 {
                let phase = Double(i*13+j%4*7)
                for sign in [-1.0, 1.0] {
                    for m in 0...64 {
                        let t = Double(m)/64
                        let b = sin(t * .pi)
                        let x = Double(i*48+24) + sign*(19-16*t + 0.9*b)
                        let y = Double(j*36-4)+46*t+sin(phase)*0.7*b
                        let z = 9*b+1.2*cos(phase+sign)
                        map.yarn(x,y,z,9.4+1.8*b, -sign*0.35, t*49+phase)
                    }
                }
            }
        }
        return map.light(19)
    }

    static func plait(turns: Int) -> CGImage {
        let length = turns*136
        var map = Relief(52,length)
        for s in 0...2 {
            for m in -28...(length*2+28) {
                let y = Double(m)*0.5
                let a = .pi*2*(y/136.0+Double(s)/3)
                let x = 25.5+15.5*sin(a)
                let z = 7.7*sin(2*a)+3
                map.yarn(x,y,z,9.3,atan(0.716*cos(a)),y+Double(s)*5)
            }
        }
        return map.light(19,1)
    }

    static func cuff() -> CGImage {
        var map = Relief(320,44)
        for i in 0..<8 {
            for j in 0...48 {
                let t = Double(j)/48
                let b = sin(t * .pi)
                for side in [-1.0,1.0] {
                    let x = Double(i*40+20) + side*(10-4*t)
                    map.yarn(x,t*33+4,6*b,6.5+3.8*b,-side*0.13,t*34+Double(i))
                }
            }
        }
        return map.light(16)
    }
}

enum Wool {
    static let knit = Relief.stockinette()
    static let rib = Relief.cuff()
    static let cables = (1...4).map { Relief.plait(turns:$0) }
}
