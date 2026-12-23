import Foundation
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers

struct Settings: Codable, Equatable, Sendable {
    var count = 3
    var splits = [33, 67]
    var blur = 0
    var flipped = false
    var photoID = ""
    
    mutating func select(_ number: Int) {
        count = min(5, max(2, number))
        splits = (1..<count).map { ($0 * 100 + count/2) / count }
    }
    mutating func move(_ index: Int, to percent: Int) {
        guard splits.indices.contains(index) else { return }
        let low = index == 0 ? 1 : splits[index-1] + 1
        let high = index+1 == splits.count ? 99 : splits[index+1] - 1
        splits[index] = min(high, max(low, percent))
    }
    mutating func squint(_ percent: Int) {
        blur = min(100, max(0, percent))
    }
    private struct Stored: Decodable {
        var count: Int?
        var splits: [Int]?
        var blur: Int?
        var flipped: Bool?
        var photoID: String?
    }
    static func read(_ string: String?, id: String) -> Self {
        guard let string, let saved = try? JSONDecoder().decode(Stored.self, from: Data(string.utf8)),
              (saved.photoID ?? "legacy") == id else { return Settings(photoID:id) }
        return Settings(count:saved.count ?? 3, splits:saved.splits ?? [], blur:saved.blur ?? 0,
                        flipped:saved.flipped ?? false, photoID:id).validated()
    }
    func validated() -> Self {
        var prefs = Settings(photoID:photoID)
        prefs.select(count)
        let cuts = splits
        if cuts.count == prefs.count - 1, cuts.allSatisfy({ (1...99).contains($0) }),
           zip(cuts, cuts.dropFirst()).allSatisfy({ $0 < $1 }) { prefs.splits = cuts }
        prefs.squint(blur)
        prefs.flipped = flipped
        return prefs
    }
    func encode() throws -> String {
        String(decoding: try JSONEncoder().encode(self), as: UTF8.self)
    }
}

enum StudyError: Error { case unreadable, missing, encode }

struct Photo: Sendable {
    let id: String
    let image: CGImage
    let light: [UInt8] // CIE L* in 256 steps
    var width: Int { image.width }
    var height: Int { image.height }
    static let limit = 1280

    static let linear = (0...255).map { i -> Double in
        let s = Double(i)/255
        return s <= 0.04045 ? s/12.92 : pow((s+0.055)/1.055, 2.4)
    }
    static let perceptual = (0...65535).map { i -> UInt8 in
        let y = Double(i)/65535
        let star = y > 216/24389.0 ? 116*cbrt(y)-16 : (24389/27.0)*y
        return UInt8(clamping: Int((star*2.55).rounded()))
    }
    static func luminance(_ r: UInt8, _ g: UInt8, _ b: UInt8) -> UInt8 {
        let y = linear[Int(r)]*0.2126 + linear[Int(g)]*0.7152 + linear[Int(b)]*0.0722
        return perceptual[Int((y*65535).rounded())]
    }
    static func grey(_ fraction: Double) -> UInt8 {
        let l = max(0, min(1, fraction))*100
        let y = l > 8 ? pow((l+16)/116, 3) : l*27/24389
        let s = y <= 0.0031308 ? 12.92*y : 1.055*pow(y, 1/2.4)-0.055
        return UInt8(clamping: Int((s*255).rounded()))
    }
    static func decode(_ data: Data, id: String = UUID().uuidString) throws -> Photo {
        guard !data.isEmpty, data.count <= 64*1024*1024,
              let source = CGImageSourceCreateWithData(data as CFData, nil),
              CGImageSourceGetCount(source) > 0,
              let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString:Any],
              let w = properties[kCGImagePropertyPixelWidth] as? Int,
              let h = properties[kCGImagePropertyPixelHeight] as? Int,
              (1...100000).contains(w), (1...100000).contains(h), w*h <= 120_000_000 else { throw StudyError.unreadable }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: min(limit, max(w,h)),
            kCGImageSourceShouldCacheImmediately: true
        ]
        guard let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
        else { throw StudyError.unreadable }
        return try normalized(image, id: id)
    }
    static func normalized(_ input: CGImage, id: String) throws -> Photo {
        let w = input.width, h = input.height
        let format = CGBitmapInfo.byteOrder32Big.rawValue | CGImageAlphaInfo.noneSkipLast.rawValue
        guard (1...limit).contains(w), (1...limit).contains(h), let space = CGColorSpace(name: CGColorSpace.sRGB),
              let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w*4, space: space, bitmapInfo: format)
        else { throw StudyError.unreadable }
        let rect = CGRect(x: 0, y: 0, width: w, height: h)
        ctx.setFillColor(gray: 1, alpha: 1)
        ctx.fill(rect)
        ctx.draw(input, in: rect)
        guard let image = ctx.makeImage(), let bytes = image.dataProvider?.data as Data?,
              bytes.count >= w*h*4 else { throw StudyError.unreadable }
        let pixels = [UInt8](bytes)
        var light = [UInt8](repeating: 0, count: w*h)
        for i in light.indices {
            let j = i*4
            light[i] = luminance(pixels[j], pixels[j+1], pixels[j+2])
        }
        return Photo(id: id, image: image, light: light)
    }

    static func png(_ image: CGImage) throws -> Data {
        let buffer = NSMutableData()
        guard let target = CGImageDestinationCreateWithData(buffer, UTType.png.identifier as CFString, 1, nil)
        else { throw StudyError.encode }
        CGImageDestinationAddImage(target, image, nil)
        guard CGImageDestinationFinalize(target) else { throw StudyError.encode }
        return buffer as Data
    }
    func archive() throws -> Data {
        let result = try PropertyListEncoder().encode(Archive(id: id, png: Self.png(image)))
        guard result.count <= 5_000_000 else { throw StudyError.encode }
        return result
    }
    struct Archive: Codable {
        let id: String
        let png: Data
        func restore() throws -> Photo { try Photo.decode(png, id: id) }
    }
    static func restore(_ data: Data) throws -> Photo {
        if let saved = try? PropertyListDecoder().decode(Archive.self, from: data) { return try saved.restore() }
        return try decode(data, id: "legacy")
    }
    
    // Three running box filters approximate a Gaussian. Transpose to reuse the row pass.
    static func pass(_ src: [UInt8], _ w: Int, _ h: Int, _ radius: Int) throws -> [UInt8] {
        var out = src
        let n = radius*2+1
        for y in 0..<h {
            if y%32 == 0 { try Task.checkCancellation() }
            let base = y*w
            var total = 0
            for x in -radius...radius { total += Int(src[base+min(w-1,max(0,x))]) }
            for x in 0..<w {
                out[x*h+y] = UInt8((total+radius)/n)
                total += Int(src[base+min(w-1,x+radius+1)]) - Int(src[base+max(0,x-radius)])
            }
        }
        return out
    }
    func squinted(_ amount: Int) throws -> [UInt8] {
        guard amount > 0 else { return light }
        let radius = max(1, (min(100,amount)*max(width,height)+1600)/3200)
        var pixels = light
        for _ in 0..<3 {
            pixels = try Self.pass(pixels,width,height,radius)
            pixels = try Self.pass(pixels,height,width,radius)
        }
        return pixels
    }
}

struct Study: Sendable {
    let photo: Photo
    let settings: Settings
    let light: [UInt8]
    let image: CGImage
    let areas: [Int]

    static func scale(_ light: UInt8) -> Int { 1 + (Int(light)*8+127)/255 }
    func sample(x: Double, y: Double, original: Bool) -> Int? {
        guard x.isFinite, y.isFinite, (0...1).contains(x), (0...1).contains(y) else { return nil }
        let col = min(photo.width-1, Int(x*Double(photo.width)))
        let row = min(photo.height-1, Int(y*Double(photo.height)))
        let i = row*photo.width + (settings.flipped ? photo.width-1-col : col)
        return Self.scale(original ? photo.light[i] : light[i])
    }
    init(_ photo: Photo, _ input: Settings, previous: Study? = nil) throws {
        let s = input.validated()
        self.photo = photo
        settings = s
        if let previous, previous.photo.id == photo.id, previous.settings.blur == s.blur,
           previous.light.count == photo.light.count { light = previous.light }
        else { light = try photo.squinted(s.blur) }
        let palette = (0..<s.count).map { Photo.grey(Double($0)/Double(s.count-1)) }
        let bins = (0...255).map { v in s.splits.filter { v*100 >= $0*255 }.count }
        var counts = [Int](repeating: 0, count: s.count)
        var output = [UInt8](repeating: 0, count: light.count)
        let w = photo.width
        for i in light.indices {
            if i%65536 == 0 { try Task.checkCancellation() }
            let bin = bins[Int(light[i])]
            counts[bin] += 1
            output[s.flipped ? i + w-1-2*(i%w) : i] = palette[bin]
        }
        areas = counts
        guard let provider = CGDataProvider(data: Data(output) as CFData),
              let space = CGColorSpace(name: CGColorSpace.genericGrayGamma2_2),
              let result = CGImage(width: w, height: photo.height, bitsPerComponent: 8, bitsPerPixel: 8,
                   bytesPerRow: w, space: space, bitmapInfo: CGBitmapInfo(rawValue: 0),
                   provider: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent)
        else { throw StudyError.encode }
        image = result
    }
    var shares: [Int] {
        let total = max(1, areas.reduce(0,+))
        var values = areas.map { $0*100/total }
        let order = areas.indices.sorted { areas[$0]*100%total > areas[$1]*100%total }
        for i in order.prefix(100-values.reduce(0,+)) { values[i] += 1 }
        return values
    }
}
