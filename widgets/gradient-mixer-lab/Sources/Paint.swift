import SwiftUI
import AppKit

enum Style: String, Codable, CaseIterable {
    case linear = "Linear", radial = "Radial", mesh = "Mesh"
    var symbol: String {
        switch self {
        case .linear: "circle.lefthalf.filled"
        case .radial: "circle.circle"
        case .mesh: "circle.grid.2x2.fill"
        }
    }
    var help: String {
        switch self {
        case .linear: "Move drops sideways to space the colours"
        case .radial: "Move the centre or drag drops outwards"
        case .mesh: "Move drops to blend the colours"
        }
    }
}

extension Int {
    var hex: String { String(format: "#%06X", self) }
    var components: [CGFloat] { [16,8,0].map { CGFloat((self >> $0) & 255) / 255 } }
    var ink: Color {
        let rgb = components
        return Color(.sRGB, red: rgb[0], green: rgb[1], blue: rgb[2])
    }
    static func pigment(_ value: String) -> Int? {
        var s = value.trimmingCharacters(in: .whitespacesAndNewlines)
        if s.first == "#" { s.removeFirst() }
        guard s.count == 6, s.allSatisfy({ $0.isHexDigit }) else { return nil }
        return Int(s, radix: 16)
    }
}

struct Drop: Codable, Equatable {
    var rgb: Int
    var x, y: Double
    init(_ rgb: Int, _ x: Double, _ y: Double) {
        self.rgb = rgb
        self.x = x
        self.y = y
    }
    var valid: Bool {
        (0...0xffffff).contains(rgb) && (0...1).contains(x) && (0...1).contains(y)
    }
}

struct Mix: Codable, Equatable {
    static let limit = 12
    static let pigments = [0xff384f,0xff8830,0xffd53b,0x83db54,0x00c8af,0x29cfff,0x375bff,0x823bff,0xff45b4,0xffffff,0x242034]
    var style = Style.mesh
    var drops: [Drop]
    static let start = Mix(drops: [
        Drop(0x6335fa, 0.26, 0.28), Drop(0x1ce2ee, 0.09, 0.80),
        Drop(0xff409c, 0.62, 0.61), Drop(0xff753f, 0.86, 0.24),
        Drop(0xffdc68, 0.91, 0.82)
    ])
    var valid: Bool { (2...Self.limit).contains(drops.count) && drops.allSatisfy(\.valid) }
    static func shuffled(style: Style) -> Mix {
        let hue = Double.random(in: 0..<1)
        let direction = Bool.random() ? 1.0 : -1.0
        let palette = [0, 0.14, -0.13, -0.22, -0.32]
        var result = start
        result.style = style
        for i in result.drops.indices {
            let h = (hue + palette[i] * direction + 1).truncatingRemainder(dividingBy: 1)
            let tint = NSColor(hue: h, saturation: .random(in: 0.57...0.95), brightness: .random(in: 0.85...1), alpha: 1).usingColorSpace(.sRGB) ?? .white
            let rgb = [tint.redComponent,tint.greenComponent,tint.blueComponent].reduce(0) { $0 * 256 + Int(($1 * 255).rounded()) }
            result.drops[i].rgb = rgb
            result.drops[i].x += .random(in: -0.03...0.03)
            result.drops[i].y += .random(in: -0.12...0.12)
        }
        return result
    }

    func drifting(_ seconds: Double) -> Mix {
        var result = self
        for i in drops.indices {
            let phase = seconds * 2 * .pi / 44 + (style == .mesh ? Double(i) * 2.4 : 0)
            result.drops[i].x += 0.055 * sin(phase)
            result.drops[i].y += 0.075 * cos(phase)
        }
        return result
    }

    // Work in unit coordinates so a pour keeps its composition at any output size.
    struct Stop {
        let rgb: Int
        let position: Double
        var alpha = 1.0
    }
    struct Layer {
        var centre: CGPoint?
        var rx = 1.0
        var ry = 1.0
        var stops: [Stop]
    }
    var layers: [Layer] {
        let first = drops[0]
        if style == .mesh {
            // Start with the average pigment, then lay down pools in pour order.
            var ground = 0
            for shift in [16, 8, 0] {
                let total = drops.reduce(0) { $0 + (($1.rgb >> shift) & 255) }
                ground |= (total / drops.count) << shift
            }
            let base = Layer(stops: [Stop(rgb: ground, position: 0), Stop(rgb: ground, position: 1)])
            return [base] + drops.map { d in
                let spread = max(0.64, min(1.15, sqrt(5 / Double(drops.count))))
                return Layer(centre: CGPoint(x: d.x, y: d.y), rx: 0.54 * spread, ry: 0.94 * spread,
                    stops: [Stop(rgb: d.rgb, position: 0), Stop(rgb: d.rgb, position: 0.12, alpha: 0.98),
                            Stop(rgb: d.rgb, position: 0.44, alpha: 0.57), Stop(rgb: d.rgb, position: 0.78, alpha: 0.095),
                            Stop(rgb: d.rgb, position: 1, alpha: 0)])
            }
        }
        let centre = style == .radial ? CGPoint(x: first.x, y: first.y) : nil
        let stops = drops.map { d in
            Stop(rgb: d.rgb, position: style == .radial ? hypot(d.x - first.x, d.y - first.y) : min(1,max(0,d.x)))
        }.sorted { $0.position < $1.position }
        let radius = max(1, stops.last?.position ?? 1)
        return [Layer(centre: centre, rx: radius, ry: radius, stops: stops.map {
            Stop(rgb: $0.rgb, position: $0.position / radius)
        })]
    }

    func draw(_ cg: CGContext, size: CGSize, progress: Double = 1) {
        cg.saveGState()
        cg.scaleBy(x: size.width, y: size.height)
        let space = CGColorSpace(name: CGColorSpace.sRGB)!
        if progress < 1 && style != .mesh {
            var before = self
            before.drops.removeLast()
            before.draw(cg, size: CGSize(width: 1,height: 1))
            cg.setAlpha(progress)
        }
        for (i,l) in layers.enumerated() {
            if style == .mesh && i == 0 {
                let rgb = l.stops[0].rgb.components
                cg.setFillColor(red: rgb[0], green: rgb[1], blue: rgb[2], alpha: 1)
                cg.fill(CGRect(x: 0,y: 0,width: 1,height: 1))
                continue
            }
            let colors = l.stops.flatMap { $0.rgb.components + [CGFloat($0.alpha)] }
            guard let g = CGGradient(colorSpace: space, colorComponents: colors, locations: l.stops.map { CGFloat($0.position) }, count: l.stops.count) else { continue }
            if let p = l.centre {
                cg.saveGState()
                cg.translateBy(x: p.x, y: p.y)
                let scale = style == .mesh && i == drops.count ? max(0.001, progress) : 1
                cg.scaleBy(x: l.rx * scale, y: l.ry * scale)
                cg.drawRadialGradient(g, startCenter: .zero, startRadius: 0, endCenter: .zero, endRadius: 1, options: style == .mesh ? [] : [.drawsBeforeStartLocation,.drawsAfterEndLocation])
                cg.restoreGState()
            } else {
                cg.drawLinearGradient(g, start: .zero, end: CGPoint(x: 1, y: 0), options: [.drawsBeforeStartLocation,.drawsAfterEndLocation])
            }
        }
        cg.restoreGState()
    }
    func bitmap(_ width: Int, _ height: Int) -> CGImage? {
        guard Self.dimension.contains(width), Self.dimension.contains(height),
              let cg = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                                 space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)
        else { return nil }
        cg.translateBy(x: 0, y: CGFloat(height))
        cg.scaleBy(x: 1, y: -1)
        draw(cg, size: CGSize(width: width, height: height))
        return cg.makeImage()
    }
    func png(_ width: Int, _ height: Int) -> Data? {
        guard let image = bitmap(width, height) else { return nil }
        return NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])
    }
    static let dimension = 1...4096
    static func pixels(_ input: String) -> Int? {
        guard input.allSatisfy({ $0.isASCII && $0.isNumber }), let n = Int(input), dimension.contains(n) else { return nil }
        return n
    }
}

struct Wash: View, Animatable {
    var mix: Mix
    private var progress = 1.0
    init(mix: Mix) { self.mix = mix }

    // Only additions are animated. Dragging must track the pointer exactly.
    var animatableData: Double {
        get { Double(mix.drops.count - 1) + progress }
        set { progress = mix.drops.count > 2 ? min(1, max(0,newValue - Double(mix.drops.count - 1))) : 1 }
    }
    var body: some View {
        Canvas { context, size in context.withCGContext { mix.draw($0, size: size, progress: progress) } }
    }
}
