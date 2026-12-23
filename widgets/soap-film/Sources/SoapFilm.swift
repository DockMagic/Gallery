import DockMagicKit
import SwiftUI

struct SoapFilm: DockWidget {
    let id = "soap-film"
    let name = "Soap Film"
    let symbol = "bubbles.and.sparkles"
    var handlesGlyphTier: Bool { true }
    var tileWidth: TileWidth { .extraWide }
    var tileChrome: TileChrome { .fullBleed }
    var popupSizing: PopupSizing {
        let size = CGSize(width: 420, height: 530)
        return PopupSizing(preferred: size, min: size, max: size)
    }
    var previewStates: [PreviewState] { [.empty, .loading, .failed] }
    var previewExamples: [String] { ["Dipping", "Stirring", "Blowing", "Black film", "Rupture", "Popped"] }
    func tile(_ c: TileContext) -> some View { SoapFilmTile(c: c) }
    func popup(_ c: PopupContext) -> some View { SoapFilmPopup(c: c) }
}

struct SoapFilmTile: View {
    let c: TileContext
    @ObservedObject private var studio = FilmStudio.shared
    @Environment(\.accessibilityReduceMotion) private var reduced
    private var scene: Surface {
        c.isPreview ? .preview(c.previewState, c.previewExample) : studio.surface
    }
    private var tinyWord: String {
        switch scene.mode {
        case .failed, .unsaved: return "Fix"
        case .loading: return "Wait"
        case .ready:
            if scene.film == nil { return "Dip" }
            if !scene.active { return "Dry" }
            return scene.film?.thin == true ? "Thin" : "Wet"
        }
    }
    private var marked: Bool { scene.film?.thin == true || scene.mode == .failed || scene.mode == .unsaved }
    private var title: String {
        if scene.mode == .loading { return "Loading" }
        if scene.mode == .failed { return "Retry" }
        if scene.mode == .unsaved { return "Unsaved" }
        if scene.film == nil { return "Dip" }
        if scene.dip < 1 { return "Dipping" }
        return scene.active ? secondsLabel(scene.age) : "Popped"
    }
    var body: some View {
        let w = c.size.width, h = c.size.height
        let wide = w > h * 1.65
        let shape = RoundedRectangle(cornerRadius: min(w,h)*0.23, style: .continuous)
        ZStack {
            shape.fill(c.isPressed ? Color(rgb:0x27354a) : c.isHovered ? Color(rgb:0x172030) : Color.ink)
            if wide {
                HStack(spacing: 0) {
                    Loop(scene: scene, reduced: reduced).frame(width: h*0.96, height: h*0.96)
                    VStack(alignment: .leading, spacing: 0) {
                        if h >= 31 {
                            HStack(spacing: 3) {
                                if marked && scene.active && h >= 43 { Image(systemName: "exclamationmark.triangle.fill") }
                                Text(scene.active && scene.dip == 1 && scene.mode == .ready ? scene.label : "Soap Film")
                            }
                            .font(.system(size: max(10,h*0.2), weight: .medium))
                            .foregroundStyle(marked ? Color.honey : .mist)
                        }
                        Text(title).font(.system(size: max(12, h * (scene.active ? 0.37 : scene.mode == .ready ? 0.30 : 0.24)), weight: .semibold, design: .rounded))
                            .monospacedDigit().minimumScaleFactor(0.82)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.trailing, 5)
                }
            } else if h < 36 {
                let diameter = min(h-4, w-23)
                HStack(spacing: 1) {
                    Loop(scene:scene,reduced:reduced).frame(width:diameter,height:diameter)
                    Text(tinyWord).font(.system(size: 10,weight: .semibold,design:.rounded).width(.condensed))
                        .foregroundStyle(marked ? Color.honey : .white)
                }
            } else {
                let size = min(w,h)
                let full = h >= 44 && w >= 51
                let font = full ? min(w * 0.209,h * 0.25) : max(10, min(w*0.25,h*0.32))
                let picture = min(w-2, h - font*1.2 - 3)
                VStack(spacing: 0) {
                    Loop(scene: scene,reduced: reduced).frame(width: picture, height: picture)
                    Text(full ? title : tinyWord)
                        .font(.system(size: font, weight: .semibold, design: .rounded)).monospacedDigit()
                        .minimumScaleFactor(0.86).foregroundStyle(marked ? Color.honey : .white)
                        .frame(width: w-6)
                }.padding(.bottom, min(3,size*0.05))
            }
            shape.strokeBorder(c.isPressed ? .white : c.isPopupOpen ? Color.ice : c.isHovered ? Color.mist : .white.opacity(0.14),
                               lineWidth: c.isPopupOpen || c.isPressed ? 2 : 1)
        }
        .frame(width: w,height:h)
        .foregroundStyle(.white)
        .background {
            if !c.isPreview && c.dockVisible && !c.isPopupOpen && scene.running {
                if reduced {
                    ReducedClock()
                } else {
                    DMAnimation(c, fps: scene.fast ? 30 : 8) { seconds in
                        Color.clear.onChange(of: seconds) { _,_ in studio.tick(reduced: false) }
                    }
                }
            }
        }
        .tileValue(scene.active ? scene.label + " " + title : title)
    }
}

// Only the elapsed seconds need a clock when continuous animation is disabled.
struct ReducedClock: View {
    var body: some View {
        Color.clear.task {
            while !Task.isCancelled {
                do { try await Task.sleep(for: .seconds(1)) } catch { return }
                FilmStudio.shared.tick(reduced: true)
            }
        }
    }
}

struct PearlStyle: ButtonStyle {
    var danger = false
    @Environment(\.isEnabled) private var enabled
    func makeBody(configuration: Configuration) -> some View {
        let shape = Capsule()
        configuration.label
            .font(.system(size: 15,weight: .semibold))
            .foregroundStyle(Color.ink)
            .padding(.horizontal, 18).frame(height: 41)
            .background {
                shape.fill(LinearGradient(colors: danger ? [.white, .honey] : [Color(rgb:0x9af8ff),Color(rgb:0xd6eeff),Color(rgb:0xd2bbff)], startPoint: .topLeading, endPoint: .bottomTrailing))
                    .shadow(color: Color.ice.opacity(0.14), radius: 8)
                shape.strokeBorder(.white.opacity(0.65), lineWidth: 1)
            }
            .opacity(enabled ? (configuration.isPressed ? 0.7 : 1) : 0.45)
    }
}

struct SoapFilmPopup: View {
    let c: PopupContext
    @ObservedObject private var studio = FilmStudio.shared
    @Environment(\.accessibilityReduceMotion) private var reduced
    @FocusState private var focused: Bool
    @State private var confirming = false
    private var scene: Surface {
        c.isPreview ? .preview(c.previewState, c.previewExample) : studio.surface
    }
    private var readout: String {
        switch scene.mode {
        case .loading: return "Loading"
        case .failed: return "History unavailable"
        case .unsaved: return "Not saved"
        case .ready:
            if scene.film == nil { return "Ready" }
            if !scene.active { return "Popped" }
            if scene.dip < 1 { return "Dipping" }
            if scene.blowing { return "Blowing" }
            if scene.film?.thin == true { return "Thinning" }
            return "Flowing"
        }
    }
    private var action: String {
        switch scene.mode {
        case .failed: return "Retry"
        case .unsaved: return "Retry save"
        case .loading: return "Loading"
        case .ready: return scene.film == nil ? "Dip loop" : "Dip again"
        }
    }
    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 7) {
                Text("Soap Film").font(.system(size: 22, weight: .semibold, design: .rounded))
                Spacer()
                Circle().fill(scene.active ? (scene.film?.thin == true ? Color.honey : .ice) : .mist).frame(width: 7, height: 7)
                Text(readout).foregroundStyle(Color.mist).font(.system(size: 14, weight: .medium))
                if scene.active {
                    Text(secondsLabel(scene.age)).font(.system(size: 19,weight: .medium, design: .rounded)).monospacedDigit()
                }
            }.padding(.horizontal,22).frame(height: 58)
            ZStack {
                Loop(scene: scene, reduced: reduced)
                    .contentShape(Rectangle())
                    .onContinuousHover { phase in
                        switch phase {
                        case .active(let p): studio.stir(CGPoint(x: (p.x-185)/155, y: (p.y-185)/155), reduced: reduced)
                        case .ended: studio.stir(nil, reduced: reduced)
                        }
                    }
                if !scene.running {
                    idleMessage.allowsHitTesting(false)
                }
            }.frame(width: 370,height:370)
            HStack(spacing: 6) {
                Image(systemName: "cursorarrow.rays")
                Text("Move to stir")
                Circle().fill(Color.mist.opacity(0.5)).frame(width:3,height:3).padding(.horizontal,6)
                Text("Hold")
                Text("Space").fontWeight(.medium).padding(.vertical,2).padding(.horizontal,7)
                    .background(RoundedRectangle(cornerRadius: 5).strokeBorder(Color.mist.opacity(0.5)))
                Text("to blow")
            }.font(.system(size:13)).foregroundStyle(Color.mist).frame(height: 26)
            Spacer(minLength: 0)
            HStack(spacing: 12) {
                if confirming {
                    Text("Clear film and record?").font(.system(size:14,weight:.medium))
                    Spacer(minLength: 0)
                    Button("Cancel") { confirming = false; focused = true }.buttonStyle(.plain)
                    Button("Clear") { studio.clear(); confirming = false; focused = true }.buttonStyle(PearlStyle(danger:true))
                } else {
                    Image(systemName: "trophy").font(.system(size: 20)).foregroundStyle(Color.honey)
                    VStack(alignment:.leading,spacing:1) {
                        Text("Longest film").foregroundStyle(Color.mist).font(.system(size:12,weight:.medium))
                        Text(scene.book.best > 0 ? secondsLabel(scene.book.best) : (scene.mode == .ready ? "No record yet" : "Unavailable"))
                            .font(.system(size:scene.book.best > 0 ? 19 : 14,weight:.semibold,design:.rounded)).monospacedDigit()
                    }
                    if scene.book.best > 0 || scene.film != nil {
                        Button {
                            confirming = true
                            studio.blow(false)
                        } label: {
                            Image(systemName:"trash").font(.system(size:14)).foregroundStyle(Color.mist)
                                .frame(width:32,height:32).background(Circle().strokeBorder(.white.opacity(0.17)))
                        }.buttonStyle(.plain).accessibilityLabel("Clear film and record")
                    }
                    Spacer()
                    Button {
                        switch scene.mode {
                        case .failed: Task { await studio.load() }
                        case .unsaved: studio.save()
                        case .ready: studio.dip(reduced: reduced)
                        case .loading: break
                        }
                        focused = true
                    } label: {
                        Label(action,systemImage: scene.mode == .ready ? "drop.fill" : "arrow.clockwise")
                    }
                    .buttonStyle(PearlStyle()).disabled(scene.mode == .loading || scene.dip < 1)
                    .keyboardShortcut(.return, modifiers: [])
                }
            }.padding(.horizontal,22).frame(height: 48).padding(.bottom,16)
        }
        .frame(width: c.size.width,height:c.size.height)
        .foregroundStyle(.white).background(Color.ink)
        .background {
            if !c.isPreview && c.isKey && scene.running {
                if reduced {
                    ReducedClock()
                } else {
                    DMAnimation(c, fps: scene.fast ? 30 : 10) { seconds in
                        Color.clear.onChange(of: seconds) { _,_ in studio.tick(reduced: false) }
                    }
                }
            }
        }
        .focusable().focusEffectDisabled().focused($focused)
        .onAppear { focused = true }
        .onChange(of: c.isKey) { _, key in
            if !key { studio.blow(false) } else { focused = true }
        }
        .onDisappear { if !c.isPreview { studio.blow(false); studio.stir(nil, reduced: reduced) } }
        .onKeyPress(phases: [.down,.repeat,.up]) { press in
            guard press.key == .space, !press.modifiers.contains(.command), !confirming else { return .ignored }
            studio.blow(press.phase != .up)
            return .handled
        }
    }

    @ViewBuilder private var idleMessage: some View {
        let failed = scene.mode == .failed
        let loading = scene.mode == .loading
        VStack(spacing: 9) {
            Image(systemName: failed ? "drop.triangle" : "drop").font(.system(size: 32,weight: .light)).foregroundStyle(Color.ice)
            Text(failed ? "Couldn’t read history" : loading ? "Reading history" : scene.film == nil ? "Dip the loop" : "Film popped")
                .font(.system(size:21,weight:.medium,design:.rounded))
            if !loading {
                Text(failed ? "Your saved record is untouched." : scene.film == nil ? "Draw a fresh sheet of soap." : "Lasted " + secondsLabel(scene.age))
                    .font(.system(size:14)).foregroundStyle(Color.mist)
            }
        }
    }
}
