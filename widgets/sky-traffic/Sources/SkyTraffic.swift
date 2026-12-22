import DockMagicKit
import SwiftUI

struct SkyTraffic: DockWidget {
    let id = "sky-traffic"
    let name = "Sky Traffic"
    let symbol = "airplane"
    var tileWidth: TileWidth { .wide }
    var tileChrome: TileChrome { .fullBleed }
    var handlesGlyphTier: Bool { true }
    var popupSizing: PopupSizing {
        let size = CGSize(width:680,height:484)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    var refreshInterval: TimeInterval? { 60 }
    var previewStates: [PreviewState] { [.empty,.loading,.failed] }
    var previewExamples: [String] { ["Quiet","Follow","Logbook","Radius"] }
    func tile(_ c: TileContext) -> some View { SkyTrafficTile(c:c) }
    func popup(_ c: PopupContext) -> some View { SkyTrafficPopup(c:c) }
}

struct SkyTrafficTile: View {
    let c: TileContext
    @ObservedObject private var model = TrafficModel.shared
    var body: some View {
        TimelineView(.periodic(from:.now,by:60)) { _ in
            face(c.isPreview ? Face(c.previewState,c.previewExample) : Face(model))
        }
        .dmRefresh { if !c.isPreview { await model.refresh(open:c.isPopupOpen || model.popupOpen) } }
    }
    private func face(_ f: Face) -> some View {
        let w = c.size.width, h = c.size.height
        let bezel = RoundedRectangle(cornerRadius:min(w,h)*0.22,style:.continuous)
        let count = f.book.report?.planes.count
        let value = count.map(String.init) ?? ""
        let label = f.setup ? "Town" : f.loading ? "Scan" : f.book.retryAfter > 0 ? "Limit" : "Retry"
        let tiny = w < 45 || h < 28
        let room = w >= 88 && h >= 43
        let stacked = h > w*0.76 && w >= 48
        let digits = max(1, Double(value.count))
        let base = count == nil ? (room ? 49.0 : 28.0) : (room ? 43.0 : 16.0)
        let column = tiny ? min(w-8,max(12,digits*7.4)) : min(w-9,max(base, min(w*0.55,max(digits*8,h*0.31*digits))))
        let dial = stacked ? min(w-10,h*0.52) : min(h-8,w-column-9)
        let numberSize = min(stacked ? h*0.31 : h*0.46, (stacked ? w-22 : column) / (digits*0.67))
        let staleIcon = f.old && (tiny || dial < 10 || h < 33)
        return ZStack {
            bezel.fill(LinearGradient(colors:[Color(red:0.19,green:0.132,blue:0.063),.panel],
                                      startPoint:.topLeading,endPoint:.bottomTrailing))
            bezel.fill(Color.phosphor.opacity(c.isPressed ? 0.26 : c.isPopupOpen ? 0.15 : c.isHovered ? 0.09 : 0))
            bezel.strokeBorder(Color.phosphor.opacity(c.isPopupOpen ? 1 : c.isHovered ? 0.85 : 0.35),
                               lineWidth:c.isPopupOpen ? 2 : 1)
            let layout = stacked ? AnyLayout(VStackLayout(spacing:0)) : AnyLayout(HStackLayout(spacing:1))
            layout {
                if staleIcon && w-column >= 18 && count != nil {
                    Image(systemName:"clock").font(.system(size:10)).foregroundStyle(Color.phosphor)
                } else if dial >= 9 {
                    ZStack {
                        Dial(big:false)
                        DMAnimation(c,fps:10) { t in
                            Echoes(face:f,big:false,seconds:c.isPreview ? 0 : t)
                        }
                    }.frame(width:dial,height:dial)
                }
                let info = stacked && f.old ? AnyLayout(HStackLayout(spacing:3)) : AnyLayout(VStackLayout(spacing:0))
                info {
                    if let count {
                        Text(value).font(.system(size:max(11,numberSize),weight:.bold,design:.rounded)).monospacedDigit()
                            .foregroundStyle(f.old ? Color.subdued : .bright)
                        if room && !stacked {
                            Text(f.old ? (f.book.retryAfter > 0 ? "Limit" : "Saved") : count == 1 ? "Plane" : "Planes")
                                .font(.system(size:min(12,h*0.21),weight:.medium))
                        } else if f.old && !staleIcon {
                            Image(systemName:"clock").font(.system(size:10)).accessibilityLabel("Saved report")
                        }
                    } else if tiny || (!stacked && column < 27) {
                        Image(systemName:f.setup ? "mappin.and.ellipse" : f.loading ? "antenna.radiowaves.left.and.right" : "exclamationmark.triangle")
                            .font(.system(size:max(11,min(16,h*0.43)),weight:.semibold))
                    } else {
                        if room && !stacked {
                            Image(systemName:f.setup ? "mappin.and.ellipse" : f.loading ? "antenna.radiowaves.left.and.right" : "exclamationmark.triangle")
                                .font(.system(size:min(20,h*0.33),weight:.semibold))
                        }
                        Text(f.setup && (room || stacked) ? "Set town" : label)
                            .font(.system(size:room || stacked ? 11 : 10,weight:.semibold))
                    }
                }.foregroundStyle(Color.phosphor).lineLimit(1).frame(width:stacked ? w-8 : column)
            }
        }
        .frame(width:w,height:h)
        .scaleEffect(c.isPressed ? 0.94 : 1)
        .tileValue(count.map { "\($0) aircraft" + (f.old ? ", saved report" : "") } ?? label)
    }
}

