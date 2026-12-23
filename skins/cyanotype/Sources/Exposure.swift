import SwiftUI
import DockMagicKit

struct Exposure: View {
    let c: SkinContext
    let plate: Plate
    let pressed: Bool
    let reduced: Bool
    @State private var began = Date()
    @State private var complete = false

    var body: some View {
        if c.isPreview || reduced || !c.dockVisible || complete {
            exposure(at: c.isPreview ? 1.74 : 4)
        } else {
            DMAnimation(c, fps: 12) { _ in
                exposure(at: Date().timeIntervalSince(began))
            }
            .task {
                do {
                    try await Task.sleep(for: .seconds(3.8))
                    complete = true
                } catch { }
            }
        }
    }

    private func exposure(at time: CGFloat) -> some View {
        Canvas { g, _ in plate.draw(in: g, time: time, pressed: pressed) }
    }
}

extension Plate {
    // Space beyond each end lets the water and its slower blue wake clear the print.
    func front(_ time: CGFloat) -> CGFloat {
        -0.17 + 1.69 * unit((time - 0.36) / 3.28)
    }

    func rinse(_ g: inout GraphicsContext, frame: Path, frond: FernPrint, time: CGFloat) {
        let wash = unit(time / 0.38)
        let position = front(time)
        let developed = Color(red: 0.008, green: 0.33, blue: 0.67)
        g.fill(frame, with: .color(developed.opacity(0.65 * wash)))
        frond.draw(in: g)

        let tide = Gradient(stops: [
            .init(color: .bath.opacity(0), location: 0),
            .init(color: .bath.opacity(0.68), location: 0.45),
            .init(color: .bath.opacity(0.42), location: 0.52),
            .init(color: .bath, location: 0.68),
            .init(color: .white, location: 0.73),
            .init(color: Color(red: 0.59, green: 0.87, blue: 0.71), location: 0.80),
            .init(color: .emulsion, location: 0.95)
        ])
        var water = g
        water.opacity = wash
        let slope = 0.087 + 0.045 * sin(3.8 * time)
        water.concatenate(CGAffineTransform(a: 1, b: 0, c: -length * slope / breadth,
                                            d: 1, tx: length * slope / 2, ty: 0))
        let start = CGPoint(x: (position - 0.45) * length, y: 0)
        let end = CGPoint(x: (position + 0.11) * length, y: 0)
        let field = CGRect(x: -length, y: 0, width: length * 3, height: breadth)
        water.fill(Path(field), with: .linearGradient(tide, startPoint: start, endPoint: end))

        // More of the pale contact image returns as the coating rinses clear.
        let reveal = Gradient(stops: [
            .init(color: .white, location: 0),
            .init(color: .white.opacity(0.76), location: 0.28),
            .init(color: .white.opacity(0.19), location: 0.71),
            .init(color: .white.opacity(0.43), location: 1)
        ])
        let white = GraphicsContext.Shading.linearGradient(reveal, startPoint: start, endPoint: end)
        g.fill(frond.white, with: white)
        var translucent = g
        translucent.opacity = 0.28
        translucent.fill(frond.lifted, with: white)
    }
}
