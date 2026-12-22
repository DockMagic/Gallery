import DockMagicKit
import SwiftUI

struct JsonFolder: DockWidget {
    let id = "json-folder"
    let name = "JSON Folder"
    let symbol = "curlybraces"
    var tileWidth: TileWidth { .wide }
    var tileChrome: TileChrome { .fullBleed }
    var handlesGlyphTier: Bool { true }
    var popupSizing: PopupSizing {
        PopupSizing(preferred: CGSize(width: 654, height: 554),
                    min: CGSize(width: 568, height: 428), max: CGSize(width: 720, height: 700))
    }
    var previewStates: [PreviewState] { [.empty, .loading, .failed] }
    var previewExamples: [String] { ["History", "Search"] }
    func tile(_ c: TileContext) -> some View {
        FolderTile(c: c, model: c.isPreview ? example(c.previewState) : .shared)
    }
    func popup(_ c: PopupContext) -> some View {
        FolderPopup(c: c, model: c.isPreview ? example(c.previewState) : .shared)
    }
    func example(_ state: PreviewState?) -> FolderModel {
        FolderModel(example: state == .empty ? "empty" : state == .loading ? "loading" : state == .failed ? "broken" : "valid")
    }
}

enum Ink {
    static let paper = Color(red: 0.015, green: 0.43, blue: 0.62)
    static let deep = Color(red: 0.01, green: 0.235, blue: 0.385)
    static let panel = Color(red: 0.01, green: 0.295, blue: 0.46)
    static let faint = Color(red: 0.72, green: 0.91, blue: 1)
    static let mint = Color(red: 0.59, green: 1, blue: 0.84)
    static let gold = Color(red: 1, green: 0.88, blue: 0.52)
    static let coral = Color(red: 1, green: 0.75, blue: 0.69)
    static let line = Color.white.opacity(0.35)
    static func mono(_ size: CGFloat, _ weight: Font.Weight = .semibold) -> Font {
        .system(size: size, weight: weight, design: .monospaced)
    }
}

// Two separate brace strokes leave a clear central aperture for the state symbol.
struct Braces: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        for flip in [false, true] {
            func pt(_ x: CGFloat,_ y: CGFloat) -> CGPoint {
                CGPoint(x: r.width * (flip ? 1-x : x), y: r.height*y)
            }
            p.move(to: pt(0.24,0))
            p.addCurve(to: pt(0,0.5), control1: pt(-0.02,0), control2: pt(0.24,0.42))
            p.addCurve(to: pt(0.24,1), control1: pt(0.24,0.58), control2: pt(-0.02,1))
        }
        return p
    }
}

struct Seal: View {
    var icon: String
    var tint: Color
    var size: CGFloat
    var body: some View {
        ZStack {
            Braces().stroke(.white, style: StrokeStyle(lineWidth: max(1.5,size*0.085),lineCap: .round,lineJoin: .round))
            Image(systemName: icon).font(.system(size: max(10,size*0.44),weight:.heavy)).foregroundStyle(tint)
        }.frame(width:size*1.14,height:size)
    }
}

struct FolderTile: View {
    let c: TileContext
    @ObservedObject var model: FolderModel
    @Environment(\.accessibilityReduceMotion) var reduce
    var body: some View {
        let w = c.size.width, h = c.size.height
        let issue = model.document.issue
        let valid = model.document.valid
        let keys = model.document.keys
        let hasContent = valid || issue != nil
        let glyph = w < 48 || (w < 56 && (issue?.line ?? 0) >= 1000000) || h < 30 || (!hasContent && w < 58)
        let roomy = w >= 93 && h >= 52 && (valid || !hasContent)
        let status = !model.ready ? "Loading" : valid ? "Valid" : issue != nil ? (issue!.limit ? "Limit" : "Broken") : "Paste"
        let icon = !model.ready ? "clock" : valid ? "checkmark" : issue != nil ? "xmark" : "arrow.down"
        let tint = valid ? Ink.mint : issue != nil ? Ink.coral : .white
        let number = valid ? keys : issue?.line ?? 0
        let label = valid ? (keys == 1 ? "key" : "keys") : "Line"
        let hasNumber = valid || issue?.limit == false
        let shape = RoundedRectangle(cornerRadius: min(w,h)*0.2, style: .continuous)
        let size = glyph ? min(w*0.6,h*0.66) : min(w*(w < 56 ? 0.268 : !model.ready ? 0.25 : 0.29),h*0.54)
        let gap: CGFloat = w < 63 ? 3 : w*0.075
        let digits = CGFloat(String(number).count)
        let available = w - size*1.14 - gap - 10
        let numberSize = min(h*0.43,available/(digits*0.63))
        let condensed = hasNumber && numberSize < 12
        let unitSize = max(10,min(h*0.205,16))
        HStack(spacing:gap) {
            if !condensed || glyph {
                Seal(icon:icon,tint:tint,size:size)
            }
            if !glyph {
                if hasNumber {
                    VStack(spacing: h < 38 ? -2 : 0) {
                        if !valid && !condensed {
                            Text("Line").font(.system(size:unitSize,weight:.semibold)).foregroundStyle(tint)
                        }
                        Text(String(number)).font(Ink.mono(condensed ? max(10,min(h*0.44,(w-9)/(digits*0.63))) : numberSize,.bold))
                        if condensed {
                            HStack(spacing:3) {
                                Image(systemName:icon).foregroundStyle(tint)
                                Text(label)
                            }.font(.system(size:10,weight:.semibold))
                        } else if valid {
                            Text(label).font(.system(size:unitSize,weight:.semibold))
                        }
                    }.fixedSize()
                } else if model.ready && issue == nil {
                    VStack(spacing:h < 38 ? -2 : 0) {
                        Text("Paste").font(.system(size:max(10,min(17,w*0.143)),weight:.semibold))
                        Text("JSON").font(Ink.mono(max(11,min(26,w*0.184)),.bold))
                    }.fixedSize()
                } else if w >= 80 {
                    Text(status).font(.system(size:max(10,min(18,w*0.115)),weight:.bold))
                }
            }
        }
        .foregroundStyle(.white)
        .frame(width:w,height:h)
        .background {
            shape.fill(LinearGradient(colors:[Ink.paper,Ink.deep],startPoint:.topLeading,endPoint:.bottomTrailing))
            shape.fill(.white.opacity(c.isPressed ? 0 : c.isHovered ? 0.2 : c.isPopupOpen ? 0.10 : 0))
            if roomy && !condensed {
                HStack(spacing:0) {
                    ForEach(0..<5,id:\.self) { i in
                        Rectangle().fill(Ink.faint.opacity(0.85)).frame(width:1,height:i%2 == 0 ? 4 : 2)
                            .frame(width:5,height:4,alignment:.top)
                    }
                }.frame(maxHeight:.infinity,alignment:.top).padding(.top,2)
            }
            shape.strokeBorder(c.isPopupOpen ? Ink.mint : .white.opacity(c.isHovered ? 1 : 0.65),lineWidth:c.isPopupOpen ? 2.5 : 1)
        }
        .scaleEffect(c.isPressed ? 0.91 : 0.98)
        .animation(reduce ? nil : .easeOut(duration:0.16),value:c.isPressed)
        .animation(reduce ? nil : .easeOut(duration:0.2),value:c.isHovered)
        .tileValue(hasNumber ? "\(status), \(number) \(label)" : status)
        .task { if !c.isPreview { await model.load() } }
    }
}
