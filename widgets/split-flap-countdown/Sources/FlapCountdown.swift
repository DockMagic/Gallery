import DockMagicKit
import SwiftUI

struct FlapCountdown: DockWidget {
    let id = "flap-countdown"
    let name = "Flap Countdown"
    let symbol = "calendar"
    var handlesGlyphTier: Bool { true }
    var tileChrome: TileChrome { .fullBleed }
    var tileWidth: TileWidth { .wide }
    var popupSizing: PopupSizing {
        let size = CGSize(width: 616, height: 412)
        return PopupSizing(preferred: size, min: size, max: size)
    }
    var previewStates: [PreviewState] { [.empty, .failed] }
    var previewExamples: [String] { ["Full board", "Add event", "Edit event", "Past events", "Long countdown"] }
    func tile(_ c: TileContext) -> some View { CountdownTile(c: c) }
    func popup(_ c: PopupContext) -> some View { BoardPopup(c: c) }
}

struct Display {
    let schedule: Schedule
    let today: Day
    let ready: Bool
    let failed: Bool

    init(_ store: BoardStore, preview: Bool, empty: Bool, failure: Bool, example: String?) {
        if !preview {
            schedule = store.board
            today = store.today
            ready = store.ready
            failed = store.failed
            return
        }
        today = Day(year: 2027, month: 5, day: 8)
        ready = !failure
        failed = failure
        let day = today
        var sample = Schedule()
        if !empty && !failure {
            let names = ["Lisbon", "Summer launch", "Jazz festival", "Northern lights", "Winter break", "New Year"]
            let offsets = example == "Full board" ? [0, 24, 67, 145, 226, 238] : [12, 24, 67, 145, 226, 238]
            let count = example == "Full board" ? 6 : 4
            sample.events = (0..<count).map { i in
                Departure(name: names[i], date: day.plus(example == "Past events" ? -offsets[i] : offsets[i]))
            }
            if example == "Add event" { sample.begin(on: today) }
            if example == "Long countdown" {
                sample.events = [Departure(name: "Orbital festival", date: day.plus(32671))]
                sample.clack = true
            }
            if example == "Edit event" { sample.draft = sample.events[1] }
        }
        schedule = sample
    }
}

struct CountdownTile: View {
    let c: TileContext
    @ObservedObject private var store = BoardStore.shared

    var body: some View {
        let view = Display(store, preview: c.isPreview, empty: c.previewState == .empty,
                           failure: c.previewState == .failed, example: c.previewExample)
        let nearest = view.schedule.nearest(on: view.today)
        let days = nearest?.remaining(on: view.today) ?? ""
        let empty = view.schedule.events.isEmpty
        let name = nearest?.title ?? (!view.ready ? (view.failed ? "RETRY" : "LOADING") : empty ? (c.size.width < 65 ? "ADD" : "ADD EVENT") : "PAST")
        let w = c.size.width
        let h = c.size.height
        let glyph = c.tier == .glyph && (w < 46 || h < 30)
        let radius = min(h,w)*0.17
        let titleSize = min(17, max(10, h*0.216))
        let panelHeight = glyph ? h-8 : max(13, h-titleSize-11)
        let digits = max(1, days.count)
        let showUnit = days != "TODAY" && w-19 >= CGFloat(digits)*7.5
        let unitWidth = showUnit ? max(11, h*0.235) : 0
        let pitch = min(panelHeight * 0.74, (w-max(8, radius*1.3)-unitWidth)/CGFloat(digits))
        let open = c.isPopupOpen
        let highlighted = open || c.isHovered || c.isPressed

        ZStack {
            RoundedRectangle(cornerRadius: radius).fill(c.isHovered ? Color(white: 0.18) : .housing)
            VStack(spacing: 2) {
                ZStack {
                    if nearest != nil {
                        HStack(alignment: .center, spacing: 0) {
                            FlapStrip(text: days, count: digits, pitch: pitch, height: panelHeight,
                                      font: min(panelHeight * 0.95, pitch * 1.75), active: c.dockVisible && !c.isPreview)
                            if showUnit {
                                Text("D").font(.system(size: max(10,h*0.19),weight: .heavy))
                                    .foregroundStyle(Color.signal).frame(width: unitWidth)
                            }
                        }
                    } else {
                        Image(systemName: !view.ready ? (view.failed ? "exclamationmark.triangle" : "ellipsis") :
                                empty ? "calendar.badge.plus" : "calendar.badge.clock")
                            .font(.system(size: min(panelHeight*0.86, (w-8)*0.68), weight: .medium))
                            .foregroundStyle(Color.cream)
                    }
                }.frame(height: panelHeight)
                if !glyph {
                    Rectangle().fill(Color.signal).frame(width: w-10, height: 1)
                    let length = max(3, Int((w-8)/(titleSize*0.61)))
                    let label = name.count > length ? name.prefix(length-1).trimmingCharacters(in: .whitespaces) + "…" : name
                    FlapStrip(text: label, count: label.count, pitch: titleSize*0.61,
                              height: titleSize+1, font: titleSize, delay: 0.09,
                              active: c.dockVisible && !c.isPreview, plain: true)
                }
            }
            RoundedRectangle(cornerRadius: radius)
                .strokeBorder(highlighted ? Color.signal.opacity(open || c.isPressed ? 1 : 0.65) : .white.opacity(0.19),
                              lineWidth: open ? 2 : 1)
        }
        .frame(width: w, height: h)
        .scaleEffect(c.isPressed ? 0.92 : 1)
        .brightness(c.isPressed ? -0.14 : 0)
        .tileValue(nearest.map { "\($0.name), " + (days == "TODAY" ? "today" : "\(days) day\(days == "1" ? "" : "s") left") } ?? name)
        .task { if !c.isPreview { await store.load(); store.checkDate() } }
        .onChange(of: c.dockVisible) { _, visible in
            if !c.isPreview && visible { store.checkDate() }
        }
    }
}
