import DockMagicKit
import SwiftUI
import Foundation

struct TeamOverlap: DockWidget {
    let id = "team-overlap"
    let name = "Team Overlap"
    let symbol = "person.3.fill"
    var handlesGlyphTier: Bool { true }
    var popupSizing: PopupSizing { PopupSizing(preferred: CGSize(width: 420, height: 356), min: CGSize(width: 420, height: 356), max: CGSize(width: 420, height: 356)) }
    func tile(_ c: TileContext) -> some View { TeamOverlapTile(c: c) }
    func popup(_ c: PopupContext) -> some View { TeamOverlapPopup(c: c) }
}

private enum Period: String {
    case work = "Working", evening = "Evening", morning = "Morning", sleep = "Asleep"
    var icon: String {
        switch self {
        case .work: return "briefcase.fill"
        case .evening: return "sunset.fill"
        case .morning: return "sunrise.fill"
        case .sleep: return "moon.fill"
        }
    }
}

private struct City {
    let name: String
    let calendar: Calendar
    init(_ name: String, _ zone: String) {
        self.name = name
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: zone)!
        calendar = cal
    }
    func period(_ date: Date) -> Period {
        switch calendar.component(.hour, from: date) {
        case 7..<9: return .morning
        case 9..<18: return .work
        case 18..<22: return .evening
        default: return .sleep
        }
    }
    func stamp(_ date: Date, _ pattern: String) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = calendar.timeZone
        f.dateFormat = pattern
        return f.string(from: date)
    }
    static let team = [City("Hanoi", "Asia/Ho_Chi_Minh"), City("Berlin", "Europe/Berlin"),
                       City("San Francisco", "America/Los_Angeles"), City("São Paulo", "America/Sao_Paulo")]
    static func working(_ date: Date) -> Int { team.filter { $0.period(date) == .work }.count }
    static let sample = Date(timeIntervalSince1970: 1797865200)
}

private let minuteSchedule = PeriodicTimelineSchedule(from: Date(timeIntervalSince1970: floor(Date().timeIntervalSince1970 / 60) * 60), by: 60)

struct TeamOverlapTile: View {
    let c: TileContext
    @Environment(\.dmTheme) var theme
    var body: some View {
        TimelineView(minuteSchedule) { tick in
            let count = City.working(c.isPreview ? City.sample : tick.date)
            let side = min(c.size.width, c.size.height)
            VStack(spacing: 0) {
                Text("\(count)/4")
                    .font(.system(size: max(11, side * 0.39), weight: .bold, design: .rounded).monospacedDigit())
                    .foregroundStyle(theme.primaryText)
                if c.tier == .full {
                    Text("At work").font(.system(size: 11, weight: .medium)).foregroundStyle(theme.secondaryText)
                }
                if c.tier != .glyph {
                    HStack(spacing: 2) {
                        ForEach(0..<4) { i in
                            Capsule().fill(i < count ? theme.positive : theme.mutedText.opacity(0.5))
                        }
                    }.frame(width: side * 0.74, height: side * 0.08).padding(.top, 4)
                }
            }.tileValue("\(count) of 4 in working hours")
        }
    }
}

struct TeamOverlapPopup: View {
    let c: PopupContext
    @Environment(\.dmTheme) var theme
    @State private var anchor: Date?
    @State private var step = 0

    private func color(_ period: Period) -> Color {
        switch period {
        case .work: return theme.positive
        case .morning, .evening: return theme.warning
        case .sleep: return theme.hue(.indigo, .text)
        }
    }

    private func strip(_ city: City, _ start: Date, _ fraction: Double) -> some View {
        Canvas { context, size in
            let unit = size.width / 96
            for i in 0..<96 {
                let phase = city.period(start.addingTimeInterval(Double(i * 900)))
                let bar = CGRect(x: CGFloat(i) * unit, y: 3, width: unit + 0.5, height: 8)
                context.fill(Path(bar), with: .color(color(phase).opacity(0.82)))
            }
            for i in 1..<24 {
                let x = CGFloat(i * 4) * unit
                context.fill(Path(CGRect(x: x-0.75, y: 3, width: 1.5, height: 8)), with: .color(theme.surface.opacity(0.65)))
            }
            let x = max(2, min(size.width-2, fraction * size.width))
            for width: CGFloat in [6, 3] {
                let rect = CGRect(x: x-width/2, y: 0, width: width, height: 14)
                context.fill(Path(roundedRect: rect, cornerRadius: 2), with: .color(width == 6 ? theme.surface : theme.primaryText))
            }
        }.frame(height: 14).padding(.horizontal, 8)
    }

    private func row(_ city: City, _ date: Date, _ start: Date, _ fraction: Double) -> some View {
        let phase = city.period(date)
        return VStack(spacing: 4) {
            HStack(spacing: 8) {
                Text(city.name).font(.system(size: 15, weight: .semibold))
                Spacer()
                Label(phase.rawValue, systemImage: phase.icon)
                    .font(.system(size: 12, weight: .medium)).foregroundStyle(color(phase))
                Text(city.stamp(date, "EEE d MMM")).font(.system(size: 12, weight: .medium))
                    .foregroundStyle(theme.secondaryText).frame(width: 76, alignment: .trailing)
                Text(city.stamp(date, "HH:mm")).font(.system(size: 17, weight: .semibold).monospacedDigit())
                    .frame(width: 56, alignment: .trailing)
            }
            strip(city, start, fraction)
        }
    }

    var body: some View {
        TimelineView(minuteSchedule) { tick in
            let now = c.isPreview ? City.sample : tick.date
            let start = anchor ?? Date(timeIntervalSince1970: floor(now.timeIntervalSince1970 / 900) * 900)
            let date = anchor == nil ? now : start.addingTimeInterval(Double(step * 900))
            let position = date.timeIntervalSince(start) / 900
            let home = City.team[0]
            VStack(spacing: 12) {
                HStack {
                    Text("Team overlap").font(DMDesign.popupTitle)
                    Spacer()
                    Text("\(City.working(date)) of 4 working").font(.system(size: 13, weight: .semibold).monospacedDigit())
                        .foregroundStyle(theme.positive)
                }
                ForEach(City.team, id: \.name) { city in
                    row(city, date, start, position / 96)
                }
                Divider()
                HStack {
                    Text("Hanoi · " + home.stamp(date, "EEE d MMM, HH:mm"))
                        .font(.system(size: 15, weight: .semibold).monospacedDigit())
                    Spacer()
                    Button { anchor = nil; step = 0 } label: {
                        Label("Now", systemImage: anchor == nil ? "clock.fill" : "arrow.uturn.backward")
                            .frame(minHeight: 22)
                    }.buttonStyle(.bordered).keyboardShortcut("n", modifiers: []).disabled(anchor == nil)
                }
                VStack(spacing: 4) {
                    Slider(value: Binding(get: { position }, set: { value in
                        anchor = start
                        step = Int(value.rounded())
                    }), in: 0...96)
                    .tint(theme.accent).accessibilityLabel("Meeting time in Hanoi")
                    .accessibilityValue(home.stamp(date, "EEE d MMM HH:mm"))
                    HStack {
                        ForEach(0..<5) { i in
                            if i > 0 { Spacer() }
                            Text(home.stamp(start.addingTimeInterval(Double(i * 21600)), "HH:mm") + (i == 4 ? " +1" : ""))
                        }
                    }.font(.system(size: 11, weight: .medium).monospacedDigit()).foregroundStyle(theme.secondaryText)
                }
            }.foregroundStyle(theme.primaryText).padding(16)
        }
    }
}
