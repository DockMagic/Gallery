import DockMagicKit
import SwiftUI
import Combine
import AppKit

struct MirrorScope: DockWidget {
    let id = "mirror-scope"
    let name = "Mirror Scope"
    let symbol = "camera.filters"
    var tileChrome: TileChrome { .fullBleed }
    var handlesGlyphTier: Bool { true }
    var previewStates: [PreviewState] { [.empty,.loading,.failed] }
    var previewExamples: [String] { ["Pressed petals","Beads"] }
    var popupSizing: PopupSizing {
        let s = CGSize(width: 432,height: 632)
        return PopupSizing(preferred:s,min:s,max:s)
    }
    func tile(_ c: TileContext) -> some View { ScopeTile(c:c) }
    func popup(_ c: PopupContext) -> some View { Workshop(c:c) }
}

enum Filling: String, Codable, CaseIterable { case glass = "Glass", petals = "Pressed petals", beads = "Beads" }
struct Pattern: Codable, Equatable {
    var mirrors = 6
    var filling = Filling.glass
    var angle = 0.0
    var colors = [Int]()
    var draft = [0.94,0.78,1.0]
    static func read(_ string:String) throws -> Pattern {
        guard let obj = try JSONSerialization.jsonObject(with:Data(string.utf8)) as? [String:Any],
              obj.keys.contains(where:{["angle","mirrors","colors","filling","draft"].contains($0)}) else { throw CocoaError(.fileReadCorruptFile) }
        var p = Pattern()
        if obj["mirrors"] as? Int == 8 { p.mirrors = 8 }
        p.filling = Filling(rawValue:obj["filling"] as? String ?? "") ?? .glass
        if let a = obj["angle"] as? Double, a.isFinite { p.angle = a.truncatingRemainder(dividingBy:2 * .pi) }
        for x in obj["colors"] as? [Int] ?? [] { p.add(x) }
        if let d = obj["draft"] as? [Double], d.count == 3, d.allSatisfy({(0...1).contains($0)}) { p.draft = d }
        return p
    }
    func encoded() throws -> String { String(decoding:try JSONEncoder().encode(self),as:UTF8.self) }
    mutating func add(_ x:Int) {
        if colors.count < 8 && (0...0xffffff).contains(x) && !colors.contains(x) { colors.append(x) }
    }
    func slot(_ index:Int)->Int? {
        guard !colors.isEmpty, index >= 0, index % 3 != 1 else {return nil}
        return (index/3*2 + (index%3 == 2 ? 1:0)) % colors.count
    }
    var ink:Int {
        let c = NSColor(srgbRed:1,green:1,blue:1,alpha:1)
        let rgb = NSColor(hue:draft[0],saturation:draft[1],brightness:draft[2],alpha:1).usingColorSpace(.sRGB) ?? c
        func byte(_ x:CGFloat)->Int { Int((min(1,max(0,x))*255).rounded()) }
        return byte(rgb.redComponent)*65536 + byte(rgb.greenComponent)*256 + byte(rgb.blueComponent)
    }
    static func step(_ delta:CGSize)->Double {
        let v = abs(delta.height) >= abs(delta.width) ? delta.height : delta.width
        guard v.isFinite, v != 0 else { return 0 }
        return (v < 0 ? -1 : 1)*min(0.38,max(0.055,abs(v)*0.085))
    }
    static func sample(_ example:String?,empty:Bool)->Pattern {
        var p = Pattern()
        p.filling = Filling(rawValue:example ?? "") ?? .glass
        if example != nil { p.mirrors = 8; p.angle = 0.43 }
        if !empty { p.colors = [0xff537a,0xffb431,0x38ffdc] }
        return p
    }
}

@MainActor final class ScopeModel:ObservableObject {
    static let shared = ScopeModel()
    @Published var pattern = Pattern()
    @Published var lift = 0.0
    @Published var ready = false
    @Published var warning = ""
    private var loading = false
    private var motion:Task<Void,Never>?
    private var target = 0.0
    private var writing = false
    private var pending:Pattern?
    func load() async {
        guard !ready && !loading else {return}
        loading = true
        defer {loading = false}
        do {
            if let raw = try await DM.storageGet("scope") { pattern = try Pattern.read(raw) }
            target = pattern.angle
            warning = ""
            ready = true
        } catch { warning = "Couldn’t read your scope" }
    }
    func change(_ edit:(inout Pattern)->Void) {
        guard ready else {return}
        edit(&pattern)
        save()
    }
    func save() {
        var snapshot = pattern
        snapshot.angle = target.truncatingRemainder(dividingBy:2 * .pi)
        pending = snapshot
        guard !writing else {return}
        writing = true
        Task {
            while let next = pending {
                pending = nil
                do { try await DM.storageSet("scope",next.encoded()); warning = "" }
                catch { warning = "Changes aren’t saved" }
            }
            writing = false
        }
    }
    func turn(_ step:Double,reduce:Bool) {
        guard ready, step.isFinite, step != 0 else {return}
        motion?.cancel()
        let start = pattern.angle, height = lift
        target = start + min(1,max(-1,target-start+step))
        save()
        if reduce { pattern.angle = target; lift = 0; return }
        motion = Task {
            for frame in 1...13 {
                guard !Task.isCancelled else {return}
                let t = Double(frame)/13
                pattern.angle = start + (target-start)*(1-pow(1-t,3))
                lift = frame == 13 ? 0 : min(1,height*(1-t)+sin(.pi*t)*pow(1-t,0.65))
                if frame < 13 { try? await Task.sleep(for:.milliseconds(33)) }
            }
        }
    }
}

extension Color {
    init(_ hex:Int) { self.init(.sRGB,red:Double(hex>>16 & 255)/255,green:Double(hex>>8 & 255)/255,blue:Double(hex & 255)/255) }
}
let brass = Color(0xffda91)
let night = Color(0x08232c)

struct ScopeTile:View {
    let c:TileContext
    @ObservedObject var m = ScopeModel.shared
    @Environment(\.accessibilityReduceMotion) var reduce
    var body:some View {
        let p = c.isPreview ? Pattern.sample(c.previewExample,empty:c.previewState == .empty) : m.pattern
        let size = min(c.size.width,c.size.height)
        Eye(p:p,lift:m.lift)
            .frame(width:size,height:size)
            .overlay(Circle().strokeBorder(c.isPopupOpen ? Color(0x68ffe2) : .white,lineWidth:c.isPopupOpen ? 2:1.3).opacity(c.isHovered || c.isPopupOpen ? 1:0))
            .brightness(c.isPressed ? -0.22 : 0)
            .overlay(alignment:.bottomTrailing) {
                if c.isPreview ? c.previewState == .failed : !m.warning.isEmpty {
                    Image(systemName:"exclamationmark.circle.fill").font(.system(size:12)).foregroundStyle(brass,night)
                }
            }
            .tileValue("\(p.filling.rawValue), \(p.mirrors) mirrors. Scroll to turn.")
            .task { if !c.isPreview { await m.load() } }
            .onReceive(DM.tileScrolls) { e in
                if !c.isPreview && e.widget == "mirror-scope" { m.turn(Pattern.step(e.delta),reduce:reduce) }
            }
    }
}
