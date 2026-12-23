import Foundation
import CoreGraphics

enum Optics {
    // Normal incidence, two reflected beams, one phase reversal.
    static func intensity(_ thickness: Double, _ wavelength: Double) -> Double {
        guard thickness >= 0, wavelength > 0 else { return 0 }
        let phase = 2 * Double.pi * 1.333 * thickness / wavelength
        guard phase.isFinite else { return 0 }
        let wave = sin(phase)
        return wave * wave
    }

    // Narrow spectral samples, then display contrast and a cool white balance.
    static let spectrum: [UInt32] = (0...6000).map { index in
        let nm = Double(index) * 0.25
        func channel(_ center: Double) -> Double {
            0.2 * intensity(nm, center - 23) + 0.6 * intensity(nm, center) + 0.2 * intensity(nm, center + 23)
        }
        let r = channel(625), g = channel(542), b = channel(462)
        let neutral = (r + g + b) / 3
        func byte(_ x: Double, _ gain: Double) -> UInt32 {
            UInt32(255 * pow(unit((x * 1.04 - neutral * 0.04) * gain), 0.69))
        }
        return byte(r, 1.02) | (byte(0.88*g + 0.12*b, 1.04) << 8) | (byte(b*0.85 + 0.10*g + 0.05*r, 1.19) << 16) | 0xff000000
    }
}

struct Vortex {
    var x, y, radius, angle: Double
    func pull(_ u: inout Double, _ v: inout Double) {
        let a = u - x, b = v - y
        let d = (a*a + b*b) / (radius * radius)
        if d >= 1 { return }
        let theta = angle * (1 - d) * (1 - d)
        let s = sin(theta), c = cos(theta)
        u = x + a*c - b*s
        v = y + a*s + b*c
    }
}

struct Flow {
    let vortices: [Vortex]
    let loss, clock, patch, puff, front: Double

    init(_ film: FilmRun, _ scene: Surface, reduced: Bool = false) {
        let t = (reduced ? 0 : film.age) + film.seed * 47
        clock = t
        loss = film.progress
        patch = ease((film.wear - film.duration + 30) / 30)
        let blowing = film.age - (scene.windStart ?? film.age)
        front = (blowing.truncatingRemainder(dividingBy: 1.4) / 1.4) * 1.5 - 0.25
        puff = ease(blowing / 0.32) * (1 - ease((film.age - (scene.windStop ?? film.age)) / 0.65))
        var list = scene.eddies.map { Vortex(x: $0.x, y: $0.y, radius: 0.53, angle: $0.angle(film.age)) }
        list += [
            Vortex(x: 0.7, y: 0.36 + 0.16*cos(t*0.19), radius: 0.21, angle: 4.1 + 2.8*sin(t*0.27)),
            Vortex(x: -0.63, y: -0.36 + 0.15*sin(t*0.1), radius: 0.26, angle: -4.8 + 2*sin(t*0.234)),
            Vortex(x: 0.06 + 0.23*sin(t*0.157), y: 0.63, radius: 0.31, angle: 4.1 + 2.8*sin(t*0.27)),
            Vortex(x: -0.55, y: 0.32 + 0.13*sin(t*0.146), radius: 0.31, angle: -3.9 + 2*sin(t*0.234)),
            Vortex(x: 0.51, y: -0.52 + 0.12*cos(t*0.21), radius: 0.4, angle: -3.8 + 2.7*cos(t*0.19)),
            Vortex(x: -0.29 + 0.16*cos(t*0.118), y: -0.21 + 0.13*sin(t*0.124), radius: 0.71, angle: 4.0 + 2.6*sin(t*0.164)),
            Vortex(x: 0.39 + 0.09*sin(t*0.173), y: 0.21 + 0.16*cos(t*0.103), radius: 0.63, angle: -4.1 + 2.7*cos(t*0.15))
        ]
        vortices = list
    }

    func thickness(x: Double, y: Double) -> Double {
        let r2 = x*x + y*y
        var u = x, v = y
        if puff > 0 {
            let d = (sqrt(r2) - front) / 0.23
            let scale = 1 - puff * (0.32 + 0.56 * exp(-d*d)) * ease((1-r2)*2)
            u *= scale
            v *= scale
        }
        for vortex in vortices { vortex.pull(&u, &v) }
        let wave = sin(3.3*u + 2.3*v + 0.21*clock)
        let fold = sin(9*u - 4*v + wave*2 - clock*0.31)
        let ripple = sin(23*u + 13*v + 2*fold + clock*0.35)
        let stria = sin(73*v + 10*u + 8*wave + 3*fold + ripple*2)
        let depth = (y + 1) / 2
        let bulk = 325 + 880*depth - loss * (314 + 95*depth)
        let curl = (v-y) * 350 + 72*wave + 18*fold + 6*ripple + 5*stria
        let meniscus = 145 * pow(unit((r2 - 0.82) / 0.18), 3)
        let thickness = bulk + curl * ease(depth*6) * ease((1-r2)*4) + meniscus
        let boundary = depth - 0.32*patch + patch * (0.013*sin(15*x+clock*0.47) + 0.035*sin(6*x-clock*0.28))
        return max(3, thickness * (1 - ease(patch*10) * (1 - ease(boundary / 0.055))))
    }

    // Interpolate thickness before looking up reflectance. This keeps narrow
    // fringes sharp without evaluating the full flow at every display pixel.
    func image(size: Int) -> CGImage? {
        guard (8...800).contains(size) else { return nil }
        let step = size > 220 ? 3 : 2
        let n = (size + step - 1) / step + 1
        var grid = [Double](repeating: 0, count: n*n)
        let scale = 2.0 / Double(size)
        for j in 0..<n {
            let y = (Double(j*step) + 0.5)*scale - 1
            for i in 0..<n {
                let x = (Double(i*step) + 0.5)*scale - 1
                if x*x+y*y < 1 + 8*Double(step)*scale {
                    grid[j*n+i] = thickness(x: x, y: y)*4
                }
            }
        }
        var pixels = [UInt32](repeating: 0, count: size*size)
        let palette = Optics.spectrum
        for y in 0..<size {
            let f = Double(y % step)/Double(step)
            let row = y/step*n
            var a = grid[row]*(1-f) + grid[row+n]*f
            for i in 1..<n {
                let b = grid[row+i]*(1-f) + grid[row+i+n]*f
                let x = (i-1)*step
                let delta = (b-a)/Double(step)
                for k in 0..<min(step,size-x) {
                    let sample = min(6000,max(0,a + Double(k)*delta))
                    pixels[y*size+x+k] = palette[Int(sample)]
                }
                a = b
            }
        }
        let data = Data(bytes: pixels, count: pixels.count * 4)
        guard let provider = CGDataProvider(data: data as CFData) else { return nil }
        return CGImage(width: size, height: size, bitsPerComponent: 8, bitsPerPixel: 32,
                       bytesPerRow: size * 4, space: CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB(),
                       bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
                       provider: provider, decode: nil, shouldInterpolate: true, intent: .defaultIntent)
    }
}
