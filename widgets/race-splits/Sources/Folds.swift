import SwiftUI

// Heights exclude the curl. One clock drives both the hinges and the edge of the roll.
struct FoldSequence {
    let heights: [CGFloat]
    let interval: CGFloat
    let opening: CGFloat

    static let visibleRows = 11
    static let finishHeight: CGFloat = 52
    var paperHeight: CGFloat { heights.reduce(0,+) }

    static func checkpoints(_ count: Int, height: CGFloat) -> Self {
        let visible = min(visibleRows, max(0, count))
        // Long bands leave room to scroll. On short bands the last crease meets the finish.
        let scrolling = count > visibleRows
        let tail = scrolling ? 84 : finishHeight
        let available = max(0,height-tail)
        let rowHeight = min(76,available / CGFloat(max(1,visible)))
        return Self(heights: Array(repeating:rowHeight, count:visible) + [tail],
                    interval: 60, opening: 45)
    }

    static func tile(_ heights: [CGFloat]) -> Self {
        let step = 700 / CGFloat(max(1, heights.count))
        return Self(heights: heights, interval: step, opening: step * 0.78)
    }

    var milliseconds: CGFloat { interval * CGFloat(heights.count) }

    func hinge(_ index: Int, at time: CGFloat) -> CGFloat {
        let local = (time - interval * CGFloat(index)) / opening
        return min(1, max(0, local))
    }

    // Orthographic projection of a flap rotating 90 degrees about its top edge.
    func edge(at time: CGFloat) -> CGFloat {
        heights.indices.reduce(0) { y, i in
            y + heights[i] * sin(hinge(i, at: time) * .pi / 2)
        }
    }
}

struct Perforation: View {
    var small = false
    var body: some View {
        Canvas { ctx, size in
            let pitch: CGFloat = small ? 4 : 7
            let length: CGFloat = small ? 2.25 : 4
            let depth: CGFloat = small ? 0.7 : 1.15
            var holes = Path()
            for x in stride(from: CGFloat(1), through: size.width - length - 0.5, by: pitch) {
                holes.addRoundedRect(in: CGRect(x:x,y:0,width:length,height:depth),
                                     cornerSize: CGSize(width:depth/2,height:depth/2))
            }
            ctx.fill(holes, with:.color(.ink.opacity(small ? 0.52 : 0.36)))
            ctx.translateBy(x:0, y:depth)
            ctx.fill(holes, with:.color(.white.opacity(0.65)))
        }
        .frame(height:small ? 1.5 : 2.5)
        .allowsHitTesting(false)
    }
}

// Keep the state outside the optional plan, so the first goal also starts a run.
struct Unrolling<Content: View>: View {
    let key: String?
    let sequence: FoldSequence
    let preview: CGFloat?
    @ViewBuilder var content: (CGFloat) -> Content
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var progress: CGFloat = 1
    @State private var revision = 0

    var body: some View {
        content(preview ?? (reduce ? 1 : progress))
            .onChange(of: key) { _, goal in
                progress = goal != nil && !reduce ? 0 : 1
                revision &+= 1
            }
            .task(id: revision) {
                guard progress == 0, !reduce else { return }
                do { try await Task.sleep(for: .milliseconds(20)) } catch { return }
                withAnimation(.linear(duration: Double(sequence.milliseconds) / 1000)) {
                    progress = 1
                }
            }
    }
}

struct FoldingPaper<Panel: View, Open: View>: View, Animatable {
    let sequence: FoldSequence
    var progress: CGFloat
    let lip: CGFloat
    @ViewBuilder var panel: (Int) -> Panel
    @ViewBuilder var open: () -> Open

    var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }

    var body: some View {
        let time = sequence.milliseconds * progress
        let edge = sequence.edge(at: time)
        let length = sequence.paperHeight
        let rolled = 1 - edge / max(1,length)
        let diameter = lip * (1 + 0.58 * rolled)
        ZStack(alignment: .top) {
            Stock()
            if progress >= 1 && Open.self != EmptyView.self {
                open().frame(height: length)
            } else {
                VStack(spacing:0) {
                    ForEach(sequence.heights.indices,id:\.self) { i in
                        let angle = 90 * (1 - sequence.hinge(i,at:time))
                        panel(i)
                            .frame(maxWidth:.infinity)
                            .frame(height:sequence.heights[i])
                            .overlay {
                                Color.ink.opacity(0.31 * Double(angle) / 90).allowsHitTesting(false)
                            }
                            .rotation3DEffect(.degrees(-Double(angle)), axis:(x:1,y:0,z:0),
                                              anchor:.top, perspective:0)
                            .zIndex(Double(-i))
                    }
                }.allowsHitTesting(false)
            }
            Lip(turns: edge / max(4,lip*3))
                .frame(height:diameter)
                .offset(y:edge)
                .allowsHitTesting(false)
        }
        .frame(height:length + lip)
    }
}
