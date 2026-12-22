import Combine
import DockMagicKit
import SwiftUI

struct RealHourglass: DockWidget {
    let id = "real-hourglass"
    let name = "Real Hourglass"
    let symbol = "hourglass"
    var tileWidth: TileWidth { .wide }
    var tileChrome: TileChrome { .fullBleed }
    var handlesGlyphTier: Bool { true }
    var popupSizing: PopupSizing {
        let size = CGSize(width: 366, height: 488)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    var previewExamples: [String] { ["Ready","Paused","Finished"] }

    func tile(_ c: TileContext) -> some View {
        ClockFace(preview:c.isPreview, example:c.previewExample) { state, now in
            RealHourglassTile(c:c,state:state,now:now)
        }
    }
    func popup(_ c: PopupContext) -> some View {
        ClockFace(preview:c.isPreview, example:c.previewExample) { state, now in
            RealHourglassPopup(c:c,state:state,now:now)
        }
    }
}

struct ClockFace<Content: View>: View {
    let preview: Bool
    let example: String?
    @ViewBuilder let content: (HourglassState, Date) -> Content
    @ObservedObject private var model = HourglassModel.shared
    var body: some View {
        Group {
            if preview {
                content(.sample(example), HourglassState.sampleDate)
            } else if let end = model.state.deadline {
                TimelineView(.periodic(from:end.addingTimeInterval(-model.state.duration),by:1)) { tick in
                    content(model.state,Date.now)
                        .onChange(of:tick.date,initial:true) { _, date in
                            if let end = model.state.deadline, date.timeIntervalSince(end) >= 1 {
                                model.update { $0.settle(date) }
                            }
                        }
                }.id(end)
            } else {
                content(model.state,.now)
            }
        }.task { if !preview { await model.load() } }
    }
}

struct RealHourglassTile: View {
    let c: TileContext
    let state: HourglassState
    let now: Date
    var body: some View {
        let w = c.size.width, h = c.size.height
        let tiny = c.tier == .glyph
        let n = state.tileMinutes(now)
        let shape = RoundedRectangle(cornerRadius:h*0.22,style:.continuous)
        let flow = Flow(fraction:state.upper(now),sand:state.sand,deadline:state.deadline)
        let height = min(0.84*h,0.68*w)
        ZStack {
            Limestone()
            if c.isPopupOpen { Color(0xe5ae58).opacity(0.26) }
            if c.isHovered { Color.white.opacity(0.42) }
            HStack(spacing:w*0.035) {
                Glass(flow:flow,miniature:true)
                    .overlay {
                        if state.phase == .running {
                            DMAnimation(c, fps: 8) { _ in
                                FallingGrains(flow:flow,date:c.isPreview ? now : .now)
                            }
                        }
                    }
                    .frame(width:height*0.625,height:height)
                VStack(spacing:-h*0.04) {
                    Text(String(n))
                        .font(.system(size:min(w*0.33,h*0.52),weight:.semibold,design:.rounded))
                        .monospacedDigit()
                        .minimumScaleFactor(0.7)
                    if !tiny {
                        HStack(spacing:1) {
                            if state.phase == .paused && w > 72 { Image(systemName:"pause.fill").imageScale(.small) }
                            Text("min")
                        }.font(.system(size:max(10,h*0.20),weight:.semibold)).minimumScaleFactor(0.72)
                            .foregroundStyle(Color.walnut)
                    }
                }.frame(width:w*0.43)
            }.foregroundStyle(Color.umber)
        }
        .frame(width:w,height:h)
        .clipShape(shape)
        .overlay(shape.strokeBorder(c.isPopupOpen ? Color(0xb57b30) : .white.opacity(c.isHovered ? 1 : 0.52),lineWidth:c.isPopupOpen || c.isHovered ? 2 : 1))
        .scaleEffect(c.isPressed ? 0.90 : 1)
        .brightness(c.isPressed ? -0.11 : 0)
        .tileValue("\(n) \(n == 1 ? "minute" : "minutes") left")
    }
}
