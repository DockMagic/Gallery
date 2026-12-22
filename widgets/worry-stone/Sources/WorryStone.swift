import DockMagicKit
import SwiftUI

struct WorryStone: DockWidget {
    let id = "worry-stone"
    let name = "Worry Stone"
    let symbol = "oval.fill"
    var handlesGlyphTier: Bool { true }
    var tileChrome: TileChrome { .fullBleed }
    var popupSizing: PopupSizing {
        PopupSizing(preferred: CGSize(width: 438, height: 402),
                    min: CGSize(width: 384, height: 362), max: CGSize(width: 510, height: 460))
    }
    var previewStates: [PreviewState] { [.empty, .loading] }
    var previewExamples: [String] { ["Obsidian", "Rose quartz", "Warm"] }
    func tile(_ c: TileContext) -> some View { StoneTile(c: c) }
    func popup(_ c: PopupContext) -> some View { StonePopup(c: c) }
}

enum Mineral: String, CaseIterable {
    case jade = "Jade", obsidian = "Obsidian", rose = "Rose quartz"
    static func read(_ value: String?) -> Self { Self(rawValue: value ?? "") ?? .jade }
    var file: String {
        switch self {
        case .jade: "jade.png"
        case .obsidian: "obsidian.png"
        case .rose: "rose.png"
        }
    }
}

@MainActor final class SelectionModel: ObservableObject {
    static let shared = SelectionModel()
    @Published private(set) var stone = Mineral.jade
    private(set) var save: Task<Void, Never>?
    private var loaded = false
    private let read: () async throws -> String?
    private let write: (String) async throws -> Void

    init(read: @escaping () async throws -> String? = { try await DM.storageGet("worry-stone.mineral") },
         write: @escaping (String) async throws -> Void = { value in
             try await DM.storageSet("worry-stone.mineral", value)
         }) {
        self.read = read
        self.write = write
    }

    func load() async {
        guard !loaded else { return }
        do {
            let value = try await read()
            if !loaded { stone = Mineral.read(value) }
            loaded = true
        } catch {}
    }
    func choose(_ new: Mineral) {
        stone = new
        loaded = true
        let last = save
        save = Task { [write] in
            await last?.value
            try? await write(new.rawValue)
        }
    }
}

struct Pebble: View {
    let kind: Mineral
    let width: CGFloat
    var glint: CGPoint? = nil
    var body: some View {
        ZStack {
            (DMResources.image(kind.file) ?? Image(systemName: "oval.fill")).resizable()
            if let glint {
                RadialGradient(colors: [.white.opacity(0.69), .white.opacity(0.19), .clear],
                               center: UnitPoint(x: glint.x, y: glint.y),
                               startRadius: 0, endRadius: width * 0.27)
            }
        }
        .frame(width: width, height: width * 0.76)
        .clipShape(Ellipse())
        .shadow(color: .black.opacity(0.56), radius: width * 0.018, y: width * 0.023)
        .shadow(color: Color.brown.opacity(0.52), radius: width * 0.047, x: width * 0.024, y: width * 0.045)
    }
}

struct Linen: View {
    var body: some View {
        Color(red: 0.86, green: 0.79, blue: 0.69)
            .overlay { DMResources.image("linen.png")?.resizable() }
    }
}

struct StoneTile: View {
    let c: TileContext
    @ObservedObject var model = SelectionModel.shared
    var body: some View {
        let w = c.size.width
        let h = c.size.height
        let d = min(w, h)
        let kind = c.isPreview ? Mineral.read(c.previewExample) : model.stone
        let p = c.pointer ?? CGPoint(x: w/2, y: h/2)
        let light = CGPoint(x: 0.19 + 0.62 * p.x/w, y: 0.16 + 0.62 * p.y/h)
        let shape = RoundedRectangle(cornerRadius: d * 0.24, style: .continuous)
        ZStack {
            Linen()
            Pebble(kind: kind, width: min(w * 0.88, h * 0.975), glint: c.isHovered ? light : nil)
                .rotationEffect(.degrees(-19))
                .scaleEffect(c.isPressed ? 0.88 : 1)
                .offset(y: -d * 0.02)
        }
        .frame(width: w * 0.94, height: min(h * 0.92, w * 0.96))
        .clipShape(shape)
        .overlay { shape.strokeBorder(.white.opacity(c.isPopupOpen ? 0.97 : 0.36), lineWidth: c.isPopupOpen ? 2 : 0.7) }
        .frame(width: w, height: h)
        .tileValue(kind.rawValue)
        .task { if !c.isPreview { await model.load() } }
    }
}

struct Warmth {
    struct Touch {
        let point: CGPoint
        let time: Double
        func strength(_ now: Double) -> Double {
            let t = min(1, max(0, (now - time) / 6))
            return (1-t)*(1-t)*(1+2*t)
        }
    }
    var marks: [Touch] = []
    var previous: CGPoint?
    mutating func rub(_ point: CGPoint, at time: Double) {
        guard hypot(point.x-0.5, point.y-0.5) <= 0.5 else {
            previous = nil
            return
        }
        let start = previous ?? point
        let dx = point.x-start.x, dy = point.y-start.y
        let distance = hypot(dx,dy)
        if previous != nil && distance < 0.018 { return }
        previous = point
        let steps = max(1, Int(ceil(distance / 0.035)))
        marks.removeAll { $0.strength(time) == 0 }
        for i in 1...steps {
            let t = Double(i)/Double(steps)
            marks.append(Touch(point: CGPoint(x: start.x+dx*t, y: start.y+dy*t), time: time))
        }
        marks = Array(marks.suffix(160))
    }
}

struct HeatLayer: View {
    let marks: [Warmth.Touch]
    let now: Double
    var body: some View {
        Canvas { context, size in
            let r = size.width * 0.155
            for mark in marks {
                let alpha = mark.strength(now)
                if alpha <= 0 { continue }
                let center = CGPoint(x: mark.point.x * size.width, y: mark.point.y * size.height)
                let bounds = CGRect(x: center.x-r, y: center.y-r, width: r*2, height: r*2)
                let gradient = Gradient(colors: [Color(red: 1, green: 0.78, blue: 0.36).opacity(0.21*alpha),
                                                Color.orange.opacity(0.095*alpha), .clear])
                context.fill(Path(ellipseIn: bounds), with: .radialGradient(gradient, center: center, startRadius: 0, endRadius: r))
            }
        }
        .opacity(0.77)
        .clipShape(Ellipse())
    }
}

struct StonePopup: View {
    let c: PopupContext
    @ObservedObject var model = SelectionModel.shared
    @State private var warmth = Warmth()
    let ink = Color(red: 0.21, green: 0.17, blue: 0.13)
    var kind: Mineral { c.isPreview ? Mineral.read(c.previewExample) : model.stone }
    var now: Double { ProcessInfo.processInfo.systemUptime }

    func field(_ width: CGFloat) -> some View {
        Pebble(kind: kind, width: width)
            .overlay {
                if c.isPreview && c.previewExample == "Warm" {
                    HeatLayer(marks: (0...25).map { i in
                        let x = Double(i)/42 + 0.18
                        return .init(point: CGPoint(x: x, y: 0.52+0.13*sin(x*7)), time: 0)
                    }, now: 0)
                } else if !warmth.marks.isEmpty {
                    DMAnimation(c, fps: 20) { _ in
                        HeatLayer(marks: warmth.marks, now: now)
                    }
                }
            }
            .contentShape(Rectangle())
            .onContinuousHover { phase in
                switch phase {
                case .active(let p):
                    warmth.rub(CGPoint(x: p.x/width, y: p.y/(width*0.76)), at: now)
                case .ended: warmth.previous = nil
                }
            }
            .task(id: warmth.marks.last?.time) {
                guard !warmth.marks.isEmpty else { return }
                do { try await Task.sleep(for: .seconds(6)) } catch { return }
                warmth = Warmth()
            }
            .rotationEffect(.degrees(-10))
            .accessibilityLabel(kind.rawValue + " worry stone")
    }

    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size
            let width = min(size.width * 0.84, (size.height-132)/0.80)
            VStack(spacing: 0) {
                Text("Worry Stone").font(.system(size: 23, weight: .medium, design: .serif))
                    .foregroundStyle(ink).padding(.top, 17)
                field(width).frame(maxWidth: .infinity, maxHeight: .infinity)
                HStack(spacing: 3) {
                    ForEach(Mineral.allCases, id: \.self) { mineral in
                        let active = kind == mineral
                        Button {
                            if !active {
                                warmth = Warmth()
                                model.choose(mineral)
                            }
                        } label: {
                            HStack(spacing: 7) {
                                Pebble(kind: mineral, width: 21).rotationEffect(.degrees(-15))
                                Text(mineral.rawValue).font(.system(size: 13, weight: .medium))
                            }
                            .foregroundStyle(active ? Color.white : ink)
                            .padding(.horizontal, 12).frame(height: 36)
                            .background(active ? ink : .clear, in: Capsule())
                            .contentShape(Capsule())
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(active ? .isSelected : [])
                    }
                }
                .padding(4).background(Color(red: 0.98, green: 0.95, blue: 0.89), in: Capsule())
                .shadow(color: ink.opacity(0.2), radius: 4, y: 2)
                .padding(.bottom, 17)
            }
            .frame(width: size.width, height: size.height)
            .background { Linen() }
            .task { if !c.isPreview { await model.load() } }
        }
    }
}
