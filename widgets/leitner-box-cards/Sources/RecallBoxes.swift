import DockMagicKit
import SwiftUI

struct RecallBoxes: DockWidget {
    let id = "recall-boxes"
    let name = "Recall Boxes"
    let symbol = "rectangle.stack.fill"
    var tileWidth: TileWidth { .wide }
    var tileChrome: TileChrome { .fullBleed }
    var handlesGlyphTier: Bool { true }
    var popupSizing: PopupSizing {
        PopupSizing(preferred: CGSize(width:680,height:600), min: CGSize(width:620,height:540), max: CGSize(width:720,height:680))
    }
    var previewStates: [PreviewState] { [.empty,.loading,.failed] }
    var previewExamples: [String] { ["Answer","Cards","Paste","Progress","One card","Caught up"] }
    func tile(_ c: TileContext) -> some View { RecallBoxesTile(c:c) }
    func popup(_ c: PopupContext) -> some View { RecallBoxesPopup(c:c) }
}

struct RecallBoxesTile: View {
    let c: TileContext
    @ObservedObject var library = Library.shared
    var body: some View {
        let failed = c.isPreview ? c.previewState == .failed : library.loadError
        let loading = c.isPreview ? c.previewState == .loading : !library.ready && !failed
        let count = c.isPreview ? (c.previewState == .empty || c.previewExample == "Caught up" ? 0 : 12) : library.catalog.total(library.day)
        DueFace(w:c.size.width,h:c.size.height,glyph:c.tier == .glyph,failed:failed,loading:loading,count:count)
            .overlay(RoundedRectangle(cornerRadius:min(10,c.size.height*0.16)).strokeBorder(c.isPopupOpen ? Color(0x74ECC1) : c.isHovered ? cream : gold.opacity(0.6),lineWidth:c.isPopupOpen || c.isHovered ? 2 : 1))
            .brightness(c.isPressed ? -0.18 : c.isHovered ? 0.07 : 0)
            .scaleEffect(c.isPressed ? 0.94 : 1)
            .tileValue(failed ? "Unable to read cards" : loading ? "Loading cards" : "\(count) due today")
    }
}

struct DueFace: View {
    let w: CGFloat
    let h: CGFloat
    let glyph: Bool
    let failed: Bool
    let loading: Bool
    let count: Int
    var body: some View {
        let lamp = w >= 78 && w >= h*1.63 && h >= 44 && (count < 10000 || w > 114)
        let label = h >= 40 && w >= 42 && !glyph
        let pad: CGFloat = h < 46 ? 2 : min(7,h*0.095)
        let thick: CGFloat = h >= 49 ? 3 : 1.5
        let area = w - 2*(pad+thick) - (lamp ? w*0.4 : 0)
        let inline = !label && !glyph && area >= (count < 100 ? 38 : 49) && count <= 999
        let value = count > 9999 && area < 35 ? "999+" : String(count)
        let typeSize = min(h*(label ? (h < 49 ? 0.38 : 0.42) : 0.57),(area - (inline ? 24 : 3))/(CGFloat(value.count)*0.71))
        let face = RoundedRectangle(cornerRadius:min(10,h*0.16))
        HStack(spacing:0) {
            if lamp {
                Lamp().padding(.trailing,3).frame(width:w*0.4)
            }
            Plate(thickness:thick) {
                VStack(spacing:0) {
                    if failed || loading {
                        if area >= 52 && h >= 32 {
                            Text(failed ? "Retry" : "Loading").font(.system(size:11,weight:.bold))
                        } else {
                            Image(systemName:failed ? "exclamationmark.triangle.fill" : "hourglass")
                                .font(.system(size:min(area*0.52,h*0.49),weight:.semibold))
                        }
                    } else {
                        HStack(spacing:2) {
                            Text(value).font(.system(size:max(label ? 13 : 10.5,typeSize),weight:.bold,design:.serif))
                                .monospacedDigit().lineLimit(1)
                            if inline {
                                Text("Due").font(.system(size:10,weight:.bold)).foregroundStyle(forest).fixedSize()
                            }
                        }
                        if label {
                            Text(area >= 72 ? "Due today" : "Due")
                                .font(.system(size:max(10,min(13,h*0.186)),weight:.bold))
                                .foregroundStyle(forest)
                        }
                    }
                }
                .frame(width:area,height:h-2*(pad+thick))
            }
        }
        .frame(width:w,height:h)
        .background(Oak())
        .clipShape(face)
    }
}

