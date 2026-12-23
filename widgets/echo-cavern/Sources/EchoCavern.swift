import DockMagicKit
import SwiftUI

struct EchoCavern: DockWidget {
    let id = "echo-cavern"
    let name = "Echo Cavern"
    let symbol = "eyes"
    var tileWidth: TileWidth { .wide }
    var tileChrome: TileChrome { .fullBleed }
    var handlesGlyphTier: Bool { true }
    var popupSizing: PopupSizing {
        PopupSizing(preferred: CGSize(width: 490, height: 610),
                    min: CGSize(width: 410, height: 530), max: CGSize(width: 580, height: 700))
    }
    var previewStates: [PreviewState] { [.empty,.loading,.failed] }
    var previewExamples: [String] { ["Dark","Deep cave","Help","Escaped","Lost"] }
    func tile(_ c: TileContext) -> some View { CavernTile(c:c) }
    func popup(_ c: PopupContext) -> some View { CavernPopup(c:c) }
}

struct CavernTile: View {
    let c: TileContext
    @ObservedObject private var session = Session.shared
    @Environment(\.accessibilityReduceMotion) private var reduced
    @State private var pulseStart: Date?

    var body: some View {
        let w = c.size.width, h = c.size.height
        let wide = c.edge == .bottom && w > 1.48*h
        let tiny = c.tier == .glyph
        let full = c.tier == .full
        let state = c.isPreview ? Example.readiness(c.previewState) : session.state
        let best = c.isPreview ? Example.show(c.previewState,c.previewExample).deepest : session.journal.deepest
        let hasValue = best > 0
        let word = state == .loading ? "Loading" : state == .ready ? "Play" : "Retry"
        let blinking = !reduced && !c.isPreview && c.dockVisible
        let border = RoundedRectangle(cornerRadius: min(h,w)*0.21,style:.continuous)
        let eyes = Group {
            if blinking, let pulseStart {
                DMAnimation(c, fps:24) { _ in
                    EchoEyes(phase: Date().timeIntervalSince(pulseStart) / 0.68)
                }
            } else if c.isPreview && c.previewExample == "Deep cave" && !reduced {
                EchoEyes(phase:0.18)
            } else { EchoEyes() }
        }
        let number = Text(hasValue ? levelText(best) : word)
            .font(.system(size:hasValue ? max(11,h*(full ? 0.44 : 0.45)) : (state == .ready ? max(10,min(h*0.29,15)) : 11), weight:.medium,design:.rounded))
            .monospacedDigit().minimumScaleFactor(0.66).lineLimit(1)
        let label = Text(hasValue ? "Best level" : "Echo Cavern")
            .font(.system(size:max(10,min(14,h*0.168)),weight:.medium))
            .foregroundStyle(pearl.opacity(0.8))
        ZStack {
            border.fill(.black)
            border.strokeBorder(pearl.opacity(c.isPressed ? 1 : c.isPopupOpen ? 0.93 : c.isHovered ? 0.78 : 0.29),
                                lineWidth:c.isPopupOpen ? 2 : 1)
            if wide {
                HStack(spacing: 3) {
                    eyes.frame(width:w*(full ? 0.35 : 0.38),height:h*0.7)
                    VStack(spacing:0) {
                        if full { label }
                        if !full && !hasValue {
                            smallStatus(state)
                        } else if !full && !tiny && hasValue && best < 10 && w > 82 {
                            HStack(spacing:2) {
                                Text("Best").font(.system(size:10))
                                number
                            }
                        } else { number }
                    }.frame(maxWidth:.infinity)
                }.padding(.horizontal,5)
            } else if tiny {
                VStack(spacing:0) {
                    eyes.frame(width:w*0.65,height:h*0.31)
                    if hasValue { number }
                    else { smallStatus(state) }
                }.padding(.horizontal,4)
            } else {
                VStack(spacing:0) {
                    eyes.frame(width:w*0.65,height:h*(full ? 0.42 : 0.37))
                    if hasValue {
                        HStack(spacing:3) {
                            if full && best < 100 {
                                VStack(alignment:.leading, spacing:-1) {
                                    Text("Best")
                                    Text("level")
                                }.font(.system(size:max(10,h*0.16),weight:.medium))
                            } else if best < 10 || (best < 100 && w > 60) {
                                Text("Best").font(.system(size:max(10,h*0.18)))
                            }
                            number
                        }
                    } else if full && state == .ready { label }
                    else { number }
                }.padding(.horizontal,4)
            }
        }
        .foregroundStyle(pearl)
        .frame(width:w,height:h)
        .scaleEffect(c.isPressed ? 0.92 : 1)
        .tileValue(hasValue ? "Deepest level \(best)" : word)
        .task(id:blinking) {
            guard blinking else { pulseStart = nil; return }
            while !Task.isCancelled {
                do {
                    try await Task.sleep(for:.seconds(5.8))
                    pulseStart = Date()
                    try await Task.sleep(for:.milliseconds(680))
                    pulseStart = nil
                } catch { pulseStart = nil; return }
            }
        }
    }

    @ViewBuilder func smallStatus(_ state: Readiness) -> some View {
        if state == .ready { Text("Play").font(.system(size:10,weight:.medium)) }
        else {
            Image(systemName:state == .loading ? "hourglass" : "arrow.clockwise")
                .font(.system(size:10))
        }
    }
}
