import DockMagicKit
import SwiftUI

// Generated once from the original crater and grain model. The phase mask
// still works if the host cannot load the bundled print.
private enum Emulsion {
    static let plate = DMResources.image("Emulsion.png")
}

struct Light: Shape {
    var phase: Double
    var animatableData: Double {
        get { phase }
        set { phase = newValue }
    }
    func path(in rect: CGRect) -> Path {
        let sign = sin(phase*2*Double.pi) >= 0 ? 1.0 : -1.0
        let k = cos(phase*2*Double.pi)
        var path = Path()
        for i in 0...128 {
            let angle = Double(i)*Double.pi/64
            let x = abs(sin(angle))*sign*(i <= 64 ? 1 : k)
            let point = CGPoint(x:rect.midX+x*rect.width/2,y:rect.midY-cos(angle)*rect.height/2)
            if i == 0 { path.move(to:point) } else { path.addLine(to:point) }
        }
        path.closeSubpath()
        return path
    }
}

struct PrintMoon: View {
    let phase: Double
    let diameter: CGFloat
    var body: some View {
        let photo = Color.white.overlay {
            if let plate = Emulsion.plate { plate.resizable() }
        }
        ZStack {
            Circle().fill(.black)
            photo.opacity(0.21)
            photo.mask(Light(phase:phase))
            Circle().strokeBorder(.white.opacity(0.38),lineWidth:0.65)
        }
        .frame(width:diameter,height:diameter)
        .clipShape(Circle())
        .accessibilityHidden(true)
    }
}

// Keep the tile's texture and rim inside one disk, without an outer shadow.
struct TileMoon: View {
    let phase: Double

    var body: some View {
        Canvas { context, size in
            let rect = CGRect(origin:.zero,size:size)
            let disk = Path(ellipseIn:rect)
            func expose(_ layer: inout GraphicsContext) {
                if let photo = Emulsion.plate { layer.draw(photo,in:rect) }
                else { layer.fill(disk,with:.color(.white)) }
            }
            context.clip(to:disk)
            context.fill(disk,with:.color(.black))
            var dark = context
            dark.opacity = 0.21
            expose(&dark)
            var lit = context
            lit.clip(to:Light(phase:phase).path(in:rect))
            expose(&lit)
            context.stroke(disk,with:.color(.white.opacity(0.38)),lineWidth:1.3)
        }
        .accessibilityHidden(true)
    }
}
