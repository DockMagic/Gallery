import DockMagicKit
import SwiftUI

// The beam and both grid rows follow the same finite SwiftUI transition.
enum UVSweep {
    static let duration = 0.86

    static func x(_ progress: Double) -> Double {
        1.2 * progress - 0.1
    }

    static func light(_ progress: Double, column: Int) -> Double {
        let center = (Double(column) + 0.5) / 10
        let t = min(1, max(0, (x(progress) - center + 0.045) / 0.15))
        return t * t * (3 - 2 * t)
    }
}

struct UVBeam: View {
    @Environment(\.dmTheme) var theme
    let progress: Double
    let editorHeight: CGFloat

    var body: some View {
        // Animate only the position. Both endpoints sit outside the clipping bounds.
        GeometryReader { proxy in
            let violet = theme.hue(.violet, .mark)
            let pale = theme.hue(.violet, .text)
            let width = proxy.size.width
            LinearGradient(stops: [
                .init(color: .clear, location: 0),
                .init(color: violet.opacity(0.17), location: 0.28),
                .init(color: violet.opacity(0.46), location: 0.44),
                .init(color: pale.opacity(0.72), location: 0.485),
                .init(color: .white.opacity(0.96), location: 0.5),
                .init(color: pale.opacity(0.72), location: 0.515),
                .init(color: violet.opacity(0.36), location: 0.56),
                .init(color: .clear, location: 1)
            ], startPoint: .leading, endPoint: .trailing)
            .frame(width: width * 0.18, height: proxy.size.height)
            .position(x: width * UVSweep.x(progress), y: proxy.size.height / 2)
        }
        .clipped()
        .mask {
            // Leave the filter and paging controls readable between the two surfaces.
            VStack(spacing: 0) {
                RoundedRectangle(cornerRadius: 10).frame(height: editorHeight)
                LinearGradient(colors: [.white, .clear, .clear, .white],
                               startPoint: .top, endPoint: .bottom).frame(height: 56)
                RoundedRectangle(cornerRadius: 8)
            }
        }
    }
}

struct UVCell: View, Animatable {
    @Environment(\.dmTheme) var theme
    let label: String
    let position: Int
    let size: CGFloat
    let selected: Bool
    let column: Int
    let ghost: Bool
    var progress: Double

    var animatableData: Double {
        get { progress }
        set { progress = newValue }
    }

    var body: some View {
        let light = ghost ? UVSweep.light(progress, column: column) : 0
        ZStack {
            if light < 1 { face(lit: false).opacity(1 - light) }
            if light > 0 { face(lit: true).opacity(light) }
        }
        .contentShape(RoundedRectangle(cornerRadius: 8))
    }

    private func face(lit: Bool) -> some View {
        let violet = theme.hue(.violet, .text)
        let glow = theme.hue(.violet, .mark)
        let shape = RoundedRectangle(cornerRadius: 8)
        let outlined = selected && (!ghost || lit)
        return VStack(spacing: 4) {
            Text(verbatim: label).font(.system(size: size, weight: .semibold, design: .monospaced))
                .lineLimit(1).minimumScaleFactor(0.88).frame(height: 25)
                .foregroundStyle(lit ? violet : theme.primaryText)
                .shadow(color: lit ? glow.opacity(0.7) : .clear, radius: 5)
            Text(String(position)).monospacedDigit().font(.system(size: 11, weight: .medium))
                .foregroundStyle(lit ? violet : theme.secondaryText)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(lit ? glow.opacity(selected ? 0.32 : 0.15) : theme.raised, in: shape)
        .overlay(shape.strokeBorder(outlined ? violet : lit ? glow.opacity(0.5) : .clear,
                                    lineWidth: outlined ? 2 : 1))
    }
}
