import DockMagicKit
import SwiftUI

struct NoteName: View {
    let name: String
    let size: CGFloat
    let design: Font.Design
    init(_ name: String, size: CGFloat, design: Font.Design = .serif) {
        self.name = name
        self.size = size
        self.design = design
    }
    var body: some View {
        let sign = String(name.dropFirst()).replacingOccurrences(of:"♭♭",with:"𝄫")
        HStack(spacing:sign == "♭" ? -0.045*size : -0.025*size) {
            Text(String(name.prefix(1))).font(.system(size:size,weight:.bold,design:design))
            if !sign.isEmpty {
                Text(sign)
                    .font(.system(size:max(10,size*0.83),weight:.bold))
                    .offset(y:-size*0.105)
            }
        }
        .fixedSize()
        .accessibilityElement(children:.ignore)
        .accessibilityLabel(name)
    }
}

struct ChordBuilder: DockWidget {
    let id = "chord-builder"
    let name = "Chord Builder"
    let symbol = "pianokeys"
    var tileWidth: TileWidth { .extraWide }
    var tileChrome: TileChrome { .fullBleed }
    var handlesGlyphTier: Bool { true }
    var popupSizing: PopupSizing {
        let size = CGSize(width:640,height:548)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    var previewStates: [PreviewState] { [.empty,.loading,.failed] }
    var previewExamples: [String] { ["Inversion","Seventh inversion","Triple sharp","Quiz","Correction"] }
    func tile(_ c: TileContext) -> some View { ChordBuilderTile(c:c) }
    func popup(_ c: PopupContext) -> some View { ChordBuilderPopup(c:c) }
}

extension Practice {
    static func preview(_ example: String?) -> Practice {
        var p = Practice(current:Chord(letter:.E,sign:.flat,quality:.maj7))
        if example == "Inversion" {
            p.current = Chord(letter:.G,sign:.sharp,quality:.aug)
            p.inversion = 1
        } else if example == "Seventh inversion" {
            p.current = Chord(letter:.B,sign:.flat,quality:.dom7)
            p.inversion = 2
        } else if example == "Triple sharp" {
            p.current = Chord(letter:.B,sign:.sharp,quality:.aug)
        } else if example == "Quiz" || example == "Correction" {
            let prompt = Chord(letter:.D,sign:.flat,quality:.half)
            p.current = prompt
            p.start(prompt)
            p.keys = [61,64,67]
            if example == "Correction" { p.toggle(70); p.check() }
        }
        return p
    }
}

struct ChordBuilderTile: View {
    let c: TileContext
    @ObservedObject private var studio = Studio.shared
    @State private var roll = Strike()
    var phase: Studio.Phase {
        guard c.isPreview else { return studio.phase }
        if c.previewState == .loading { return .loading }
        if c.previewState == .failed { return .failed }
        return .ready
    }
    var practice: Practice {
        if !c.isPreview { return studio.state }
        return c.previewState == .empty ? Practice() : Practice.preview(c.previewExample)
    }
    var chord: Chord? { phase == .ready ? practice.today(studio.day) : nil }
    var visibleTones: [Tone] { chord.map { practice.tileTones(for:$0) } ?? [] }
    private func compactName(_ chord: Chord, size: CGFloat) -> some View {
        HStack(spacing:0) {
            NoteName(chord.root,size:size)
            Text(chord.quality.symbol).font(.system(size:size,weight:.bold,design:.serif))
                .minimumScaleFactor(0.76)
        }.frame(height:size*1.04)
    }
    var message: String {
        switch phase {
        case .initial,.loading: return "Loading"
        case .failed: return "Retry"
        case .unsaved: return "Unsaved"
        case .ready: return "Build"
        }
    }
    var w: CGFloat { c.size.width }
    var h: CGFloat { c.size.height }
    var wide: Bool { w > 1.85*h }
    var tiny: Bool { h < 35 }
    var full: Bool { h >= 50 }
    private func qualityLabel(_ q: Quality, size: CGFloat) -> some View {
        Text(q.short)
            .font(.system(size:size,weight:.semibold))
            .fontWidth(q == .half ? .compressed : q.short.count >= 11 ? .condensed : .standard)
            .minimumScaleFactor(0.87)
    }
    var body: some View {
        let shape = RoundedRectangle(cornerRadius:min(13,h*0.19))
        ZStack {
            shape.fill(RadialGradient(colors:[paint(0x5d6b34),paint(0x154831),paint(0x04241c)],
                                      center:.top,startRadius:0,endRadius:max(w,h)*0.78))
            if wide {
                HStack(spacing:3) {
                    VStack(alignment:.leading,spacing:0) {
                        if full && h >= 66 {
                            Text(chord == nil ? "CHORD BUILDER" : "TODAY’S CHORD")
                                .tracking(0.65).font(.system(size:10,weight:.bold)).foregroundStyle(brass)
                                .minimumScaleFactor(0.94)
                        }
                        if let chord {
                            if full {
                                NoteName(chord.root,size:min(32,h*0.41))
                                qualityLabel(chord.quality,size:min(18,h*0.21))
                            } else {
                                compactName(chord,size:h*0.45)
                            }
                        } else {
                            Text(phase == .ready && full ? "Pick a root" : message)
                                .font(.system(size:min(15,h*0.33),weight:.semibold)).minimumScaleFactor(0.8)
                        }
                    }.frame(maxWidth:.infinity,alignment:.leading)
                    VStack(spacing:0) {
                        if full { GlassShade().frame(width:w*0.33,height:h*0.265) }
                        miniature
                    }.frame(width:w*0.43)
                }.padding(.horizontal,full ? 7:4).padding(.vertical,full ? 5:3)
            } else {
                VStack(spacing:h < 27 ? 0:1) {
                    if let chord {
                        if h >= 60 && w >= 76 {
                            VStack(spacing:0) {
                                NoteName(chord.root,size:min(21,h*0.255))
                                qualityLabel(chord.quality,size:min(h*0.18,15))
                            }
                        } else {
                            compactName(chord,size:max(10,min(h*0.41,21)))
                        }
                    } else {
                        Text(tiny ? (phase == .loading || phase == .initial ? "Wait" : phase == .unsaved ? "Save" : message) :
                                (full && phase == .ready ? "Pick a root" : message))
                            .font(.system(size:tiny ? 10:min(14,h*0.29),weight:.semibold)).minimumScaleFactor(0.85)
                    }
                    miniature.frame(maxHeight:h*0.48)
                }.padding(.horizontal,4).padding(.top,tiny ? 2:4).padding(.bottom,tiny ? 2:5)
            }
            shape.fill(.black.opacity(c.isPressed ? 0.27:0))
            shape.strokeBorder(c.isPopupOpen ? cream : c.isHovered ? brass : brass.opacity(0.52),
                              lineWidth:c.isPressed ? 3 : c.isPopupOpen ? 2 : c.isHovered ? 1.6:0.8)
        }
        .frame(width:w,height:h).foregroundStyle(cream).lineLimit(1)
        .tileValue(chord.map { "Today's chord, " + $0.name } ?? (phase == .ready ? "Pick a root" : message))
        .task { if !c.isPreview { await studio.load() } }
        .onChange(of:c.isHovered) { _, hover in
            if hover && !c.isPopupOpen { sweep() }
        }
        .onChange(of:chord) { _,_ in if !c.isPopupOpen { sweep() } }
        .onChange(of:c.isPopupOpen) { _, open in if !open { sweep() } }
    }
    var miniature: some View {
        let tones = visibleTones
        return Piano(mini:true,tones:tones,strike:tones.isEmpty ? Strike() : roll)
            .id(tones.isEmpty)
            .clipShape(RoundedRectangle(cornerRadius:max(1,h*0.05)))
    }
    func sweep() {
        guard c.dockVisible, !c.isPreview, !visibleTones.isEmpty else { return }
        roll = Strike(notes:visibleTones.map(\.midi))
    }
}
