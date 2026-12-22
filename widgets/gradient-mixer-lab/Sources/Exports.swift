import Foundation

private func decimal(_ value: Double) -> String {
    String(Double((value * 1_000_000).rounded()) / 1_000_000)
}

extension Mix {
    var css: String {
        func percent(_ n: Double) -> String { decimal(n * 100) + "%" }
        let backgrounds = layers.reversed().map { layer in
            let colors = layer.stops.map { stop in
                let a = stop.alpha == 1 ? "" : String(format: "%02X", Int((stop.alpha * 255).rounded()))
                return stop.rgb.hex + a + " " + percent(stop.position)
            }.joined(separator: ", ")
            if let p = layer.centre {
                return "radial-gradient(ellipse \(percent(layer.rx)) \(percent(layer.ry)) at \(percent(p.x)) \(percent(p.y)), \(colors))"
            }
            return "linear-gradient(90deg, \(colors))"
        }
        return "background: " + backgrounds.joined(separator: ",\n  ") + ";"
    }

    var swift: String {
        let rows = layers.map { layer in
            let data = layer.stops.flatMap { $0.rgb.components + [CGFloat($0.alpha)] }.map { decimal(Double($0)) }.joined(separator: ", ")
            let positions = layer.stops.map { decimal($0.position) }.joined(separator: ", ")
            let centre = layer.centre.map { "CGPoint(x: \(decimal($0.x)), y: \(decimal($0.y)))" } ?? "nil"
            return "(\(centre), \(decimal(layer.rx)), \(decimal(layer.ry)),\n         [\(data)], [\(positions)])"
        }.joined(separator: ",\n        ")
        return """
        import SwiftUI

        struct PouredGradient: View {
            private let layers: [(CGPoint?, CGFloat, CGFloat, [CGFloat], [CGFloat])] = [
                \(rows)
            ]

            var body: some View {
                Canvas { context, size in
                    context.withCGContext { cg in
                        cg.scaleBy(x: size.width, y: size.height)
                        let space = CGColorSpace(name: CGColorSpace.sRGB)!
                        let extend: CGGradientDrawingOptions = [.drawsBeforeStartLocation, .drawsAfterEndLocation]
                        for (centre, rx, ry, rgba, positions) in layers {
                            guard let g = CGGradient(colorSpace: space, colorComponents: rgba,
                                                     locations: positions, count: positions.count) else { continue }
                            if let p = centre {
                                cg.saveGState()
                                cg.translateBy(x: p.x, y: p.y)
                                cg.scaleBy(x: rx, y: ry)
                                cg.drawRadialGradient(g, startCenter: .zero, startRadius: 0,
                                                      endCenter: .zero, endRadius: 1, options: extend)
                                cg.restoreGState()
                            } else {
                                cg.drawLinearGradient(g, start: .zero, end: CGPoint(x: 1, y: 0), options: extend)
                            }
                        }
                    }
                }
            }
        }
        """
    }
}
