import DockMagicKit
import SwiftUI

struct RipstopKiteSkin: DockSkin {
    let id = "ripstop-kite"
    let name = "Ripstop Kite"
    var shell: SkinShell { .bare }
    var colors: SkinColors {
        SkinColors(palette: .midnight, hover: .clear, pressed: .clear, selected: .clear,
                   text: ink, secondaryText: Color(red: 0.105, green: 0.22, blue: 0.34),
                   separator: ink.opacity(0.76))
    }
    func background(_ c: SkinContext) -> some View {
        Kite(c: c)
    }
}

let ink = Color(red: 0.025, green: 0.102, blue: 0.196)
typealias G = GraphicsContext

// Work in span and chord coordinates. Keep the leading edge on the desktop side.
struct Wing {
    let side: Bool
    let left: Bool
    let span: CGFloat
    let chord: CGFloat
    let trailing: TrailingEdge
    init(_ c: SkinContext) {
        side = c.edge != .bottom
        left = c.edge == .left
        span = side ? c.size.height : c.size.width
        chord = side ? c.size.width : c.size.height
        let vertical = c.edge != .bottom
        let squares = c.tiles.compactMap { rect -> ClosedRange<CGFloat>? in
            guard !vertical && rect.width < c.size.height * 1.12 else { return nil }
            return rect.minX...rect.maxX
        }
        trailing = TrailingEdge(span:span,chord:chord,side:vertical,squares:squares)
    }
    func orient(_ g: inout G) {
        if side {
            g.concatenate(CGAffineTransform(a: 0, b: 1, c: left ? -1 : 1, d: 0, tx: left ? chord : 0, ty: 0))
        }
    }
    func local(_ rect: CGRect) -> CGRect {
        guard side else { return rect }
        return CGRect(x: rect.minY, y: left ? chord - rect.maxX : rect.minX,
                      width: rect.height, height: rect.width)
    }
}

struct Kite: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) private var reduce
    var body: some View {
        let wing = Wing(c)
        ZStack {
            Canvas { g, _ in
                wing.orient(&g)
                Fabric.draw(&g, wing: wing, context: c)
            }
            ForEach(c.tiles.indices, id: \.self) { i in
                let frame = c.tiles[i]
                let pad: CGFloat = wing.side ? 2.45 : 4.9
                let box = wing.side ? CGRect(x: 0, y: frame.minY - pad, width: wing.chord, height: frame.height + 2 * pad)
                                    : CGRect(x: frame.minX - pad, y: 0, width: frame.width + 2 * pad, height: wing.chord)
                SailView(context: c, wing: wing, offset: wing.local(box).minX, index: i, width: wing.local(frame).width,
                         hover: c.hoveredIndex == i || c.pressedIndex == i, pressed: c.pressedIndex == i,
                         still: reduce || c.isPreview || !c.dockVisible, preview: c.isPreview)
                    .frame(width: box.width, height: box.height)
                    .position(x: box.midX, y: box.midY)
            }
        }
        .frame(width: c.size.width, height: c.size.height)
    }
}

// Sampling an interrupted stroke gives the new motion its starting position.
struct Stroke {
    var from: CGFloat = 0
    var to: CGFloat = 0
    var start: TimeInterval = 0
    var duration: TimeInterval = 0

    func value(_ now: TimeInterval) -> CGFloat {
        guard duration > 0 else { return to }
        let t = max(0, min(1, (now - start) / duration))
        return from + (to-from) * t*t*(3-2*t)
    }
    mutating func change(_ active: Bool, at now: TimeInterval, over seconds: TimeInterval) {
        let target: CGFloat = active ? 1 : 0
        guard to != target else { return }
        from = value(now)
        to = target
        start = now
        duration = seconds
    }
}

struct Response {
    var bow = Stroke()
    var press = Stroke()
    var entered: TimeInterval = -2
    var until: TimeInterval {
        let flutter = bow.to == 1 ? entered + 1.6 : bow.start + bow.duration
        return max(flutter,press.start + press.duration)
    }
    mutating func update(_ hover: Bool, _ pressed: Bool, at t: TimeInterval) {
        if hover && bow.to == 0 { entered = t }
        bow.change(hover, at:t, over:hover ? 0.5 : 0.4)
        press.change(pressed, at:t, over:pressed ? 0.2 : 0.32)
    }
    func sample(_ t: TimeInterval) -> Gust {
        Gust(lift:bow.value(t),time:min(1.6,max(0,t-entered)),push:press.value(t))
    }
}

struct SailView: View {
    let context: SkinContext
    let wing: Wing
    let offset: CGFloat
    let index: Int
    let width: CGFloat
    let hover, pressed, still, preview: Bool
    @State private var response = Response()
    @State private var moving = false

    private var now: TimeInterval { ProcessInfo.processInfo.systemUptime }
    private var fixed: Gust {
        Gust(lift:hover ? 1 : 0,time:preview && hover ? 0.53 : 1.6,push:pressed ? 1 : 0)
    }

    var body: some View {
        Group {
            if moving && !still {
                DMAnimation(context, fps: 30) { _ in
                    Sail(wing:wing,offset:offset,index:index,width:width,wind:response.sample(now))
                }
            } else {
                Sail(wing:wing,offset:offset,index:index,width:width,wind:fixed)
            }
        }
        .onChange(of: [hover,pressed,still], initial:true) { _, _ in
            if still {
                moving = false
                response = Response()
            } else {
                response.update(hover,pressed,at:now)
                moving = response.until > now
            }
        }
        .task(id: response.until) {
            let wait = response.until - now
            if wait > 0 {
                do { try await Task.sleep(for:.seconds(wait)) }
                catch { return }
            }
            if !Task.isCancelled { moving = false }
        }
    }
}
