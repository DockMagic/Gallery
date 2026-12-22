import DockMagicKit
import SwiftUI

struct ChargeDiary: DockWidget {
    let id = "charge-diary"
    let name = "Charge Diary"
    let symbol = "battery.75percent"
    var tileWidth: TileWidth { .extraWide }
    var tileChrome: TileChrome { .fullBleed }
    var handlesGlyphTier: Bool { true }
    var refreshInterval: TimeInterval? { 120 }
    var previewStates: [PreviewState] { [.empty, .loading, .failed] }
    var previewExamples: [String] { ["Full for hours", "First reading", "On battery", "Last known"] }
    var popupSizing: PopupSizing {
        PopupSizing(preferred: CGSize(width: 486, height: 568),
                    min: CGSize(width: 448, height: 520), max: CGSize(width: 600, height: 660))
    }
    func tile(_ c: TileContext) -> some View { ChargeDiaryTile(c: c) }
    func popup(_ c: PopupContext) -> some View { ChargeDiaryPopup(c: c) }
}

struct Page {
    var points: [Reading]
    var now: Date
    var state: Condition
    var last: Reading? { points.last }
    var estimate: Int? { state.current ? Diary.estimate(points) : nil }
    var summary: String {
        guard let p = last else { return state.tile }
        if !state.current { return "Last reading" }
        if p.level == 100 { return "Fully charged" }
        if p.level == 0 && !p.plug { return "Battery empty" }
        if let estimate { return "Estimated " + Diary.duration(estimate) + (p.plug ? " to full" : " to empty") }
        return points.count <= 1 ? "Recording started" : "No estimate yet"
    }
    var reminder: String? {
        if !state.current || state == .unsaved { return state.explanation }
        let span = Diary.fullSeconds(points)
        if span >= 7200 { return "Full for \(span / 3600) hours. A good time to unplug if convenient." }
        return nil
    }

    static func make(_ model: DiaryModel, _ preview: Bool, _ state: PreviewState, _ example: String?) -> Page {
        guard preview else {
            return Page(points: model.readings, now: model.day, state: model.state)
        }
        switch state {
        case .empty: return Page(points: [], now: Demo.now, state: .ready)
        case .loading: return Page(points: [], now: Demo.now, state: .starting)
        case .failed: return Page(points: [], now: Demo.now, state: .missing)
        default: break
        }
        switch example {
        case "Full for hours": return Demo.full
        case "First reading": return Page(points: Array(Demo.normal.points.suffix(1)), now: Demo.now, state: .ready)
        case "On battery": return Demo.unplugged
        case "Last known": return Page(points: Demo.normal.points, now: Demo.now.addingTimeInterval(3600), state: .denied)
        default: return Demo.normal
        }
    }
}

// Only used for layout passes and the picker.
enum Demo {
    static let now = Diary.calendar.date(from: DateComponents(year: 2026, month: 5, day: 14, hour: 18, minute: 32))!
    static let normal = fixture()
    static let unplugged = fixture(battery: true)
    static let full = fixture(full: true)
    static func fixture(battery: Bool = false, full: Bool = false) -> Page {
        var rows = [Reading]()
        for (n, day) in Diary.week(now).enumerated() {
            let offset = [34, 98, -60, 14, -24, 70, 0][n]
            let stops = n == 1 || n == 4
                ? [(390,82), (615,20), (710,96), (1020,31), (1080,70), (1270,40)]
                : n == 3 || n == 5
                ? [(350,60), (420,98), (665,45), (715,75), (930,22), (1000,86), (1240,30)]
                : [(400,92), (542,55), (600,86), (798,27), (880,94), (1040,42), (1070,30), (1112,76), (1160,98), (1390,51)]
            for i in 1..<stops.count {
                let a = stops[i-1], b = stops[i]
                for minute in stride(from: a.0, to: b.0, by: 2) {
                    let time = Int(day.start.timeIntervalSince1970) + (minute + offset) * 60
                    if time > Int(now.timeIntervalSince1970) || time >= Int(day.end.timeIntervalSince1970) { break }
                    if n == 2 && (620...820).contains(minute) { continue }
                    let f = Double(minute - a.0) / Double(b.0 - a.0)
                    var level = Double(a.1) + f * Double(b.1 - a.1) + sin(Double(minute) / 10) * 1.6 + sin(Double(minute) / 4) * 0.65
                    var plug = b.1 > a.1
                    if n == 6 && full && minute >= 880 { level = 100; plug = true }
                    if n == 6 && battery && minute >= 880 { level = 94 - Double(minute - 880) / 5; plug = false }
                    rows.append(Reading(t: time, level: Int(level.rounded()), plug: plug))
                }
            }
        }
        return Page(points: rows, now: now, state: .ready)
    }
}

struct ChargeDiaryTile: View {
    let c: TileContext
    @ObservedObject private var model = DiaryModel.shared
    var body: some View {
        let page = Page.make(model, c.isPreview, c.previewState, c.previewExample)
        let w = c.size.width, h = c.size.height
        let shape = RoundedRectangle(cornerRadius: min(w,h) * 0.19, style: .continuous)
        let rim = c.isPressed ? Paper.ink : c.isPopupOpen ? Paper.rust : c.isHovered ? Paper.ruling : Paper.note.opacity(0.46)
        ZStack {
            shape.fill(c.isPressed ? Color(red: 0.93,green: 0.90,blue: 0.8) : c.isHovered ? .white : Paper.sheet)
            if let p = page.last {
                face(page, p, w, h)
            } else {
                placeholder(page, w, h)
            }
            shape.strokeBorder(rim, lineWidth: c.isPopupOpen || c.isPressed ? 2 : (c.isHovered ? 1.6 : 0.7))
        }
        .foregroundStyle(Paper.ink)
        .lineLimit(1)
        .frame(width: w, height: h)
        .scaleEffect(c.isPressed ? 0.96 : 1)
        .tileValue(page.last.map { "\($0.level) percent, " + ($0.plug ? "plugged in, " : "on battery, ") + page.summary } ?? page.state.explanation)
        .dmRefresh {
            if !c.isPreview && c.dockVisible { await model.check() }
        }
        .onChange(of: c.dockVisible, initial: true) { _, visible in
            guard !c.isPreview else { return }
            if visible { model.resume() } else { model.pause() }
        }
    }

    @ViewBuilder func placeholder(_ page: Page, _ w: CGFloat, _ h: CGFloat) -> some View {
        let label = page.state == .ready ? "Waiting" : page.state.tile
        let icon = page.state == .missing ? "battery.0percent" : "pencil.line"
        if w < 47 {
            Image(systemName: icon).font(.system(size: min(w * 0.56, h * 0.54), weight: .semibold)).foregroundStyle(Paper.rust)
        } else if w < 56 {
            Text(page.state == .starting ? "Loading" : (page.state == .ready ? "Ready" : "No data"))
                .font(.system(size: 10.5, weight: .bold, design: .rounded)).foregroundStyle(Paper.rust)
        } else if w < 1.9 * h {
            VStack(spacing: 2) {
                Image(systemName: icon).font(.system(size: h * 0.35)).foregroundStyle(Paper.rust)
                Text(w < 68 && label.count > 8 ? "No data" : label).font(.system(size: min(12, max(10,w * 0.15)), weight: .semibold))
            }
        } else {
            HStack(spacing: 6) {
                Image(systemName: icon).font(.system(size: h * (w < 125 ? 0.31 : 0.42))).foregroundStyle(Paper.rust)
                VStack(alignment: .leading, spacing: 1) {
                    Text(label).font(.system(size: min(19,max(10,h * 0.3)), weight: .bold, design: .rounded))
                    if h >= 44 && w >= 125 { Text("Charge Diary").font(Paper.mono(min(13,h * 0.21))).foregroundStyle(Paper.note) }
                }
            }
        }
    }

    func strip(_ page: Page, _ p: Reading) -> some View {
        let recent = page.points.reversed().prefix { p.t - $0.t <= 5400 }
        return Recording(points: Array(recent.reversed()), interval: DateInterval(start: p.date.addingTimeInterval(-5400), end: p.date), scale: .strip, live: !c.isPreview && c.dockVisible)
            .clipShape(RoundedRectangle(cornerRadius: 3))
    }

    @ViewBuilder func face(_ page: Page, _ p: Reading, _ w: CGFloat, _ h: CGFloat) -> some View {
        let wide = w > 1.9 * h
        let tiny = w < 47 || h < 30
        let value = "\(p.level)%"
        let size = wide ? min(h * 0.49, w * (p.level == 100 ? 0.147 : 0.17)) : min(h * 0.43, (w - 9) / (p.level == 100 ? 3.46 : 2.82))
        let readout = Text(value).font(.system(size: max(10.5, tiny && !wide ? min(h * 0.54, (w - 8) / (p.level == 100 ? 2.6 : 2.15)) : size), weight: .bold, design: .rounded)).monospacedDigit()
            .fontWidth(w < 53 && p.level == 100 ? .condensed : .standard)
            .tracking(-0.45).foregroundStyle(page.state.current ? Paper.ink : Paper.rust)
        let sign = Cable(attached: p.plug).frame(width: max(11,size * 0.72), height: max(11,size * 0.72))
        if !page.state.current && wide && h < 44 {
            HStack(spacing: 4) {
                readout
                Text("Old data").font(.system(size: 10,weight: .semibold))
            }
        } else if wide {
            let detail = h >= 44
            VStack(alignment: .leading, spacing: 1) {
                HStack(spacing: 3) {
                    readout
                    sign
                    strip(page, p).padding(.leading, 1)
                }
                if detail {
                    Text(shortSummary(page, p, long: true))
                        .font(.system(size: min(15, max(10.5, h * 0.215)), weight: .semibold, design: .rounded))
                        .foregroundStyle(page.state.current ? Paper.note : Paper.rust)
                        .padding(.leading, 1)
                }
            }.padding(.horizontal, max(5, h * 0.12)).padding(.vertical, max(4,h * 0.095))
        } else if !tiny && h < 39 && !page.state.current {
            Text("Old data").font(.system(size: 10,weight: .semibold)).foregroundStyle(Paper.rust)
        } else if !tiny && h < 39 && page.state.current {
            HStack(spacing: 1) { readout; sign }
        } else if tiny {
            if page.state.current { readout } else { Text("Old").font(.system(size: 11, weight: .bold)).foregroundStyle(Paper.rust) }
        } else {
            VStack(spacing: 1) {
                HStack(spacing: 1) { readout; sign }
                if page.state.current { strip(page, p) }
                if h >= 55 || !page.state.current {
                    Text(shortSummary(page, p, long: false)).font(.system(size: min(13, max(10, w * 0.13)), weight: .semibold, design: .rounded))
                        .foregroundStyle(Paper.note)
                }
            }.padding(.horizontal, 5).padding(.vertical, max(4, h * 0.085))
        }
    }
    func shortSummary(_ page: Page, _ p: Reading, long: Bool) -> String {
        if !page.state.current { return long ? "Last reading" : "Old data" }
        if let minutes = page.estimate {
            let time = !long && (minutes >= 600 || (c.size.width < 72 && minutes > 60)) ? "\(Int((Double(minutes) / 60).rounded()))h" : Diary.duration(minutes)
            return "Est. " + time + (long ? (p.plug ? " to full" : " to empty") : "")
        }
        if p.level == 100 { return long ? "Fully charged" : "Full" }
        return long ? page.summary : (p.plug ? "Plugged in" : "On battery")
    }
}
