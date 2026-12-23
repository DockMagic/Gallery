import SwiftUI
import DockMagicKit

struct LiftTile: View {
    let c: TileContext
    @ObservedObject private var desk = Desk.shared
    @Environment(\.accessibilityReduceMotion) var reduce
    var body: some View {
        let r = c.isPreview ? Round.preview(c.previewState,c.previewExample) : desk.round
        Group {
            if r.trip != nil && !reduce && c.dockVisible {
                DMAnimation(c, fps: 30) { _ in face(r,r.position) }
            } else {
                face(r,Position(floor:Double(r.stop?.floor ?? 1),closed:c.previewExample == "Closed doors" || r.showingResult || !r.hasDial ? 1 : 0))
            }
        }
        .tileValue("Lift Rounds, " + r.caption)
        .onAppear { if !c.isPreview { desk.sync() } }
        .onChange(of:c.dockVisible) { _,v in if v && !c.isPreview { desk.sync() } }
    }

    func face(_ r: Round,_ pose: Position) -> some View {
        let w = c.size.width, h = c.size.height
        let wide = w > h*2
        let done = r.hasDial && r.showingResult
        let distance = r.stop?.distance ?? 0
        let shape = RoundedRectangle(cornerRadius: min(h*0.2,14), style:.continuous)
        let rim = c.isPressed ? coral : c.isPopupOpen ? mint : c.isHovered ? cream : gold
        let label = w < 115 && r.mode == .loading ? "Wait" : w < 115 && r.mode == .unsaved ? "Error" : r.caption
        let status = done ? "Done" : r.hasDial ? "Floor \(Int(pose.floor.rounded()))" : label
        return ZStack {
            shape.fill(LinearGradient(colors: [c.isHovered ? Color(0x27736c) : Color(0x154b49), ink], startPoint:.top,endPoint:.bottom))
            shape.strokeBorder(metal,lineWidth: h > 50 ? 2 : 1)
            shape.strokeBorder(rim.opacity(c.isHovered || c.isPressed || c.isPopupOpen ? 1:0.12),lineWidth: 2)
            if wide {
                HStack(spacing:w*0.023) {
                    Indicator(floor:r.hasDial ? pose.floor : nil, glow:pose.glow).frame(width:w*0.41,height:h*0.85)
                    if done {
                        VStack(spacing:0) {
                            Text("Done").font(.system(size:max(10,h*0.22),weight:.bold,design:.serif)).foregroundStyle(mint)
                            Text("\(distance) floors")
                                .font(.system(size:max(10,h*0.23),weight:.bold,design:w < 135 ? .default : .serif))
                                .fontWidth(w < 135 ? .compressed : .standard)
                                .lineLimit(1).minimumScaleFactor(0.85).foregroundStyle(cream)
                        }.frame(width:w*0.345)
                    } else {
                        VStack(spacing:0) {
                            if h >= 38 {
                                Text(w > 227 ? "LIFT ROUNDS" : "LIFT").font(.system(size:max(10,h*0.148),weight:.bold,design:.serif))
                                    .tracking(h*0.008).foregroundStyle(gold)
                            }
                            Text(status).font(.system(size:r.hasDial ? max(12,h*0.34) : max(10,min(h*0.26,17)),weight:.bold,design:.serif))
                                .foregroundStyle(cream).monospacedDigit()
                        }.frame(width:w*0.345)
                    }
                    if r.hasDial {
                        Shaft(pose:pose,bags:r.stop?.load(r.hotel) ?? 0).frame(width:w*0.13,height:h*0.78)
                    } else {
                        Car(closed:1).frame(width:w*0.13,height:h*0.6)
                    }
                }
            } else {
                let small = w < 46
                let textSize = small ? 10.5 : r.hasDial ? max(12,h*0.29) : max(10,min(15,h*0.26))
                VStack(spacing:0) {
                    HStack(spacing:w*0.04) {
                        Indicator(floor:r.hasDial ? pose.floor : nil, glow:pose.glow)
                            .frame(width:w*(h >= 43 ? 0.61 : 0.9),height:h*(small ? 0.43 : 0.54))
                        if h >= 43 {
                            if r.hasDial {
                                Shaft(pose:pose).frame(width:w*0.22,height:h*0.5)
                            } else {
                                Car(closed:1).frame(width:w*0.22,height:h*0.39)
                            }
                        }
                    }
                    if done && w >= 65 {
                        HStack(spacing:3) {
                            Image(systemName:"checkmark").foregroundStyle(mint)
                            Text("\(distance) floors").foregroundStyle(cream)
                        }
                        .font(.system(size:max(12,h*0.20),weight:.bold,design:.serif))
                        .minimumScaleFactor(0.85).frame(width:w-8,height:textSize*1.18)
                    } else {
                        Text(status).font(.system(size:textSize,weight:.bold,design:w < 56 ? .default : .serif))
                            .fontWidth(small ? .compressed : .standard).foregroundStyle(cream)
                            .monospacedDigit().minimumScaleFactor(0.85)
                            .frame(width:w-5,height:textSize*(small ? 0.98 : 1.18))
                    }
                }
            }
        }.frame(width:w,height:h)
        .scaleEffect(c.isPressed ? 0.94 : 1)
    }
}
