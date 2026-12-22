import SwiftUI

// A fresh ID also triggers a second copy of the same drawer.
struct CopyEvent: Identifiable {
    enum Source: Equatable { case tile, popup(UUID) }
    let id = UUID()
    let drawer: UUID
    let source: Source

    func trigger(_ surface: Source, drawer item: UUID?) -> UUID? {
        source == surface && drawer == item ? id : nil
    }
}

struct CopyPose {
    static let duration = 0.66
    let slide: CGFloat
    let paper: CGFloat

    init(_ progress: Double, reduced: Bool = false) {
        func ease(_ a: Double, _ b: Double) -> CGFloat {
            let t = min(1, max(0, (progress - a) / (b - a)))
            return t * t * (3 - 2 * t)
        }
        slide = reduced ? 0 : ease(0, 0.29) - ease(0.72, 1)
        paper = reduced ? 0 : ease(0.15, 0.41) - ease(0.64, 0.85)
    }
}

struct CopyMotion: ViewModifier {
    let trigger: UUID?
    var preview = false
    var miniature = false
    @Environment(\.accessibilityReduceMotion) private var reduce

    @ViewBuilder func body(content: Content) -> some View {
        if reduce || preview {
            stage(content, pose: CopyPose(0.5, reduced: reduce))
        } else {
            content.keyframeAnimator(initialValue: 0.0, trigger: trigger) { front, time in
                stage(front, pose: CopyPose(trigger == nil ? 0 : time))
            } keyframes: { _ in
                MoveKeyframe(0.0)
                LinearKeyframe(1.0, duration: CopyPose.duration)
            }
        }
    }

    // The front travels down toward the viewer, revealing the dark box behind it.
    // Its lower edge stays in the slot so the neighbouring labels remain visible.
    private func stage<Front: View>(_ front: Front, pose: CopyPose) -> some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            let travel = h * (miniature ? 0.50 : 0.32)
            let lift = travel * pose.slide
            ZStack(alignment: .top) {
                if pose.slide > 0 {
                    RoundedRectangle(cornerRadius: 4)
                        .fill(wash(0x100806, 0x482513, 0x1d0c05))
                        .overlay {
                            HStack {
                                Capsule().fill(wash(0xb8763c,0x5e3015)).frame(width: miniature ? 1.5 : 5)
                                Spacer()
                                Capsule().fill(wash(0xb8763c,0x5e3015)).frame(width: miniature ? 1.5 : 5)
                            }.padding(.horizontal, miniature ? 1 : 4)
                        }
                    if pose.paper > 0 {
                        CopySlip(miniature: miniature, marked: !miniature || travel >= 10)
                            .frame(width: w * (miniature ? 0.72 : 0.68), height: travel)
                            .scaleEffect(x: 0.85 + 0.15 * pose.paper, y: 1, anchor: .bottom)
                            .rotationEffect(.degrees(-2 * pose.paper))
                            .offset(y: travel * (1.12 - 1.04 * pose.paper))
                    }
                }
                front
                    .frame(width: w, height: h - lift)
                    .offset(y: lift)
            }
            .frame(width: w, height: h, alignment: .top)
        }
    }
}

private struct CopySlip: View {
    let miniature: Bool
    let marked: Bool
    var body: some View {
        RoundedRectangle(cornerRadius: miniature ? 1 : 2)
            .fill(wash(0xfff6d6,0xffedbc,0xe4bd7b))
            .overlay {
                if marked {
                    HStack(spacing: 5) {
                        Image(systemName: "checkmark").font(.system(size: miniature ? 10 : 12, weight: .bold))
                        if !miniature { Text("Copied").font(.custom(Lettering.hand, size: 17)) }
                    }.foregroundStyle(Color.ink).offset(y: miniature ? -0.9 : -1)
                } else {
                    // A short ink flourish for slips too small to carry type.
                    Canvas { ctx, size in
                        var stroke = Path()
                        for i in 0...16 {
                            let t = CGFloat(i) / 16
                            let p = CGPoint(x: size.width * (0.19 + t * 0.56),
                                            y: size.height * (0.46 + 0.14 * sin(t * 14)))
                            if i == 0 { stroke.move(to: p) } else { stroke.addLine(to: p) }
                        }
                        ctx.stroke(stroke, with: .color(Color.ink), lineWidth: 0.9)
                    }
                }
            }
            .overlay(alignment: .topTrailing) {
                Path { p in
                    let side: CGFloat = miniature ? 3 : 7
                    p.move(to: .zero)
                    p.addLine(to: CGPoint(x: side, y: side))
                    p.addLine(to: CGPoint(x: 0, y: side))
                    p.closeSubpath()
                }.fill(Color(wood: 0xd6a75f)).frame(width: miniature ? 3 : 7, height: miniature ? 3 : 7)
            }
            .compositingGroup()
            .shadow(color: .black.opacity(0.7), radius: 1, y: 1)
            .allowsHitTesting(false).accessibilityHidden(true)
    }
}
