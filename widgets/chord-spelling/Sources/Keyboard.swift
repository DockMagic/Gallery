import SwiftUI

func paint(_ rgb: Int) -> Color {
    Color(red: Double(rgb >> 16 & 255)/255, green: Double(rgb >> 8 & 255)/255, blue: Double(rgb & 255)/255)
}
let cream = paint(0xffedbd)
let brass = paint(0xe6bd70)
let ink = paint(0x322419)
let pine = paint(0x063a2d)
func wash(_ colors: [Int], across: Bool = false) -> LinearGradient {
    LinearGradient(colors: colors.map(paint), startPoint: across ? .leading : .top, endPoint: across ? .trailing : .bottom)
}

enum KeyMark: Equatable {
    case plain, selected, wrong, note(String), missed(String)

    static func resolve(_ midi: Int, tones: [Tone], picks: [Int], graded: Bool, mini: Bool) -> Self {
        let picked = picks.contains(midi)
        let pitch = tones.first { $0.pc == midi % 12 }
        if graded {
            if picked { return pitch.map { .note($0.name) } ?? .wrong }
            if let pitch, pitch.midi == midi, !picks.contains(where: { $0 % 12 == pitch.pc }) {
                return .missed(pitch.name)
            }
        } else {
            if let pitch, mini || pitch.midi == midi { return .note(pitch.name) }
            if picked { return .selected }
        }
        return .plain
    }
    var label: String {
        switch self {
        case .missed(let name), .note(let name): return name
        case .wrong: return "×"
        default: return ""
        }
    }
    var fill: Color {
        switch self {
        case .note: return pine
        case .missed: return paint(0x493116)
        case .wrong: return paint(0x9b3025)
        case .selected: return brass
        case .plain: return .clear
        }
    }
    var status: String {
        switch self {
        case .missed: return "Missing"
        case .wrong: return "Wrong"
        case .selected: return "Selected"
        case .note: return "Correct"
        case .plain: return ""
        }
    }
}

struct Piano: View {
    let mini: Bool
    let tones: [Tone]
    var picks: [Int] = []
    var graded = false
    var strike: Strike
    var hit: ((Int) -> Void)?
    static func black(_ note: Int) -> Bool { [1,3,6,8,10].contains(note % 12) }
    var range: ClosedRange<Int> { mini ? 60...71 : PianoRange }
    var body: some View {
        GeometryReader { geo in
            let width = geo.size.width
            let height = geo.size.height
            let rail: CGFloat = mini ? max(1,height * 0.07) : 6
            let whites = range.filter { !Self.black($0) }
            let unit = width / CGFloat(whites.count)
            ZStack(alignment: .topLeading) {
                Rectangle().fill(wash([0x0d0907,0x3c2114,0x170e09]))
                ForEach(whites, id: \.self) { n in
                    let x = CGFloat(whites.firstIndex(of: n) ?? 0) * unit
                    key(n).frame(width: unit, height: height - rail).offset(x:x,y:rail)
                }
                ForEach(range.filter(Self.black), id: \.self) { n in
                    let x = CGFloat(whites.firstIndex(of: n+1) ?? 0) * unit
                    let adjust: CGFloat = [1,6].contains(n%12) ? -0.06 : ([3,10].contains(n%12) ? 0.06 : 0)
                    key(n).frame(width: unit * 0.63, height: (height-rail) * (mini ? (height < 16 ? 0.73:0.55):0.64))
                        .offset(x:x + (adjust - 0.315)*unit, y:rail)
                }
                Rectangle().fill(wash([0x481012,0xb93135,0x79161b])).frame(height:rail)
            }
        }
    }
    func key(_ n: Int) -> some View {
        let mark = KeyMark.resolve(n,tones:tones,picks:picks,graded:graded,mini:mini)
        return KeyPart(n: n, mini: mini, mark:mark, strike: strike)
            .contentShape(Rectangle()).onTapGesture { hit?(n) }
            .accessibilityLabel(Text(mark.label.isEmpty || mark == .wrong ? pitchNames[n%12] : mark.label))
            .accessibilityValue(Text(graded || mark == .selected ? mark.status : ""))
            .accessibilityAddTraits(hit == nil ? .isImage : .isButton)
            .accessibilityAction { hit?(n) }
    }
}

private struct KeyPart: View {
    let n: Int
    let mini: Bool
    let mark: KeyMark
    let strike: Strike
    @Environment(\.accessibilityReduceMotion) var reduced
    @State private var down = false
    var body: some View {
        KeyFace(black: Piano.black(n), mini: mini, mark:mark, depth: down && !reduced ? 1 : 0)
            .task(id: strike.id) {
                guard Date().timeIntervalSince(strike.started) < 0.95, !strike.notes.isEmpty else { return }
                if down { withAnimation(.easeOut(duration: 0.08)) { down = false } }
                guard !reduced, let delay = strike.delay(n, miniature: mini) else { return }
                do {
                    try await Task.sleep(for: .seconds(delay + (mini ? 0 : 0.025)))
                    withAnimation(.easeInOut(duration: 0.1)) { down = true }
                    try await Task.sleep(for: .seconds(0.2))
                    withAnimation(.easeOut(duration: 0.2)) { down = false }
                } catch { down = false }
            }
    }
}

private struct KeyFace: View, Animatable {
    let black: Bool
    let mini: Bool
    let mark: KeyMark
    var depth: CGFloat
    var animatableData: CGFloat {
        get { depth }
        set { depth = newValue }
    }
    var body: some View {
        GeometryReader { g in
            let h = g.size.height
            let w = g.size.width
            let travel: CGFloat = mini ? min(7, max(3,h * 0.21)) : (black ? 8 : 11)
            let front = min(h, max(1, h - travel - (mini ? 0 : 3)) + depth * travel)
            let radius: CGFloat = mini ? min(w*0.16,1.3) : 3
            let inset: CGFloat = mini ? 0.32 : 0.85
            let thickness = max(0, h-front)
            let top = max(1,front - (black ? min(0.15*h,mini ? 1:7) : 0))
            let dot = mini ? min(w * 0.68, black ? max(1.5,h*0.42) : max(1.6,h*0.205)) : min(28,w - 1)
            ZStack(alignment: .top) {
                RoundedRectangle(cornerRadius:radius)
                    .fill(black ? wash([0x15100e,0x332b26,0x080606]) : wash([0x83623c,0xd5b882,0x906e43]))
                    .frame(height:black ? front : h)
                RoundedRectangle(cornerRadius:radius)
                    .fill(black ? wash([0x100e0c,0x211f1a,0x534639,0x0a0907]) : wash([0x997c58,0xefe2be,0xfff8df,0xfff0ca]))
                    .frame(height:front)
                if black {
                    RoundedRectangle(cornerRadius:radius)
                        .fill(wash([0x080707,0x35342f,0x151516,0x080707,0x040303],across:true))
                        .overlay(alignment:.bottom) {
                            RoundedRectangle(cornerRadius:radius)
                                .strokeBorder(Color.white.opacity(0.23),lineWidth:mini ? 0.4:1)
                        }
                        .padding(.horizontal,mini ? 0.2:1.6).frame(height:top)
                } else {
                    RoundedRectangle(cornerRadius:radius)
                        .strokeBorder(.white.opacity(0.65),lineWidth:mini ? 0.3:1.4)
                        .frame(height:front)
                }
                Rectangle().fill(.black.opacity(depth*0.22)).frame(height:h)
                if mark != .plain {
                    ZStack {
                        Circle().fill(mini && black ? cream : mark.fill)
                        if mark == .selected { Circle().strokeBorder(ink,lineWidth:2) }
                        if !mini {
                            if case .missed = mark {
                                Circle().strokeBorder(paint(0xffcc5c),style:StrokeStyle(lineWidth:2.5,dash:[4,3]))
                            } else {
                                Circle().strokeBorder(brass,lineWidth:1.2)
                            }
                            if mark == .wrong {
                                Text("×").font(.system(size:17,weight:.bold)).foregroundStyle(cream)
                            } else if !mark.label.isEmpty {
                                NoteName(mark.label,size:black ? 11:13,design:.default)
                                    .fixedSize().scaleEffect(x:mark.label.count >= 3 ? 0.80:0.94,y:1)
                                    .foregroundStyle(cream)
                            }
                        }
                    }
                    .frame(width:dot,height:dot)
                    .offset(y:max(0,top-dot-(mini ? 0.2:4)))
                }
                if !mini && thickness > 1 {
                    Rectangle().fill(.black.opacity(0.38)).frame(height:1).offset(y:front)
                }
            }
            .padding(.horizontal,inset)
            .shadow(color:.black.opacity(black && !mini ? 0.55:0),radius:2,x:1,y:3)
        }
    }
}
