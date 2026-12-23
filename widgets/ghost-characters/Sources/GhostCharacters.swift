import Combine
import DockMagicKit
import SwiftUI

struct GhostCharacters: DockWidget {
    let id = "ghost-characters"
    let name = "Ghost Characters"
    let symbol = "text.magnifyingglass"
    var tileWidth: TileWidth { .wide }
    var handlesGlyphTier: Bool { true }
    var popupSizing: PopupSizing {
        let base = CGSize(width: 580, height: 544)
        return PopupSizing(preferred: base, min: base, max: CGSize(width: 720, height: 700))
    }
    var previewStates: [PreviewState] { [.empty, .loading, .failed] }
    var previewExamples: [String] { ["Clean", "Review fixes", "Large count", "UV sweep"] }
    func tile(_ c: TileContext) -> some View {
        GhostTile(c: c, model: c.isPreview ? GhostModel.preview(c.previewState, c.previewExample) : .shared)
    }
    func popup(_ c: PopupContext) -> some View {
        GhostPopup(c: c, model: c.isPreview ? GhostModel.preview(c.previewState, c.previewExample) : .shared)
    }
}

final class GhostModel: ObservableObject {
    enum Phase { case loading, ready, failed }
    static let shared = GhostModel()
    private let key = "ghost-characters.current"
    @Published private(set) var phase = Phase.loading
    @Published private(set) var draft = GhostDraft.empty
    @Published private(set) var scan: Blacklight?
    @Published var selection = 0
    @Published var onlyGhosts = false
    @Published var reviewing = false
    var skipped: Set<Int> {
        get { draft.skipped }
        set { draft.skipped = newValue }
    }
    @Published var copyMessage = ""
    @Published var tooLong = false
    @Published var writeError = false
    @Published var temporary = false
    private var saving = false
    private var pending: GhostDraft?
    private var started = false
    private var revision = UUID()

    static func preview(_ state: PreviewState?, _ example: String?) -> GhostModel {
        let m = GhostModel()
        if state == .loading { return m }
        if state == .failed { m.phase = .failed; return m }
        var sample = "EDGE\u{200B}_H\u{39F}ST=“west\u{a0}1”\n"
        if example == "Clean" { sample = "EDGE_HOST=\"west 1\"" }
        if example == "Large count" { sample = "ROUTES=" + String(repeating: "a\u{A0}b\n", count: 5234) }
        m.set(GhostDraft(text: state == .empty ? "" : sample, checked: nil))
        m.reviewing = example == "Review fixes"
        return m
    }

    @MainActor func start() {
        guard !started else { return }
        started = true
        restore()
    }
    @MainActor func restore() {
        phase = .loading
        Task {
            do { set(try GhostDraft.read(await DM.storageGet(key))) }
            catch { phase = .failed }
        }
    }
    func sessionOnly() {
        temporary = true
        set(.empty)
    }
    private func set(_ new: GhostDraft) {
        let report = Blacklight(new.text)
        draft = new
        scan = report
        selection = report?.ghosts.first ?? 0
        onlyGhosts = false
        reviewing = false
        if !new.skipped.isEmpty { skipped = new.skipped.intersection(report?.ghosts ?? []) }
        tooLong = false
        resetCopy()
        phase = .ready
    }
    @MainActor func change(_ text: String) {
        guard phase == .ready else { return }
        guard text.utf8.count <= Blacklight.limit else { tooLong = true; return }
        set(text.isEmpty ? .empty : GhostDraft(text: text, checked: Date()))
        save()
    }
    // Coalesce changes while a write is in progress, never letting an old write finish last.
    @MainActor func save() {
        guard !temporary else { return }
        pending = draft
        guard !saving else { return }
        saving = true
        Task {
            while let next = pending {
                pending = nil
                do {
                    try await DM.storageSet(key, next.encode())
                    writeError = false
                } catch { writeError = true }
            }
            saving = false
        }
    }
    @MainActor func fixesChanged() {
        resetCopy()
        save()
    }
    func resetCopy() {
        revision = UUID()
        copyMessage = ""
    }
    @MainActor func copy(_ text: String) {
        resetCopy()
        let current = revision
        Task {
            do {
                try await DM.copy(text)
                if current == revision { copyMessage = "Copied" }
            } catch {
                if current == revision { copyMessage = "Copy failed. Try again." }
            }
        }
    }

    var status: String {
        if phase == .loading { return "Wait" }
        if phase == .failed { return "Retry" }
        if draft.text.isEmpty { return "Scan" }
        let n = scan?.ghosts.count ?? 0
        return n == 0 ? "Clean" : String(n)
    }
}

struct Spirit: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: 2, y: 10))
        p.addCurve(to: CGPoint(x: 22, y: 10), control1: CGPoint(x: 2, y: -3), control2: CGPoint(x: 22, y: -3))
        p.addLine(to: CGPoint(x: 23, y: 21))
        p.addQuadCurve(to: CGPoint(x: 20, y: 23), control: CGPoint(x: 23, y: 25))
        p.addQuadCurve(to: CGPoint(x: 15, y: 22), control: CGPoint(x: 17, y: 19))
        p.addQuadCurve(to: CGPoint(x: 9, y: 22), control: CGPoint(x: 12, y: 26))
        p.addQuadCurve(to: CGPoint(x: 4, y: 23), control: CGPoint(x: 7, y: 19))
        p.addQuadCurve(to: CGPoint(x: 1, y: 21), control: CGPoint(x: 1, y: 25))
        p.closeSubpath()
        for x in [6, 14] { p.addEllipse(in: CGRect(x: x, y: 8, width: 4, height: 6)) }
        return p.applying(CGAffineTransform(scaleX: rect.width / 24, y: rect.height / 24))
    }
}

struct GhostIcon: View {
    @Environment(\.dmTheme) var t
    let size: CGFloat
    var body: some View {
        Spirit().fill(LinearGradient(colors: [t.hue(.violet, .text), t.hue(.violet, .mark)],
                                     startPoint: .top, endPoint: .bottom), style: FillStyle(eoFill: true))
            .frame(width: size, height: size)
            .shadow(color: t.hue(.violet, .mark).opacity(0.48), radius: size * 0.24)
            .accessibilityHidden(true)
    }
}

struct GhostTile: View {
    let c: TileContext
    @ObservedObject var model: GhostModel
    @Environment(\.dmTheme) var t
    var body: some View {
        let w = c.size.width, h = c.size.height
        let count = model.scan?.ghosts.count ?? 0
        let full = c.tier == .full
        let unit = count == 1 ? "ghost" : "ghosts"
        let hasIcon = (w >= 69 && (count < 100 || w > 110)) ||
            (c.tier == .compact && count > 0 && count < 100 && h < 36)
        let small = (w < 44 && (count == 0 || count > 99)) || count >= 1000
        let floor: CGFloat = full ? 17 : c.tier == .compact ? 13 : 11
        let fontSize = max(floor, min(h * (count > 0 ? 0.50 : 0.40), w * (count > 0 && count < 100 ? 0.46 : 0.32)))
        let color = model.status == "Clean" ? t.positive : model.phase == .failed ? t.warning : t.primaryText
        HStack(spacing: full ? 6 : 3) {
            if hasIcon {
                GhostIcon(size: min(w * 0.26, h * (full ? 0.53 : 0.40)))
            }
            VStack(spacing: 0) {
                Text(verbatim: model.status)
                    .font(.system(size: fontSize, weight: .bold, design: small ? .default : .rounded))
                    .fontWidth(small ? .compressed : .condensed).monospacedDigit()
                    .tracking(w < 32 ? -0.25 : 0)
                    .minimumScaleFactor(min(1, (w < 32 ? 10 : floor) / fontSize))
                    .foregroundStyle(color)
                if count > 0 && (full || h >= 39) {
                    Text(unit).font(.system(size: max(11, h * 0.19), weight: .semibold))
                        .foregroundStyle(t.hue(.violet, .text))
                }
            }
        }
        .lineLimit(1)
        .tileValue(count > 0 ? (model.scan?.ghostCountLabel ?? model.status) : model.status)
        .onAppear { if !c.isPreview { model.start() } }
    }
}
