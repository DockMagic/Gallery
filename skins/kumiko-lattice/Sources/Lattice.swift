import SwiftUI

extension Path {
    mutating func strip(_ a: CGPoint, _ b: CGPoint) {
        move(to: a)
        addLine(to: b)
    }
}

extension GraphicsContext {
    mutating func wash(_ path: Path, _ colors: [Int], _ a: CGPoint, _ b: CGPoint) {
        fill(path, with: .linearGradient(Gradient(colors: colors.map { woodColor($0) }), startPoint: a, endPoint: b))
    }

    // Cut edge, shaded side, planed face and the catch of light on its upper edge.
    func slats(_ path: Path, _ width: CGFloat, _ color: Int) {
        var g = self
        g.translateBy(x: width * 0.22, y: width * 0.52)
        g.stroke(path, with: .color(woodColor(0x421706, 0.86)), lineWidth: width * 1.43)
        g.translateBy(x: -width * 0.11, y: -width * 0.2)
        g.stroke(path, with: .color(woodColor(0xA95E2D)), lineWidth: width * 1.1)
        g.translateBy(x: -width * 0.11, y: -width * 0.32)
        g.stroke(path, with: .color(woodColor(color)), lineWidth: width)
        g.translateBy(x: -width * 0.15, y: -width * 0.25)
        g.stroke(path, with: .color(woodColor(0xFFF2C6, 0.76)), lineWidth: width * 0.38)
    }
}

// Each triangle has a three-piece infill. Adjacent triangles share their main rails.
struct AsaGrid {
    var rails = Path()
    var leaves = Path()

    static func triangle(_ a: CGPoint, _ pitch: CGFloat, _ direction: CGFloat) -> (CGPoint, CGPoint, CGPoint) {
        let b = CGPoint(x: a.x + pitch, y: a.y)
        let tip = CGPoint(x: a.x + pitch/2, y: a.y + direction * pitch * sqrt(0.75))
        let hub = CGPoint(x: tip.x, y: a.y + (tip.y - a.y)/3)
        return (b, tip, hub)
    }

    init(width: CGFloat, height: CGFloat, pitch: CGFloat, phase: CGFloat) {
        let step = pitch * sqrt(0.75)
        for j in -1...Int(ceil(height/step)) {
            let y = CGFloat(j) * step + phase
            let start = j.isMultiple(of: 2) ? -pitch : -pitch * 1.5
            for x in stride(from: start, through: width, by: pitch) {
                let a = CGPoint(x: x, y: y)
                for d: CGFloat in [-1, 1] {
                    let (b, tip, hub) = Self.triangle(a, pitch, d)
                    leaves.strip(a, hub)
                    leaves.strip(b, hub)
                    leaves.strip(tip, hub)
                    if d > 0 {
                        rails.strip(a, b)
                        rails.strip(a, tip)
                        rails.strip(tip, b)
                    }
                }
            }
        }
    }
}

struct Lattice: View, Equatable {
    let size: CGSize
    let side: Bool
    let unit: CGFloat
    let divider: CGRect?
    let buttons: [CGRect]

    var body: some View {
        Canvas { g, _ in
            let length = side ? size.height : size.width
            let depth = side ? size.width : size.height
            let u = unit
            var wood = g
            if side {
                wood.translateBy(x: size.width, y: 0)
                wood.rotate(by: .degrees(90))
            }
            let end = 2.7 * u
            let board = CGRect(x: end, y: 0, width: length - 2*end, height: depth)
            wood.wash(Path(board), [0x552412, 0x9A5022, 0x713418, 0xA1582C, 0x512111],
                      .zero, CGPoint(x: 0, y: depth))

            // Separate bays let the pitch and orientation change at a stile, never mid-joint.
            let count = max(1, Int((length / (210*u)).rounded()))
            let bay = length / CGFloat(count)
            var start = end
            for i in 0..<count {
                let next = i == count-1 ? length-end : bay * (CGFloat(i+1) + 0.115 * sin(CGFloat(i)*4.3))
                let span = next - start
                var panel = wood
                panel.translateBy(x: start, y: 0)
                panel.clip(to: Path(CGRect(x: 0, y: 0, width: span, height: depth)))
                let turned = i % 3 == (side ? 1 : 2) && i < count-1
                let pitch = (side ? 24 : 21) * u * (1 + 0.12 * sin(2.34 * CGFloat(i)))
                if turned {
                    panel.translateBy(x: span, y: 4*u)
                    panel.rotate(by: .degrees(90))
                }
                let grid = AsaGrid(width: turned ? depth + pitch : span, height: turned ? span : depth,
                                   pitch: pitch, phase: turned ? pitch/2 : 2.25*u)
                let w = (side ? 2.65 : 2.2) * u
                panel.slats(grid.leaves, w * 0.81, 0xEDB577)
                panel.slats(grid.rails, w, 0xFFDBA5)
                if i > 0 {
                    let stile = CGRect(x: start-1.45*u, y: 0, width: 2.9*u, height: depth)
                    wood.wash(Path(stile), [0x662910, 0xFFDEA7, 0xCB844D, 0x733513],
                              stile.origin, CGPoint(x: stile.maxX, y: 0))
                }
                start = next
            }

            // Through-tenons stand proud of the square end stiles.
            for x in [end, length-end-4*u] {
                let stile = CGRect(x: x, y: 0, width: 4*u, height: depth)
                wood.wash(Path(stile), [0x733919, 0xFFE4AB, 0xECAE69, 0x773511],
                          stile.origin, CGPoint(x: stile.maxX, y: 0))
            }
            for y in [0, depth-2.1*u] {
                wood.wash(Path(CGRect(x: end, y: y, width: board.width, height: 2.1*u)),
                          [0xFFF0C7, 0xE8A45B, 0x743414], CGPoint(x: 0, y: y), CGPoint(x: 0, y: y+2.1*u))
            }
            for y in [depth*0.16, depth*0.84] {
                for x in [CGFloat.zero, length-7.4*u] {
                    let tenon = CGRect(x: x, y: y-2.6*u, width: 7.4*u, height: 5.2*u)
                    wood.wash(Path(tenon), [0xFFF4CB, 0xF6CC92, 0xD38B4D, 0x612B10],
                              tenon.origin, CGPoint(x: x, y: tenon.maxY))
                    wood.stroke(Path(tenon), with: .color(woodColor(0x5D2A10)), lineWidth: 0.65*u)
                }
            }
            if let r = divider {
                let area = r.insetBy(dx: side ? -2*u : -4*u, dy: side ? -4*u : -2*u)
                g.fill(Path(area), with: .color(woodColor(0xFFDB9F, 0.88)))
            }
            for r in buttons {
                let radius = min(r.width, r.height)
                g.fill(Path(r.insetBy(dx: -2, dy: -2)), with: .radialGradient(
                    Gradient(colors: [woodColor(0xFFF1CD, 0.99), woodColor(0xFFE1AE, 0.97), woodColor(0xFFD793, 0)]),
                    center: CGPoint(x: r.midX, y: r.midY), startRadius: radius * 0.28, endRadius: radius * 0.67))
            }
        }
        .frame(width: size.width, height: size.height)
    }
}
