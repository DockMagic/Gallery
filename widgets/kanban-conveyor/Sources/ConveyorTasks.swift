import DockMagicKit
import SwiftUI
import AppKit

struct ConveyorTasks: DockWidget {
    let id = "conveyor-tasks"
    let name = "Conveyor Tasks"
    let symbol = "shippingbox.fill"
    var tileWidth: TileWidth { .extraWide }
    var tileChrome: TileChrome { .fullBleed }
    var handlesGlyphTier: Bool { true }
    var previewStates: [PreviewState] { [.empty, .loading, .failed] }
    var previewExamples: [String] { ["Full", "Queued"] }
    var popupSizing: PopupSizing {
        PopupSizing(preferred: CGSize(width:660,height:470),
                    min: CGSize(width:590,height:444), max: CGSize(width:720,height:520))
    }

    func tile(_ c: TileContext) -> some View { ConveyorTasksTile(c: c) }
    func popup(_ c: PopupContext) -> some View { ConveyorTasksPopup(c: c) }
}

struct Display {
    let board: Board
    let phase: Phase
    init(_ model: LineModel, _ preview: Bool, _ state: PreviewState?, _ example: String?) {
        if preview {
            phase = state == .loading ? .loading : state == .failed ? .failed : .ready
            board = state == .empty || phase != .ready ? Board() : Board.sample(example)
        } else {
            phase = model.phase
            board = model.board
        }
    }

    var active: [Parcel] { board.lane(.doing) }
    var waiting: Int { board.lane(.queued).count }
    var count: String { waiting > 999 ? "999+" : String(waiting) }
    var title: String {
        if phase == .loading { return "Loading" }
        if phase == .failed { return "Retry" }
        if let first = active.first { return first.title }
        if waiting > 0 { return "\(count) queued" }
        return board.parcels.isEmpty ? "Add task" : "All done"
    }
    var caption: String {
        if phase != .ready { return "Tasks" }
        if active.isEmpty { return waiting > 0 ? "Ready to start" : "Conveyor Tasks" }
        return "\(count) queued"
    }
    var voice: String {
        if active.isEmpty { return title }
        return "Doing " + active.map(\.title).joined(separator:", ") + ". \(waiting) queued"
    }
}


struct TitleFit {
    let text: String
    let font: NSFont

    // Keep whole words on a short face. The popup and VoiceOver keep the full name.
    init(_ title: String, width: CGFloat, preferred: CGFloat, minimum: CGFloat, lines: Int = 1, fallback: String = "Doing") {
        func type(_ size: CGFloat) -> NSFont {
            let f = NSFont.systemFont(ofSize:size,weight:.heavy)
            guard let rounded = f.fontDescriptor.withDesign(.rounded) else { return f }
            return NSFont(descriptor:rounded,size:size) ?? f
        }
        let words = title.split(separator:" ")
        var best = fallback
        var used = 0
        var chosen = type(minimum)
        for size in [preferred, (preferred+minimum)/2, minimum] {
            let f = type(size)
            var rows = [""]
            var count = 0
            func fits(_ string: String) -> Bool {
                (string as NSString).size(withAttributes:[.font:f]).width <= width - 1
            }
            for word in words {
                let i = rows.count-1
                let next = rows[i].isEmpty ? String(word) : rows[i]+" "+word
                if fits(next) { rows[i] = next }
                else if rows.count < lines && fits(String(word)) { rows.append(String(word)) }
                else { break }
                count += 1
            }
            if count > used {
                used = count
                best = rows.joined(separator:"\n")
                chosen = f
            }
            if count == words.count { break }
        }
        text = best
        font = chosen
    }
}

struct ConveyorTasksTile: View {
    let c: TileContext
    @ObservedObject private var model = LineModel.shared

    func artwork(_ width: CGFloat, _ height: CGFloat) -> some View {
        let belt = min(height*0.26,width*0.24)
        return VStack(spacing:0) {
            MiniParcel().frame(width:width*0.8,height:height-belt)
            Conveyor(shifts:model.shifts,jams:model.jams,small:true,resting:!c.dockVisible || c.isPreview)
                .frame(width:width,height:belt)
        }
    }

    @ViewBuilder func face(_ d: Display, _ w: CGFloat, _ h: CGFloat) -> some View {
        let tasks = d.phase == .ready && (d.waiting > 0 || !d.active.isEmpty)
        let wide = w >= 86 && w > h*1.58
        let main = min(26,max(c.tier == .full ? 17 : 13,h*0.32))
        if wide && h >= 35 {
            let art = min(w*(w < 118 ? 0.245 : 0.33),h*1.07)
            let room = w - art - 14
            let captionSize = min(14,max(10,h*0.2))
            HStack(spacing:4) {
                artwork(art,min(art*0.9,h-8))
                VStack(alignment:.leading,spacing:0) {
                    let lines = h >= 86 && !d.active.isEmpty ? 2 : 1
                    let fit = TitleFit(d.title,width:room,preferred:main,minimum:max(12,main*0.8),lines:lines)
                    Text(verbatim:fit.text).font(Font(fit.font)).lineLimit(lines)
                    if d.active.isEmpty && d.waiting > 0 && fit.text == d.count {
                        Text("queued").font(.system(size:captionSize,weight:.bold,design:.rounded))
                    } else if !d.active.isEmpty || room >= captionSize*8.1 {
                        HStack(spacing:5) {
                            if !d.active.isEmpty && room >= captionSize * (9.4 + 0.65*CGFloat(d.count.count)) {
                                Text("\(d.active.count) doing ·").foregroundStyle(Color(rgb:0xA44710))
                            }
                            Text(d.caption)
                        }.font(.system(size:captionSize,weight:.bold,design:.rounded))
                            .foregroundStyle(Color.sub)
                    }
                }.frame(maxWidth:.infinity,alignment:.leading)
            }.padding(.horizontal,5)
        } else if w >= 63 && h >= 54 {
            VStack(spacing:0) {
                artwork(min(w*0.65,h*0.62),max(15,h-42))
                let fit = TitleFit(d.title,width:w-10,preferred:17,minimum:13)
                Text(verbatim:fit.text).font(Font(fit.font))
                if d.active.isEmpty && d.waiting > 0 && fit.text == d.count {
                    Text("queued").font(.system(size:10,weight:.bold,design:.rounded))
                } else if !d.active.isEmpty {
                    Text(d.caption).font(.system(size:10,weight:.bold,design:.rounded))
                }
            }.padding(.horizontal,5)
        } else if tasks && w >= 43 && h >= 30 && w < 74 {
            VStack(spacing:-2) {
                HStack(spacing:3) {
                    if w >= 48 && d.waiting < 10 { MiniParcel().frame(width:15,height:12) }
                    Text(d.count).font(.system(size:min(d.waiting >= 100 ? 14 : 19,h*0.46),weight:.heavy,design:.rounded))
                }
                Text("queued").font(.system(size:10,weight:.bold,design:.rounded))
            }.padding(.horizontal,4)
        } else if w >= 60 {
            HStack(spacing:3) {
                if w >= 74 && d.waiting < 10 { artwork(min(w*0.26,h*0.83),min(h-6,23)) }
                Text(tasks ? "\(d.count) queued" : d.title)
                    .font(.system(size:min(14,max(11,w*0.132)),weight:.heavy,design:.rounded))
            }.padding(.horizontal,4)
        } else if !tasks && w >= 44 && h >= 30 {
            VStack(spacing:0) {
                artwork(23,h-18)
                Text(d.phase == .loading ? "Loading" : d.phase == .failed ? "Retry" : d.board.parcels.isEmpty ? "Add" : "Done")
                    .font(.system(size:w >= 50 ? 11 : 10,weight:.bold,design:.rounded))
            }
        } else if tasks {
            HStack(spacing:2) {
                if d.waiting < 10 { MiniParcel().frame(width:14,height:12) }
                Text(d.waiting >= 1000 ? "99+" : d.count).font(.system(size:d.waiting >= 100 ? 11 : min(15,h*0.57),weight:.heavy,design:.rounded))
            }.padding(.horizontal,4)
        } else {
            artwork(w-8,h-7)
        }
    }

    var body: some View {
        let d = Display(model,c.isPreview,c.previewState,c.previewExample)
        let w = c.size.width, h = c.size.height
        let shape = RoundedRectangle(cornerRadius:min(w,h)*0.23,style:.continuous)
        face(d,w,h).foregroundStyle(Color.ink).lineLimit(1)
            .frame(width:w,height:h)
            .background(shape.fill(c.isPressed ? Color.tape : c.isHovered ? .white : .paper))
            .overlay(shape.strokeBorder(model.jammed ? Color.jam : c.isPopupOpen || c.isHovered ? .motor : .ink.opacity(0.18),
                                        lineWidth:c.isPopupOpen || model.jammed ? 2.5 : c.isHovered ? 1.5 : 0.8))
            .scaleEffect(c.isPressed ? 0.94 : 0.98)
            .tileValue(d.voice)
    }
}

